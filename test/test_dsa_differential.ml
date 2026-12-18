(* libjade's FIPS view against ocaml-pq's mldsa, an independent pure-OCaml
   implementation: on the same seeds, randomness, messages and contexts, both
   must produce byte-identical keys and signatures, accept each other's
   signatures, give the same verdict on altered signatures and messages, and
   both refuse a context of 256 bytes. mldsa names the keys signing_key and
   verification_key where libjade uses the private_key and public_key of
   FIPS 204. *)

module type S = Libjade.Fips.MLDSA

(* The view draws from this generator: each comparison sets the bytes it
   gives, the same ones mlkem and mldsa get through their [random]. *)
let next = ref ""

module Fips = Libjade.Fips.Make (struct
  let generate _ = Some !next
end)

(* The part of mldsa's interface used here. *)
module type OTHER = sig
  type error
  type signing_key
  type verification_key
  type signature

  val signing_key_of_seed : string -> (signing_key, error) result
  val signing_key_to_octets : signing_key -> string
  val verification_key_of_signing_key : signing_key -> verification_key
  val verification_key_to_octets : verification_key -> string
  val signature_of_octets : string -> (signature, error) result
  val signature_to_octets : signature -> string

  val sign :
    ?context:string ->
    random:(int -> string) ->
    signing_key ->
    message:string ->
    (signature, error) result

  val sign_deterministic :
    ?context:string -> signing_key -> message:string -> (signature, error) result

  val verify :
    ?context:string -> verification_key -> message:string -> signature -> bool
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
  let verdict_a pk ~context ~message s =
    match A.signature_of_octets s with
    | Ok s -> A.verify ~context pk ~message s
    | Error _ -> false

  let verdict_b pk ~context ~message s =
    match B.signature_of_octets s with
    | Ok s -> B.verify ~context pk ~message s
    | Error _ -> false

  let run seed () =
    let gen = stream seed in
    let byte () = Char.code (gen 1).[0] in
    for _ = 1 to 200 do
      let xi = gen 32 and rnd = gen 32 in
      let message = gen ((byte () * 4) + byte ()) in
      let context = gen (byte ()) in
      let ska = get (A.private_key_of_seed xi) in
      let skb = get (B.signing_key_of_seed xi) in
      let pka = A.public_key_of_private_key ska in
      let pkb = B.verification_key_of_signing_key skb in
      Alcotest.check bytes "public key"
        (A.public_key_to_octets pka)
        (B.verification_key_to_octets pkb);
      Alcotest.check bytes "private key"
        (A.private_key_to_octets ska)
        (B.signing_key_to_octets skb);
      let hedged_a =
        A.signature_to_octets
          (next := rnd;
           get (A.sign ~context ska ~message))
      in
      let hedged_b =
        B.signature_to_octets
          (get (B.sign ~context ~random:(fun _ -> rnd) skb ~message))
      in
      Alcotest.check bytes "hedged signature" hedged_b hedged_a;
      let det_a =
        A.signature_to_octets (get (A.sign_deterministic ~context ska ~message))
      in
      let det_b =
        B.signature_to_octets (get (B.sign_deterministic ~context skb ~message))
      in
      Alcotest.check bytes "deterministic signature" det_b det_a;
      (* Each accepts the other's signatures. *)
      Alcotest.(check bool)
        "A accepts B's" true
        (verdict_a pka ~context ~message hedged_b);
      Alcotest.(check bool)
        "B accepts A's" true
        (verdict_b pkb ~context ~message det_a);
      (* One bit flipped in the signature, then in the message: the same
         verdict (an altered hint can be valid in rare cases, so the verdict
         is compared, not assumed false). *)
      let s' = flip hedged_a (((byte () * 256) + byte ()) mod A.signature_size) in
      Alcotest.(check bool)
        "same verdict on an altered signature"
        (verdict_b pkb ~context ~message s')
        (verdict_a pka ~context ~message s');
      if message <> "" then begin
        let m' = flip message (byte () mod String.length message) in
        Alcotest.(check bool)
          "altered message rejected" false
          (verdict_a pka ~context ~message:m' hedged_a);
        Alcotest.(check bool)
          "altered message rejected by B" false
          (verdict_b pkb ~context ~message:m' hedged_a)
      end
    done;
    (* A 256-byte context is refused by both, when signing and verifying. *)
    let xi = gen 32 and message = gen 10 and context = gen 256 in
    let ska = get (A.private_key_of_seed xi) in
    let skb = get (B.signing_key_of_seed xi) in
    Alcotest.(check bool)
      "A refuses to sign" true
      (Result.is_error (A.sign_deterministic ~context ska ~message));
    Alcotest.(check bool)
      "B refuses to sign" true
      (Result.is_error (B.sign_deterministic ~context skb ~message));
    let s = A.signature_to_octets (get (A.sign_deterministic ska ~message)) in
    Alcotest.(check bool)
      "A refuses to verify" false
      (verdict_a (A.public_key_of_private_key ska) ~context ~message s);
    Alcotest.(check bool)
      "B refuses to verify" false
      (verdict_b (B.verification_key_of_signing_key skb) ~context ~message s)
end

module C44 = Compare (Fips.Mldsa44) (Mldsa.Mldsa44)
module C65 = Compare (Fips.Mldsa65) (Mldsa.Mldsa65)
module C87 = Compare (Fips.Mldsa87) (Mldsa.Mldsa87)

let () =
  Alcotest.run "libjade vs mldsa"
    [
      ( "differential",
        [
          Alcotest.test_case "ML-DSA-44" `Quick (C44.run 1);
          Alcotest.test_case "ML-DSA-65" `Quick (C65.run 2);
          Alcotest.test_case "ML-DSA-87" `Quick (C87.run 3);
        ] );
    ]
