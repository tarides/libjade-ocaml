(** ML-KEM (FIPS 203) on x86-64, from libjade's verified assembly.

    The three parameter sets of FIPS 203, each of type {!Ml_kem.S}: the
    interface of the opam package [mlkem]. They run libjade's [avx2]/[sct]
    implementations, vendored unmodified from a pinned upstream commit
    (see [VENDOR.md]). Their functional correctness and memory safety are
    proved in EasyCrypt upstream; what this binding adds and what it trusts
    are listed in the repository's [REGISTER.md].

    The code needs AVX2, BMI1, BMI2 and POPCNT, and an operating system that
    enables AVX state. Check {!Ml_kem.S.available} first: where it is
    [false], every function that runs libjade raises [Invalid_argument]. *)

module Ml_kem = Pqc_libjade_internal.Ml_kem
(** The module types and the error type of the parameter-set modules. *)

module Mlkem512 : Ml_kem.S
module Mlkem768 : Ml_kem.S
module Mlkem1024 : Ml_kem.S
