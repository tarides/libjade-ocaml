(* Known-answer tests for libjade's ML-DSA, from external oracles only:
   NIST ACVP and C2SP Wycheproof (see vectors/REVISIONS). Every check goes
   through the OCaml API: the FIPS view (Libjade.Fips.MLDSA) or its
   deterministic counterpart in libjade.for_testing
   (Libjade.Fips.MLDSA_DETERMINISTIC). The view is applied to a generator whose
   next answer a test sets: hedged signing takes the vectors' rnd from it.

   libjade provides pure ML-DSA through ML-DSA.Sign and ML-DSA.Verify only.
   The ACVP groups for the internal interface, external mu and HashML-DSA, and
   the Wycheproof cases that give only mu, have no entry point to test: they
   are skipped, and counted, so that a change in the files shows. *)

module type S = Libjade.Fips.MLDSA
module type DETERMINISTIC = Libjade.Fips.MLDSA_DETERMINISTIC

let next = ref None

module Fips = Libjade.Fips.Make (struct
  let generate _ = !next
end)

type set = { n : int; dsa : (module S); derand : (module DETERMINISTIC) }

let sets =
  [
    {
      n = 44;
      dsa = (module Fips.Mldsa44);
      derand = (module Libjade_for_testing.Fips.Mldsa44);
    };
    {
      n = 65;
      dsa = (module Fips.Mldsa65);
      derand = (module Libjade_for_testing.Fips.Mldsa65);
    };
    {
      n = 87;
      dsa = (module Fips.Mldsa87);
      derand = (module Libjade_for_testing.Fips.Mldsa87);
    };
  ]

let set_of_name name =
  List.find (fun s -> Printf.sprintf "ML-DSA-%d" s.n = name) sets

let hex = Ohex.decode
let bytes = Alcotest.testable Ohex.pp String.equal
let check_bytes msg expected actual = Alcotest.check bytes msg expected actual
let error = Alcotest.testable Libjade.Ml_dsa.pp_error ( = )

let ok msg = function
  | Ok v -> v
  | Error e -> Alcotest.failf "%s: %a" msg Libjade.Ml_dsa.pp_error e

let zeros = String.make 32 '\000'

open Yojson.Safe.Util

let field name json = hex (member name json |> to_string)

let groups file =
  Yojson.Safe.from_file file |> member "testGroups" |> to_list

let tests group = member "tests" group |> to_list
let str name json = member name json |> to_string

(* Counts what each test ran and skipped, checked against the files. *)
let expect_counts what ~ran ~skipped (r, s) =
  Alcotest.(check (pair int int)) (what ^ ": tests run, skipped") (ran, skipped)
    (r, s)

(* ACVP *)

let acvp_keygen () =
  let ran = ref 0 in
  List.iter
    (fun g ->
      let s = set_of_name (str "parameterSet" g) in
      let module D = (val s.derand) in
      let module K = (val s.dsa) in
      List.iter
        (fun t ->
          incr ran;
          let seed = field "seed" t in
          let { D.public_key = pk; private_key = sk } =
            ok "keygen" (D.keygen_internal ~xi:seed)
          in
          check_bytes "sk" (field "sk" t) sk;
          check_bytes "pk" (field "pk" t) pk;
          let key = ok "of_seed" (K.private_key_of_seed seed) in
          check_bytes "sk via S" sk (K.private_key_to_octets key);
          check_bytes "pk via S" pk
            K.(public_key_to_octets (public_key_of_private_key key));
          check_bytes "seed" seed (K.private_key_to_seed key))
        (tests g))
    (groups "vectors/acvp/ML-DSA-keyGen-FIPS204.json");
  expect_counts "keyGen" ~ran:75 ~skipped:0 (!ran, 0)

(* The groups libjade can run: ML-DSA.Sign and ML-DSA.Verify, pure. *)
let pure g =
  str "signatureInterface" g = "external"
  && str "preHash" g = "pure"
  && not (member "externalMu" g |> to_bool)

let acvp_siggen () =
  let ran = ref 0 and skipped = ref 0 in
  List.iter
    (fun g ->
      if not (pure g) then skipped := !skipped + List.length (tests g)
      else
        let s = set_of_name (str "parameterSet" g) in
        let module D = (val s.derand) in
        let deterministic = member "deterministic" g |> to_bool in
        List.iter
          (fun t ->
            incr ran;
            let randomness = if deterministic then zeros else field "rnd" t in
            let signature =
              ok "sign"
                (D.sign ~private_key:(field "sk" t)
                   ~context:(field "context" t) ~message:(field "message" t)
                   ~rnd:randomness)
            in
            check_bytes "signature" (field "signature" t) signature)
          (tests g))
    (groups "vectors/acvp/ML-DSA-sigGen-FIPS204.json");
  expect_counts "sigGen" ~ran:90 ~skipped:270 (!ran, !skipped)

let acvp_sigver () =
  let ran = ref 0 and skipped = ref 0 in
  List.iter
    (fun g ->
      if not (pure g) then skipped := !skipped + List.length (tests g)
      else
        let s = set_of_name (str "parameterSet" g) in
        let module K = (val s.dsa) in
        List.iter
          (fun t ->
            incr ran;
            let pk = ok "pk" (K.public_key_of_octets (field "pk" t)) in
            let verdict =
              match K.signature_of_octets (field "signature" t) with
              | Error _ -> false
              | Ok signature ->
                  K.verify ~context:(field "context" t) pk
                    ~message:(field "message" t) signature
            in
            Alcotest.(check bool)
              (Printf.sprintf "tcId %d" (member "tcId" t |> to_int))
              (member "testPassed" t |> to_bool)
              verdict)
          (tests g))
    (groups "vectors/acvp/ML-DSA-sigVer-FIPS204.json");
  expect_counts "sigVer" ~ran:45 ~skipped:135 (!ran, !skipped)

(* Wycheproof *)

let wycheproof kind f ~ran:expected_ran ~skipped:expected_skipped () =
  let ran = ref 0 and skipped = ref 0 in
  List.iter
    (fun s ->
      let file = Printf.sprintf "vectors/wycheproof/mldsa_%d_%s.json" s.n kind in
      List.iter
        (fun g ->
          List.iter
            (fun t ->
              let valid = str "result" t = "valid" in
              let id = member "tcId" t |> to_int in
              try if f s g ~valid t then incr ran else incr skipped
              with e ->
                Printf.eprintf "%s tcId %d failed\n%!" file id;
                raise e)
            (tests g))
        (groups file))
    sets;
  expect_counts kind ~ran:expected_ran ~skipped:expected_skipped
    (!ran, !skipped)

let flag name t = List.mem (`String name) (member "flags" t |> to_list)
let opt_field name t = match member name t with `Null -> "" | _ -> field name t

(* A case with mu and no message is for Sign_internal or Verify_internal. *)
let mu_only t = member "msg" t = `Null

(* Each wp_ function returns false for a case it skips. *)
let wp_sign_seed s g ~valid t =
  (not (mu_only t))
  &&
  let module K = (val s.dsa) in
  let context = opt_field "ctx" t and message = field "msg" t in
  match K.private_key_of_seed (field "privateSeed" g) with
  | Error (Invalid_length _) ->
      Alcotest.(check bool) "bad seed length is invalid" false valid;
      Alcotest.(check bool) "flagged" true (flag "IncorrectPrivateKeyLength" t);
      true
  | Error e -> Alcotest.failf "of_seed: %a" Libjade.Ml_dsa.pp_error e
  | Ok key -> (
      check_bytes "pk" (field "publicKey" g)
        K.(public_key_to_octets (public_key_of_private_key key));
      let r =
        if member "rnd" t = `Null then
          K.sign_deterministic ~context key ~message
        else (
          next := Some (field "rnd" t);
          K.sign ~context key ~message)
      in
      match r with
      | Ok signature ->
          Alcotest.(check bool) "valid" true valid;
          check_bytes "signature" (field "sig" t) (K.signature_to_octets signature);
          true
      | Error e ->
          Alcotest.(check bool) "invalid" false valid;
          Alcotest.check error "context" (Context_too_long (String.length context)) e;
          true)

let wp_sign_noseed s g ~valid t =
  (not (mu_only t))
  &&
  let module D = (val s.derand) in
  let r =
    D.sign
      ~private_key:(field "privateKey" g)
      ~context:(opt_field "ctx" t) ~message:(field "msg" t)
      ~rnd:(if member "rnd" t = `Null then zeros else field "rnd" t)
  in
  (match r with
  | Ok signature ->
      Alcotest.(check bool) "valid" true valid;
      check_bytes "signature" (field "sig" t) signature
  | Error e -> (
      Alcotest.(check bool) "invalid" false valid;
      match e with
      | Invalid_length _ -> assert (flag "IncorrectPrivateKeyLength" t)
      | Invalid_encoding _ -> assert (flag "InvalidPrivateKey" t)
      | Context_too_long _ -> assert (flag "InvalidContext" t)
      | Signing_failed -> Alcotest.fail "signing failed"
      | Rng_failure -> Alcotest.fail "no generator is used here"));
  true

let wp_verify s g ~valid t =
  let module K = (val s.dsa) in
  let verdict =
    match
      ( K.public_key_of_octets (field "publicKey" g),
        K.signature_of_octets (field "sig" t) )
    with
    | Ok pk, Ok signature ->
        K.verify ~context:(opt_field "ctx" t) pk ~message:(field "msg" t)
          signature
    | _ -> false
  in
  Alcotest.(check bool) "verdict" valid verdict;
  true

let () =
  let tc name f = Alcotest.test_case name `Quick f in
  Alcotest.run "libjade ML-DSA vectors"
    [
      ( "acvp",
        [
          tc "keyGen" acvp_keygen;
          tc "sigGen" acvp_siggen;
          tc "sigVer" acvp_sigver;
        ] );
      ( "wycheproof",
        [
          tc "sign_seed"
            (wycheproof "sign_seed_test" wp_sign_seed ~ran:245 ~skipped:42);
          tc "sign_noseed"
            (wycheproof "sign_noseed_test" wp_sign_noseed ~ran:193 ~skipped:27);
          tc "verify" (wycheproof "verify_test" wp_verify ~ran:631 ~skipped:0);
        ] );
    ]
