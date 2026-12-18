(* Built when nox-crypto-pq or secret is not installed: no scheme to run. *)

let () =
  prerr_endline "bench_nox: nox-crypto-pq not installed in this switch";
  Bench_common.main ~backend:"nox-crypto-pq" []
