(* libjade's FIPS view against ocaml-pq's mlkem, an independent pure-OCaml
   implementation: on the same seeds, messages and ciphertexts, both must
   produce byte-identical keys, ciphertexts and shared secrets, including on
   implicit rejection, and accept or reject the same encapsulation keys. *)

module type S = Libjade.Fips.MLKEM

(* The view draws from this generator: each comparison sets the bytes it
   gives, the same ones mlkem and mldsa get through their [random]. *)
let next = ref ""

module Fips = Libjade.Fips.Make (struct
  let generate _ = Some !next
end)

(* The part of mlkem's interface used here. *)
module type OTHER = sig
  type encapsulation_key
  type decapsulation_key
  type ciphertext
  type shared_secret
  type error

  val decapsulation_key_of_seed : string -> (decapsulation_key, error) result

  val encapsulation_key_of_decapsulation_key :
    decapsulation_key -> encapsulation_key

  val encapsulation_key_of_octets : string -> (encapsulation_key, error) result
  val encapsulation_key_to_octets : encapsulation_key -> string
  val ciphertext_of_octets : string -> (ciphertext, error) result
  val ciphertext_to_octets : ciphertext -> string
  val shared_secret_to_octets : shared_secret -> string

  val encapsulate :
    random:(int -> string) -> encapsulation_key -> ciphertext * shared_secret

  val decapsulate : decapsulation_key -> ciphertext -> shared_secret
end

(* Not random: a reproducible byte stream. *)
let stream seed =
  let state = ref seed in
  fun n ->
    String.init n (fun _ ->
        state := (!state * 1103515245) + 12345;
        Char.chr ((!state lsr 16) land 0xff))

let bytes = Alcotest.testable Ohex.pp String.equal
let get = Result.get_ok

let flip s i =
  String.mapi (fun j c -> if j = i then Char.chr (Char.code c lxor 1) else c) s

module Compare (A : S) (B : OTHER) = struct
  let run seed () =
    let gen = stream seed in
    for _ = 1 to 200 do
      let s = gen 64 and m = gen 32 in
      let dka = get (A.decapsulation_key_of_seed s) in
      let dkb = get (B.decapsulation_key_of_seed s) in
      let eka = A.encapsulation_key_of_decapsulation_key dka in
      let ekb = B.encapsulation_key_of_decapsulation_key dkb in
      let ek = A.encapsulation_key_to_octets eka in
      Alcotest.check bytes "encapsulation key" ek
        (B.encapsulation_key_to_octets ekb);
      next := m;
      let ka, ca = get (A.encaps eka) in
      let cb, kb = B.encapsulate ~random:(fun _ -> m) ekb in
      let c = A.ciphertext_to_octets ca in
      Alcotest.check bytes "ciphertext" c (B.ciphertext_to_octets cb);
      Alcotest.check bytes "shared secret"
        (A.shared_secret_key_to_octets ka)
        (B.shared_secret_to_octets kb);
      (* Implicit rejection: a ciphertext with one bit flipped. *)
      let c' = flip c (Char.code m.[0] * String.length c / 256) in
      Alcotest.check bytes "implicit rejection"
        A.(
          shared_secret_key_to_octets
            (decaps dka (get (ciphertext_of_octets c'))))
        B.(shared_secret_to_octets (decapsulate dkb (get (ciphertext_of_octets c'))));
      (* The modulus check: a valid key with one byte changed, and random
         bytes, are accepted or rejected alike. *)
      List.iter
        (fun candidate ->
          Alcotest.(check bool)
            "same verdict on an encapsulation key"
            (Result.is_ok (B.encapsulation_key_of_octets candidate))
            (Result.is_ok (A.encapsulation_key_of_octets candidate)))
        [
          String.mapi
            (fun j c -> if j = Char.code m.[1] * 3 then '\xff' else c)
            ek;
          gen (String.length ek);
        ]
    done
end

module C512 = Compare (Fips.Mlkem512) (Mlkem.Mlkem512)
module C768 = Compare (Fips.Mlkem768) (Mlkem.Mlkem768)
module C1024 = Compare (Fips.Mlkem1024) (Mlkem.Mlkem1024)

let () =
  Alcotest.run "libjade vs mlkem"
    [
      ( "differential",
        [
          Alcotest.test_case "ML-KEM-512" `Quick (C512.run 1);
          Alcotest.test_case "ML-KEM-768" `Quick (C768.run 2);
          Alcotest.test_case "ML-KEM-1024" `Quick (C1024.run 3);
        ] );
    ]
