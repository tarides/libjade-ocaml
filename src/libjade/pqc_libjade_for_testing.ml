(** Deterministic and expanded-key ML-KEM entry points of pqc-libjade, each of
    type {!Pqc_libjade.Ml_kem.DERAND}, for known-answer tests only. Protocols
    use {!Pqc_libjade} instead. *)

module Mlkem512 : Pqc_libjade.Ml_kem.DERAND =
  Pqc_libjade_internal.Derand.Make (Pqc_libjade_internal.Raw512)

module Mlkem768 : Pqc_libjade.Ml_kem.DERAND =
  Pqc_libjade_internal.Derand.Make (Pqc_libjade_internal.Raw768)

module Mlkem1024 : Pqc_libjade.Ml_kem.DERAND =
  Pqc_libjade_internal.Derand.Make (Pqc_libjade_internal.Raw1024)
