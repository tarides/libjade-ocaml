(** ML-KEM (FIPS 203) and ML-DSA (FIPS 204) on x86-64, from libjade's verified
    assembly.

    The three parameter sets of FIPS 203, each of type {!Ml_kem.S}: the
    interface of the opam package [mlkem]. The three parameter sets of
    FIPS 204, each of type {!Ml_dsa.S}: the interface of the opam package
    [mldsa], with the key names of FIPS 204 and the differences listed in
    {!Ml_dsa}. They run libjade's [avx2]/[sct] implementations, vendored
    unmodified from a pinned upstream commit (see [VENDOR.md]). Their
    functional correctness and memory safety are proved in EasyCrypt upstream;
    what this binding adds and what it trusts are listed in the repository's
    [REGISTER.md].

    The code needs AVX2, BMI1, BMI2 and POPCNT, and an operating system that
    enables AVX state. Check [available ()] first: where it is [false], every
    function that runs libjade raises [Invalid_argument].

    libjade's ML-DSA uses large stack frames: up to 170 KB to sign with
    ML-DSA-87, 118 KB with ML-DSA-65 and 81 KB with ML-DSA-44. A thread with a
    smaller stack (musl's default is 128 KB) crashes. *)

module Ml_kem = Pqc_libjade_internal.Ml_kem
(** The module types and the error type of the ML-KEM modules. *)

module Mlkem512 : Ml_kem.S
module Mlkem768 : Ml_kem.S
module Mlkem1024 : Ml_kem.S

module Ml_dsa = Pqc_libjade_internal.Ml_dsa
(** The module types and the error type of the ML-DSA modules. *)

module Mldsa44 : Ml_dsa.S
module Mldsa65 : Ml_dsa.S
module Mldsa87 : Ml_dsa.S
