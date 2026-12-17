(* The behaviour of the public interface beyond the known answers: round
   trips, input checks, misbehaving random functions, implicit rejection, and
   conformance, through the adapter of README.md, to the ML-KEM interface
   that hpke consumes. *)

module type S = Pqc_libjade.Ml_kem.S

(* hpke's MLKEM module type, copied from ocaml-hpke (lib/hpke.ml, ISC licence,
   (c) its contributors), so that drifting from it fails to compile. *)
module type HPKE_MLKEM = sig
  (* Only its shape matters here, not uses of its values. *)
  [@@@warning "-unused-value-declaration"]

  type error

  val pp_error : Format.formatter -> error -> unit

  type encapsulation_key
  type decapsulation_key
  type ciphertext
  type shared_secret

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

(* The adapter of README.md: mlkem's names and output order, which hpke
   expects, from FIPS 203's. *)
module Mlkem_names (K : Pqc_libjade.Ml_kem.S) = struct
  include K
  type shared_secret = K.shared_secret_key
  let shared_secret_to_octets = K.shared_secret_key_to_octets
  let encapsulate ~random ek = let k, c = K.encapsulate ~random ek in (c, k)
end

(* Applied as hpke applies its Mlkem_kem functor. *)
module Hpke_accepts (_ : HPKE_MLKEM) = struct end
module _ = Hpke_accepts (Mlkem_names (Pqc_libjade.Mlkem512))
module _ = Hpke_accepts (Mlkem_names (Pqc_libjade.Mlkem768))
module _ = Hpke_accepts (Mlkem_names (Pqc_libjade.Mlkem1024))

let sets : (int * (module S)) list =
  [
    (512, (module Pqc_libjade.Mlkem512));
    (768, (module Pqc_libjade.Mlkem768));
    (1024, (module Pqc_libjade.Mlkem1024));
  ]

(* Not random: a reproducible byte stream, enough to drive the API. *)
let stream seed =
  let state = ref seed in
  fun n ->
    String.init n (fun _ ->
        state := (!state * 1103515245) + 12345;
        Char.chr ((!state lsr 16) land 0xff))

let error = Alcotest.testable Pqc_libjade.Ml_kem.pp_error ( = )
let bytes = Alcotest.testable Ohex.pp String.equal

let for_all f () =
  List.iter
    (fun (n, m) ->
      try f n m
      with e ->
        Printf.eprintf "ML-KEM-%d\n%!" n;
        raise e)
    sets

let available _ (module K : S) =
  Alcotest.(check bool) "available on this machine" true (K.available ())

let round_trip _ (module K : S) =
  let random = stream 1 in
  for _ = 1 to 20 do
    let ek, dk = K.generate ~random () in
    let ek' =
      Result.get_ok
        (K.encapsulation_key_of_octets (K.encapsulation_key_to_octets ek))
    in
    let k, c = K.encapsulate ~random ek' in
    let c' = Result.get_ok (K.ciphertext_of_octets (K.ciphertext_to_octets c)) in
    Alcotest.check bytes "shared secret key"
      (K.shared_secret_key_to_octets k)
      (K.shared_secret_key_to_octets (K.decapsulate dk c'));
    let dk' =
      Result.get_ok
        (K.decapsulation_key_of_seed (K.decapsulation_key_to_seed dk))
    in
    Alcotest.check bytes "same key from its seed"
      (K.encapsulation_key_to_octets ek)
      K.(encapsulation_key_to_octets (encapsulation_key_of_decapsulation_key dk'))
  done

let sizes _ (module K : S) =
  let ek, dk = K.generate ~random:(stream 2) () in
  let k, c = K.encapsulate ~random:(stream 3) ek in
  Alcotest.(check int) "seed" 64 (String.length (K.decapsulation_key_to_seed dk));
  Alcotest.(check int)
    "encapsulation key" K.encapsulation_key_size
    (String.length (K.encapsulation_key_to_octets ek));
  Alcotest.(check int)
    "ciphertext" K.ciphertext_size
    (String.length (K.ciphertext_to_octets c));
  Alcotest.(check int) "shared secret key" 32 (String.length (K.shared_secret_key_to_octets k))

let lengths _ (module K : S) =
  let expect what expected actual r =
    match r with
    | Ok _ -> Alcotest.failf "%s of %d bytes accepted" what actual
    | Error e ->
        Alcotest.check error what
          (Pqc_libjade.Ml_kem.Invalid_length { what; expected; actual })
          e
  in
  List.iter
    (fun d ->
      let n = K.seed_size + d in
      expect "decapsulation key seed" K.seed_size n
        (K.decapsulation_key_of_seed (String.make n 'a'));
      let n = K.encapsulation_key_size + d in
      expect "encapsulation key" K.encapsulation_key_size n
        (K.encapsulation_key_of_octets (String.make n '\000'));
      let n = K.ciphertext_size + d in
      expect "ciphertext" K.ciphertext_size n
        (K.ciphertext_of_octets (String.make n '\000')))
    [ -1; 1; -K.seed_size ]

let bad_random _ (module K : S) =
  let short n = String.make (n - 1) 'x' and long n = String.make (n + 1) 'x' in
  let raises name f =
    match f () with
    | _ -> Alcotest.failf "%s: no exception" name
    | exception Invalid_argument _ -> ()
  in
  raises "generate, short" (fun () -> ignore (K.generate ~random:short ()));
  raises "generate, long" (fun () -> ignore (K.generate ~random:long ()));
  let ek, _ = K.generate ~random:(stream 4) () in
  raises "encapsulate, short" (fun () -> ignore (K.encapsulate ~random:short ek));
  raises "encapsulate, long" (fun () -> ignore (K.encapsulate ~random:long ek))

let implicit_rejection _ (module K : S) =
  let ek, dk = K.generate ~random:(stream 5) () in
  let k, c = K.encapsulate ~random:(stream 6) ek in
  let raw = Bytes.of_string (K.ciphertext_to_octets c) in
  Bytes.set raw 0 (Char.chr (Char.code (Bytes.get raw 0) lxor 1));
  let c' = Result.get_ok (K.ciphertext_of_octets (Bytes.to_string raw)) in
  let k1 = K.shared_secret_key_to_octets (K.decapsulate dk c') in
  let k2 = K.shared_secret_key_to_octets (K.decapsulate dk c') in
  Alcotest.(check bool) "differs" false (k1 = K.shared_secret_key_to_octets k);
  Alcotest.check bytes "deterministic" k1 k2

let backend_names () =
  let names = List.map (fun (_, (module K : S)) -> K.backend) sets in
  Alcotest.(check (list string))
    "backends"
    [
      "libjade mlkem512 amd64 avx2 sct";
      "libjade mlkem768 amd64 avx2 sct";
      "libjade mlkem1024 amd64 avx2 sct";
    ]
    names

let derand_lengths () =
  let module D = Pqc_libjade_for_testing.Mlkem768 in
  match D.keygen ~d:(String.make 31 'a') ~z:(String.make 32 'a') with
  | Error
      (Pqc_libjade.Ml_kem.Invalid_length
         { what = "d"; expected = 32; actual = 31 }) ->
      ()
  | _ -> Alcotest.fail "short d accepted"

let () =
  let tc name f = Alcotest.test_case name `Quick (for_all f) in
  Alcotest.run "pqc-libjade api"
    [
      ( "api",
        [
          tc "available" available;
          tc "round trip" round_trip;
          tc "sizes" sizes;
          tc "lengths" lengths;
          tc "bad random" bad_random;
          tc "implicit rejection" implicit_rejection;
          Alcotest.test_case "backend names" `Quick backend_names;
          Alcotest.test_case "derand lengths" `Quick derand_lengths;
        ] );
    ]
