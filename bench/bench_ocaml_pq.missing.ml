(* Built when mlkem or mldsa is not installed: no scheme to run. *)

let () =
  prerr_endline "bench_ocaml_pq: mlkem or mldsa not installed in this switch";
  Bench_common.main ~backend:"ocaml-pq" []
