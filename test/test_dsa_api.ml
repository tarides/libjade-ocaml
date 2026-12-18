(* The behaviour of the FIPS view of ML-DSA beyond the known answers: round
   trips, sizes, length and context checks, failing and misbehaving
   generators, rejection of altered inputs, determinism, and the range check
   of expanded private keys. *)

module type S = Libjade.Fips.MLDSA
module type DETERMINISTIC = Libjade.Fips.MLDSA_DETERMINISTIC

(* The view draws from this generator, whose answers each test sets. *)
let source : (int -> string option) ref = ref (fun _ -> None)

module Fips = Libjade.Fips.Make (struct
  let generate n = !source n
end)

let sets : (int * (module S) * (module DETERMINISTIC)) list =
  [
    (44, (module Fips.Mldsa44), (module Libjade_for_testing.Fips.Mldsa44));
    (65, (module Fips.Mldsa65), (module Libjade_for_testing.Fips.Mldsa65));
    (87, (module Fips.Mldsa87), (module Libjade_for_testing.Fips.Mldsa87));
  ]

(* Not random: a reproducible byte stream, enough to drive the API. *)
let stream seed =
  let state = ref seed in
  fun n ->
    String.init n (fun _ ->
        state := (!state * 1103515245) + 12345;
        Char.chr ((!state lsr 16) land 0xff))

(* The generator gives the bytes of [stream seed]. *)
let draw_from seed =
  let s = stream seed in
  source := fun n -> Some (s n)

let error = Alcotest.testable Libjade.Ml_dsa.pp_error ( = )
let bytes = Alcotest.testable Ohex.pp String.equal

let for_all f () =
  List.iter
    (fun (n, m, d) ->
      try f n m d
      with e ->
        Printf.eprintf "ML-DSA-%d\n%!" n;
        raise e)
    sets

let ok r =
  match r with
  | Ok v -> v
  | Error e -> Alcotest.failf "%a" Libjade.Ml_dsa.pp_error e

let flip s i =
  String.mapi (fun j c -> if j = i then Char.chr (Char.code c lxor 1) else c) s

let available _ (module K : S) _ =
  Alcotest.(check bool) "available on this machine" true (K.available ())

let round_trip _ (module K : S) _ =
  draw_from 1;
  let random = stream 100 in
  for i = 1 to 10 do
    let pk, sk = ok (K.keygen ()) in
    let pk' = ok (K.public_key_of_octets (K.public_key_to_octets pk)) in
    let message = random (i * 37) and context = random (i * 25) in
    let s = ok (K.sign ~context sk ~message) in
    let s' = ok (K.signature_of_octets (K.signature_to_octets s)) in
    Alcotest.(check bool) "verifies" true (K.verify ~context pk' ~message s');
    let sk' = ok (K.private_key_of_seed (K.private_key_to_seed sk)) in
    Alcotest.check bytes "same private key from its seed"
      (K.private_key_to_octets sk)
      (K.private_key_to_octets sk');
    Alcotest.check bytes "same public key from its seed"
      (K.public_key_to_octets pk)
      K.(public_key_to_octets (public_key_of_private_key sk'))
  done

let sizes _ (module K : S) _ =
  draw_from 2;
  let pk, sk = ok (K.keygen ()) in
  let s = ok (K.sign sk ~message:"m") in
  Alcotest.(check int) "seed" 32 (String.length (K.private_key_to_seed sk));
  Alcotest.(check int)
    "private key" K.private_key_size
    (String.length (K.private_key_to_octets sk));
  Alcotest.(check int)
    "public key" K.public_key_size
    (String.length (K.public_key_to_octets pk));
  Alcotest.(check int)
    "signature" K.signature_size
    (String.length (K.signature_to_octets s))

let lengths _ (module K : S) _ =
  let expect what expected actual r =
    match r with
    | Ok _ -> Alcotest.failf "%s of %d bytes accepted" what actual
    | Error e ->
        Alcotest.check error what
          (Libjade.Ml_dsa.Invalid_length { what; expected; actual })
          e
  in
  List.iter
    (fun d ->
      let n = K.seed_size + d in
      expect "private key seed" K.seed_size n
        (K.private_key_of_seed (String.make n 'a'));
      let n = K.public_key_size + d in
      expect "public key" K.public_key_size n
        (K.public_key_of_octets (String.make n '\000'));
      let n = K.signature_size + d in
      expect "signature" K.signature_size n
        (K.signature_of_octets (String.make n '\000')))
    [ -1; 1; -K.seed_size ]

(* A failing generator, or one that gives the wrong length, is FIPS's ⊥. *)
let bad_generator _ (module K : S) _ =
  draw_from 4;
  let _, sk = ok (K.keygen ()) in
  let rng_failure what = function
    | Error Libjade.Ml_dsa.Rng_failure -> ()
    | _ -> Alcotest.failf "%s: no Rng_failure" what
  in
  List.iter
    (fun (name, gen) ->
      source := gen;
      rng_failure ("keygen, " ^ name) (K.keygen ());
      rng_failure ("sign, " ^ name) (K.sign sk ~message:""))
    [
      ("failing", fun _ -> None);
      ("short", fun n -> Some (String.make (n - 1) 'x'));
      ("long", fun n -> Some (String.make (n + 1) 'x'));
    ]

let contexts _ (module K : S) _ =
  draw_from 5;
  let pk, sk = ok (K.keygen ()) in
  let message = "message" in
  let c255 = String.make 255 'c' and c256 = String.make 256 'c' in
  let s = ok (K.sign ~context:c255 sk ~message) in
  Alcotest.(check bool)
    "255 bytes verify" true
    (K.verify ~context:c255 pk ~message s);
  Alcotest.(check (result reject error))
    "256 bytes, sign"
    (Error (Libjade.Ml_dsa.Context_too_long 256))
    (Result.map ignore (K.sign ~context:c256 sk ~message));
  Alcotest.(check (result reject error))
    "256 bytes, sign_deterministic"
    (Error (Libjade.Ml_dsa.Context_too_long 256))
    (Result.map ignore (K.sign_deterministic ~context:c256 sk ~message));
  Alcotest.(check bool)
    "256 bytes, verify" false
    (K.verify ~context:c256 pk ~message s);
  (* The default context is the empty one. *)
  let s = ok (K.sign_deterministic sk ~message) in
  Alcotest.(check bool) "default is empty" true (K.verify ~context:"" pk ~message s)

let rejections _ (module K : S) _ =
  draw_from 7;
  let pk, sk = ok (K.keygen ()) in
  let other, _ = ok (K.keygen ()) in
  let message = "a message" and context = "ctx" in
  let s = ok (K.sign ~context sk ~message) in
  let reject what b = Alcotest.(check bool) what false b in
  reject "other message" (K.verify ~context pk ~message:"a messagf" s);
  reject "other context" (K.verify ~context:"cty" pk ~message s);
  reject "no context" (K.verify pk ~message s);
  reject "other key" (K.verify ~context other ~message s);
  let raw = K.signature_to_octets s in
  List.iter
    (fun i ->
      reject
        (Printf.sprintf "bit flipped at %d" i)
        (K.verify ~context pk ~message
           (ok (K.signature_of_octets (flip raw i)))))
    [ 0; 31; 32; K.signature_size / 2; K.signature_size - 1 ]

let determinism _ (module K : S) _ =
  draw_from 8;
  let _, sk = ok (K.keygen ()) in
  let sign () = K.signature_to_octets (ok (K.sign_deterministic sk ~message:"m")) in
  Alcotest.check bytes "deterministic" (sign ()) (sign ());
  source := (fun n -> Some (String.make n '\000'));
  Alcotest.check bytes "hedged with zero rnd = deterministic" (sign ())
    (K.signature_to_octets (ok (K.sign sk ~message:"m")));
  let hedged seed =
    draw_from seed;
    K.signature_to_octets (ok (K.sign sk ~message:"m"))
  in
  let a = hedged 9 and b = hedged 10 in
  Alcotest.(check bool) "hedged differs with rnd" false (String.equal a b)

(* An expanded private key with one s1 coefficient out of [-eta, eta] is
   refused by the deterministic sign, and the same key with that field at the
   largest allowed value is accepted. The first s1 field is the low bits of
   byte 128: 3 bits for eta = 2, 4 bits for eta = 4. *)
let range_check n _ (module D : DETERMINISTIC) =
  let eta, width = if n = 65 then (4, 4) else (2, 3) in
  let { D.private_key = sk; _ } =
    ok (D.keygen_internal ~xi:(String.make 32 'x'))
  in
  let with_field v =
    String.mapi
      (fun i c ->
        if i = 128 then
          Char.chr (Char.code c land lnot ((1 lsl width) - 1) lor v)
        else c)
      sk
  in
  let sign k =
    D.sign ~private_key:k ~context:"" ~message:"m" ~rnd:(String.make 32 '\000')
  in
  Alcotest.(check bool)
    "2 eta accepted" true
    (Result.is_ok (sign (with_field (2 * eta))));
  Alcotest.(check (result reject error))
    "2 eta + 1 refused"
    (Error (Libjade.Ml_dsa.Invalid_encoding "private key"))
    (Result.map ignore (sign (with_field ((2 * eta) + 1))))

let backend_names () =
  let names = List.map (fun (_, (module K : S), _) -> K.backend) sets in
  Alcotest.(check (list string))
    "backends"
    [
      "libjade mldsa44 amd64 avx2 sct";
      "libjade mldsa65 amd64 avx2 sct";
      "libjade mldsa87 amd64 avx2 sct";
    ]
    names

let internal_lengths () =
  let module D = Libjade_for_testing.Fips.Mldsa65 in
  (match D.keygen_internal ~xi:(String.make 31 'a') with
  | Error
      (Libjade.Ml_dsa.Invalid_length
         { what = "xi"; expected = 32; actual = 31 }) ->
      ()
  | _ -> Alcotest.fail "short xi accepted");
  Alcotest.(check bool)
    "short public key" false
    (D.verify ~public_key:"" ~message:"" ~signature:"" ~context:"")

let () =
  let tc name f = Alcotest.test_case name `Quick (for_all f) in
  Alcotest.run "libjade ML-DSA api"
    [
      ( "api",
        [
          tc "available" available;
          tc "round trip" round_trip;
          tc "sizes" sizes;
          tc "lengths" lengths;
          tc "bad generator" bad_generator;
          tc "contexts" contexts;
          tc "rejections" rejections;
          tc "determinism" determinism;
          tc "range check" range_check;
          Alcotest.test_case "backend names" `Quick backend_names;
          Alcotest.test_case "internal lengths" `Quick internal_lengths;
        ] );
    ]
