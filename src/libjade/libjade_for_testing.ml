(** Deterministic and expanded-key entry points of the [libjade] package, of
    type {!Libjade.Ml_kem.DERAND} for ML-KEM and {!Libjade.Ml_dsa.DERAND} for
    ML-DSA, for known-answer tests only. Protocols use {!Libjade}
    instead.

    Where {!Libjade.Mlkem768.available} is [false], every function here
    raises [Invalid_argument], unless a length check fails first. *)

module Mlkem512 : Libjade.Ml_kem.DERAND =
  Libjade.For_testing.Mlkem512

module Mlkem768 : Libjade.Ml_kem.DERAND =
  Libjade.For_testing.Mlkem768

module Mlkem1024 : Libjade.Ml_kem.DERAND =
  Libjade.For_testing.Mlkem1024

module Mldsa44 : Libjade.Ml_dsa.DERAND =
  Libjade.For_testing.Mldsa44

module Mldsa65 : Libjade.Ml_dsa.DERAND =
  Libjade.For_testing.Mldsa65

module Mldsa87 : Libjade.Ml_dsa.DERAND =
  Libjade.For_testing.Mldsa87
