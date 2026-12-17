(** Deterministic and expanded-key entry points of pqc-libjade, of type
    {!Pqc_libjade.Ml_kem.DERAND} for ML-KEM and {!Pqc_libjade.Ml_dsa.DERAND}
    for ML-DSA, for known-answer tests only. Protocols use {!Pqc_libjade}
    instead. *)

module Mlkem512 : Pqc_libjade.Ml_kem.DERAND =
  Pqc_libjade_internal.Derand.Make (Pqc_libjade_internal.Raw512)

module Mlkem768 : Pqc_libjade.Ml_kem.DERAND =
  Pqc_libjade_internal.Derand.Make (Pqc_libjade_internal.Raw768)

module Mlkem1024 : Pqc_libjade.Ml_kem.DERAND =
  Pqc_libjade_internal.Derand.Make (Pqc_libjade_internal.Raw1024)

module Mldsa44 : Pqc_libjade.Ml_dsa.DERAND =
  Pqc_libjade_internal.Dsa_derand.Make (Pqc_libjade_internal.Raw_dsa44)

module Mldsa65 : Pqc_libjade.Ml_dsa.DERAND =
  Pqc_libjade_internal.Dsa_derand.Make (Pqc_libjade_internal.Raw_dsa65)

module Mldsa87 : Pqc_libjade.Ml_dsa.DERAND =
  Pqc_libjade_internal.Dsa_derand.Make (Pqc_libjade_internal.Raw_dsa87)
