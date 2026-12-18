(* Built when mldsa-native is not installed: no scheme to run. *)

let () =
  prerr_endline "bench_mldsa_native: mldsa-native not installed in this switch";
  Bench_common.main ~backend:"ocaml-mldsa-native" []
