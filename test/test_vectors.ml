(* Known-answer tests for libjade's ML-KEM, from external oracles only:
   NIST ACVP, C2SP CCTV and C2SP Wycheproof (see vectors/REVISIONS). Every
   check goes through the OCaml API: the FIPS view (Libjade.Fips.MLKEM)
   or its deterministic counterpart in libjade.for_testing
   (Libjade.Fips.MLKEM_DETERMINISTIC). No test here draws randomness, so the
   view is applied to a generator that always fails. *)

module type S = Libjade.Fips.MLKEM
module type DETERMINISTIC = Libjade.Fips.MLKEM_DETERMINISTIC

module Fips = Libjade.Fips.Make (struct
  let generate _ = None
end)

type set = { n : int; kem : (module S); derand : (module DETERMINISTIC) }

let sets =
  [
    {
      n = 512;
      kem = (module Fips.Mlkem512);
      derand = (module Libjade_for_testing.Fips.Mlkem512);
    };
    {
      n = 768;
      kem = (module Fips.Mlkem768);
      derand = (module Libjade_for_testing.Fips.Mlkem768);
    };
    {
      n = 1024;
      kem = (module Fips.Mlkem1024);
      derand = (module Libjade_for_testing.Fips.Mlkem1024);
    };
  ]

let set_of_name name =
  List.find (fun s -> Printf.sprintf "ML-KEM-%d" s.n = name) sets

let hex = Ohex.decode
let bytes = Alcotest.testable Ohex.pp String.equal
let check_bytes msg expected actual = Alcotest.check bytes msg expected actual

let ok msg = function
  | Ok v -> v
  | Error e -> Alcotest.failf "%s: %a" msg Libjade.Ml_kem.pp_error e

let is_error = function Ok _ -> false | Error _ -> true

open Yojson.Safe.Util

let field name json = hex (member name json |> to_string)

let groups file =
  Yojson.Safe.from_file file |> member "testGroups" |> to_list

let tests group = member "tests" group |> to_list
let param group = member "parameterSet" group |> to_string

(* ACVP *)

let acvp_keygen () =
  List.iter
    (fun g ->
      let s = set_of_name (param g) in
      let module D = (val s.derand) in
      let module K = (val s.kem) in
      List.iter
        (fun t ->
          let d = field "d" t and z = field "z" t in
          let { D.encapsulation_key = ek; decapsulation_key = dk } =
            ok "keygen" (D.keygen_internal ~d ~z)
          in
          check_bytes "dk" (field "dk" t) dk;
          check_bytes "ek" (field "ek" t) ek;
          let key = ok "of_seed" (K.decapsulation_key_of_seed (d ^ z)) in
          check_bytes "ek via S" ek
            K.(
              encapsulation_key_to_octets
                (encapsulation_key_of_decapsulation_key key));
          check_bytes "seed" (d ^ z) (K.decapsulation_key_to_seed key))
        (tests g))
    (groups "vectors/acvp/ML-KEM-keyGen-FIPS203.json")

let acvp_encap_decap () =
  List.iter
    (fun g ->
      let s = set_of_name (param g) in
      let module D = (val s.derand) in
      let passed t = member "testPassed" t |> to_bool in
      List.iter
        (fun t ->
          match member "function" g |> to_string with
          | "encapsulation" ->
              let { D.shared_secret_key = k; ciphertext = c } =
                ok "encapsulate"
                  (D.encaps_internal ~encapsulation_key:(field "ek" t)
                     ~m:(field "m" t))
              in
              check_bytes "c" (field "c" t) c;
              check_bytes "k" (field "k" t) k
          | "decapsulation" ->
              let k =
                ok "decapsulate"
                  (D.decaps_internal ~decapsulation_key:(field "dk" t)
                     ~ciphertext:(field "c" t))
              in
              check_bytes "k" (field "k" t) k
          | "decapsulationKeyCheck" ->
              Alcotest.(check bool)
                "decapsulation key check" (passed t)
                (D.check_decapsulation_key (field "dk" t))
          | "encapsulationKeyCheck" ->
              Alcotest.(check bool)
                "encapsulation key check" (passed t)
                (D.check_encapsulation_key (field "ek" t))
          | f -> Alcotest.failf "unknown ACVP function %s" f)
        (tests g))
    (groups "vectors/acvp/ML-KEM-encapDecap-FIPS203.json")

(* Wycheproof *)

let wycheproof kind f () =
  List.iter
    (fun s ->
      let file = Printf.sprintf "vectors/wycheproof/mlkem_%d_%s.json" s.n kind in
      List.iter
        (fun g ->
          List.iter
            (fun t ->
              let valid = member "result" t |> to_string = "valid" in
              let id = member "tcId" t |> to_int in
              try f s ~valid t
              with e ->
                Printf.eprintf "%s tcId %d failed\n%!" file id;
                raise e)
            (tests g))
        (groups file))
    sets

let wp_keygen_seed s ~valid t =
  let module K = (val s.kem) in
  let module D = (val s.derand) in
  assert valid;
  let seed = field "seed" t in
  let key = ok "of_seed" (K.decapsulation_key_of_seed seed) in
  check_bytes "ek" (field "ek" t)
    K.(encapsulation_key_to_octets (encapsulation_key_of_decapsulation_key key));
  let { D.decapsulation_key = dk; _ } =
    ok "keygen"
      (D.keygen_internal ~d:(String.sub seed 0 32) ~z:(String.sub seed 32 32))
  in
  check_bytes "dk" (field "dk" t) dk

let wp_encaps s ~valid t =
  let module K = (val s.kem) in
  let module D = (val s.derand) in
  let ek = field "ek" t and m = field "m" t in
  let r = D.encaps_internal ~encapsulation_key:ek ~m in
  if valid then (
    let { D.shared_secret_key = k; ciphertext = c } = ok "encapsulate" r in
    check_bytes "c" (field "c" t) c;
    check_bytes "K" (field "K" t) k)
  else (
    Alcotest.(check bool) "derand rejects" true (is_error r);
    Alcotest.(check bool)
      "of_octets rejects" true
      (is_error (K.encapsulation_key_of_octets ek)))

let wp_semi_expanded_decaps s ~valid t =
  let module D = (val s.derand) in
  let r =
    D.decaps_internal ~decapsulation_key:(field "dk" t)
      ~ciphertext:(field "c" t)
  in
  if valid then check_bytes "K" (field "K" t) (ok "decapsulate" r)
  else Alcotest.(check bool) "rejected" true (is_error r)

let wp_test s ~valid t =
  let module K = (val s.kem) in
  let key = K.decapsulation_key_of_seed (field "seed" t) in
  let c = K.ciphertext_of_octets (field "c" t) in
  match (key, c) with
  | Ok key, Ok c ->
      Alcotest.(check bool) "valid" true valid;
      (match member "ek" t with
      | `Null -> ()
      | _ ->
          check_bytes "ek" (field "ek" t)
            K.(
              encapsulation_key_to_octets
                (encapsulation_key_of_decapsulation_key key)));
      check_bytes "K" (field "K" t) K.(shared_secret_key_to_octets (decaps key c))
  | _ -> Alcotest.(check bool) "invalid" false valid

(* CCTV *)

let lines file =
  In_channel.with_open_text file In_channel.input_all
  |> String.split_on_char '\n'
  |> List.filter (fun l -> String.trim l <> "")

let fields file =
  List.map
    (fun l ->
      match String.split_on_char '=' l with
      | [ k; v ] -> (String.trim k, hex (String.trim v))
      | _ -> Alcotest.failf "%s: bad line" file)
    (lines file)

let cctv_modulus () =
  List.iter
    (fun s ->
      let module K = (val s.kem) in
      let module D = (val s.derand) in
      let keys = lines (Printf.sprintf "modulus%d.txt" s.n) in
      Alcotest.(check bool) "vectors present" true (keys <> []);
      List.iter
        (fun l ->
          let ek = hex l in
          Alcotest.(check bool)
            "of_octets rejects" true
            (is_error (K.encapsulation_key_of_octets ek));
          Alcotest.(check bool)
            "check rejects" false
            (D.check_encapsulation_key ek))
        keys)
    sets

let cctv_strcmp () =
  List.iter
    (fun s ->
      let module D = (val s.derand) in
      let f = fields (Printf.sprintf "vectors/cctv/strcmp/ML-KEM-%d.txt" s.n) in
      let k =
        ok "decapsulate"
          (D.decaps_internal ~decapsulation_key:(List.assoc "dk" f)
             ~ciphertext:(List.assoc "c" f))
      in
      check_bytes "K" (List.assoc "K" f) k)
    sets

let () =
  let tc name f = Alcotest.test_case name `Quick f in
  Alcotest.run "libjade vectors"
    [
      ( "acvp",
        [ tc "keyGen" acvp_keygen; tc "encapDecap" acvp_encap_decap ] );
      ( "wycheproof",
        [
          tc "keygen_seed" (wycheproof "keygen_seed_test" wp_keygen_seed);
          tc "encaps" (wycheproof "encaps_test" wp_encaps);
          tc "semi_expanded_decaps"
            (wycheproof "semi_expanded_decaps_test" wp_semi_expanded_decaps);
          tc "test" (wycheproof "test" wp_test);
        ] );
      ( "cctv",
        [
          tc "modulus" cctv_modulus;
          tc "strcmp" cctv_strcmp;
        ] );
    ]
