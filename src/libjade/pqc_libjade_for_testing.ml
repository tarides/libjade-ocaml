(** Deterministic and expanded-key entry points of pqc-libjade, of type
    {!Pqc_libjade.Ml_kem.DERAND} for ML-KEM and {!Pqc_libjade.Ml_dsa.DERAND}
    for ML-DSA, for known-answer tests only. Protocols use {!Pqc_libjade}
    instead.

    Where {!Pqc_libjade.Mlkem768.available} is [false], every function here
    raises [Invalid_argument], unless a length check fails first. *)

module Mlkem512 : Pqc_libjade.Ml_kem.DERAND =
  Pqc_libjade.For_testing.Mlkem512

module Mlkem768 : Pqc_libjade.Ml_kem.DERAND =
  Pqc_libjade.For_testing.Mlkem768

module Mlkem1024 : Pqc_libjade.Ml_kem.DERAND =
  Pqc_libjade.For_testing.Mlkem1024

module Mldsa44 : Pqc_libjade.Ml_dsa.DERAND =
  Pqc_libjade.For_testing.Mldsa44

module Mldsa65 : Pqc_libjade.Ml_dsa.DERAND =
  Pqc_libjade.For_testing.Mldsa65

module Mldsa87 : Pqc_libjade.Ml_dsa.DERAND =
  Pqc_libjade.For_testing.Mldsa87
