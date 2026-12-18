(** ML-KEM (FIPS 203) and ML-DSA (FIPS 204) on x86-64, from libjade's verified
    assembly.

    The three parameter sets of FIPS 203, each of type {!Ml_kem.S}, and the
    three of FIPS 204, each of type {!Ml_dsa.S}. Both use the names and the
    output orders of their standard, and otherwise follow the opam packages
    [mlkem] and [mldsa]; {!Ml_kem} and {!Ml_dsa} list the differences.

    {2 What is proved}

    They run libjade's [avx2]/[sct] assembly, vendored unmodified from a
    pinned upstream commit (see
    {{:https://github.com/tarides/libjade-ocaml/blob/main/src/libjade/VENDOR.md}VENDOR.md}).
    It is compiled from Jasmin code proved in EasyCrypt to be memory safe
    and, for key generation, encapsulation and decapsulation (with their
    input checks) and ML-DSA's internal key generation, signing and
    verification, functionally correct against FIPS 203 and FIPS 204. The
    standalone key check behind {!Ml_kem.S.encapsulation_key_of_octets} is
    proved safe, not correct; the exported ML-DSA functions are outside the
    correctness proofs; the compilation to assembly is covered by the Jasmin
    compiler's Rocq proof only in part. jasmin-ct checks the Jasmin code to be
    constant time up to the declassifications libjade lists. This binding is
    tested, not proved. The
    {{:https://github.com/tarides/libjade-ocaml/blob/main/REGISTER.md}
    REGISTER.md} of the repository lists everything it relies on without a
    proof.

    {2 Requirements}

    The code needs AVX2, BMI1, BMI2 and POPCNT, and an operating system that
    enables AVX state. Check [available ()] of any module below first (for
    instance {!Mlkem768.available}; all six give the same answer): where it
    is [false], every function that runs libjade raises [Invalid_argument].

    libjade needs large stacks. Measured, in KiB, rounded up:

    {t
      |             | key generation | encaps. / sign | decaps. / verify |
      |-------------|---------------:|---------------:|-----------------:|
      | ML-KEM-512  |              8 |             11 |               12 |
      | ML-KEM-768  |             12 |             16 |               17 |
      | ML-KEM-1024 |             17 |             22 |               24 |
      | ML-DSA-44   |             33 |             78 |               37 |
      | ML-DSA-65   |             60 |            114 |               63 |
      | ML-DSA-87   |             93 |            165 |               96 |
    }

    Each function first touches the stack it is about to use, page by page,
    so that a thread whose stack is too small faults on its guard page, and
    the process crashes, instead of writing below it; it does not raise.
    musl's default thread stack, 128 KiB, is too small to sign with ML-DSA-87.

    {2 Runtime}

    Each call into libjade runs to completion without returning to the OCaml
    runtime: no other thread of the domain runs, signals wait, and in OCaml 5
    a collection requested by another domain waits. Signing and verification
    hash the whole message in that one call (about 1.6 ns per byte with
    ML-DSA-65): bound the size of untrusted messages.

    {2 Secrets}

    Keys, seeds and shared secret keys are OCaml strings. The garbage
    collector may copy them, and nothing overwrites them when they become
    unreachable (libjade's headers state that each function overwrites with
    zeros the stack it used). Polymorphic equality, hashing and [Marshal] see
    their contents, equality in variable time; the [_to_octets] and
    [_to_seed] functions return the stored string itself. *)

module Ml_kem = Ml_kem
(** The module types and the error type of the ML-KEM modules. *)

module Mlkem512 : Ml_kem.S
(** ML-KEM-512 (FIPS 203, security category 1). *)

module Mlkem768 : Ml_kem.S
(** ML-KEM-768 (FIPS 203, security category 3). *)

module Mlkem1024 : Ml_kem.S
(** ML-KEM-1024 (FIPS 203, security category 5). *)

module Ml_dsa = Ml_dsa
(** The module types and the error type of the ML-DSA modules. *)

module Mldsa44 : Ml_dsa.S
(** ML-DSA-44 (FIPS 204, security category 2). *)

module Mldsa65 : Ml_dsa.S
(** ML-DSA-65 (FIPS 204, security category 3). *)

module Mldsa87 : Ml_dsa.S
(** ML-DSA-87 (FIPS 204, security category 5). *)

(** {1 Views}

    The same six parameter sets under the names of a standard, for code
    written against one: {!Fips} uses the names, algorithm names and orders
    of FIPS 203 and FIPS 204 ([keygen], [encaps], [decaps]; [keygen], [sign],
    [verify]); {!Native} those of the C interface that implementations share
    (NIST's [api.h]: [keypair], [enc], [dec]; [keypair], [signature],
    [verify]). Each view's types are those of the module it shows: a key
    made through one view serves in the others.

    Both standards keep randomness out of the caller's hands: FIPS 203 and
    FIPS 204 have the cryptographic module generate it, and [api.h]'s
    functions call a [randombytes] that the application links in once. A
    view is applied, once, to the random generator it draws from, and its
    key generation, encapsulation and signing take no randomness argument.
    This makes the generator part of the view, not of each call; it does not
    make it an approved RBG, which this package cannot vouch for. *)

(** A random generator: [generate n] is [Some s], [n] bytes, or [None] if it
    failed. Both views turn [None], and bytes of another length, into
    [Error Rng_failure], FIPS's ⊥. FIPS 203 and FIPS 204 require an approved
    RBG (SP 800-90A, -90B and -90C) with a security strength of at least 128,
    192 or 256 bits for ML-KEM-512, -768 or -1024, and of at least 192 or 256
    bits for ML-DSA-65 or -87 (ML-DSA-44: 128, and 192 to keep category 2);
    choosing one is the application's responsibility. *)
module type RNG = sig
  val generate : int -> string option
end

(** FIPS 203 and FIPS 204, drawing from the generator it is applied to. *)
module Fips (_ : RNG) : sig
  module Mlkem512 :
    Ml_kem.Fips.S
      with type encapsulation_key = Mlkem512.encapsulation_key
       and type decapsulation_key = Mlkem512.decapsulation_key
       and type ciphertext = Mlkem512.ciphertext
       and type shared_secret_key = Mlkem512.shared_secret_key
  module Mlkem768 :
    Ml_kem.Fips.S
      with type encapsulation_key = Mlkem768.encapsulation_key
       and type decapsulation_key = Mlkem768.decapsulation_key
       and type ciphertext = Mlkem768.ciphertext
       and type shared_secret_key = Mlkem768.shared_secret_key
  module Mlkem1024 :
    Ml_kem.Fips.S
      with type encapsulation_key = Mlkem1024.encapsulation_key
       and type decapsulation_key = Mlkem1024.decapsulation_key
       and type ciphertext = Mlkem1024.ciphertext
       and type shared_secret_key = Mlkem1024.shared_secret_key
  module Mldsa44 :
    Ml_dsa.Fips.S
      with type public_key = Mldsa44.public_key
       and type private_key = Mldsa44.private_key
       and type signature = Mldsa44.signature
  module Mldsa65 :
    Ml_dsa.Fips.S
      with type public_key = Mldsa65.public_key
       and type private_key = Mldsa65.private_key
       and type signature = Mldsa65.signature
  module Mldsa87 :
    Ml_dsa.Fips.S
      with type public_key = Mldsa87.public_key
       and type private_key = Mldsa87.private_key
       and type signature = Mldsa87.signature
end

(** The native C interface, drawing from the generator it is applied to. *)
module Native (_ : RNG) : sig
  module Mlkem512 :
    Ml_kem.Native.S
      with type public_key = Mlkem512.encapsulation_key
       and type secret_key = Mlkem512.decapsulation_key
       and type ciphertext = Mlkem512.ciphertext
       and type shared_secret = Mlkem512.shared_secret_key
  module Mlkem768 :
    Ml_kem.Native.S
      with type public_key = Mlkem768.encapsulation_key
       and type secret_key = Mlkem768.decapsulation_key
       and type ciphertext = Mlkem768.ciphertext
       and type shared_secret = Mlkem768.shared_secret_key
  module Mlkem1024 :
    Ml_kem.Native.S
      with type public_key = Mlkem1024.encapsulation_key
       and type secret_key = Mlkem1024.decapsulation_key
       and type ciphertext = Mlkem1024.ciphertext
       and type shared_secret = Mlkem1024.shared_secret_key
  module Mldsa44 :
    Ml_dsa.Native.S
      with type public_key = Mldsa44.public_key
       and type secret_key = Mldsa44.private_key
       and type signature = Mldsa44.signature
  module Mldsa65 :
    Ml_dsa.Native.S
      with type public_key = Mldsa65.public_key
       and type secret_key = Mldsa65.private_key
       and type signature = Mldsa65.signature
  module Mldsa87 :
    Ml_dsa.Native.S
      with type public_key = Mldsa87.public_key
       and type secret_key = Mldsa87.private_key
       and type signature = Mldsa87.signature
end

(**/**)

(* The deterministic entry points, for libjade.for_testing, which
   re-exports them; not for applications. *)
module For_testing : sig
  module Mlkem512 : Ml_kem.DERAND
  module Mlkem768 : Ml_kem.DERAND
  module Mlkem1024 : Ml_kem.DERAND
  module Mldsa44 : Ml_dsa.DERAND
  module Mldsa65 : Ml_dsa.DERAND
  module Mldsa87 : Ml_dsa.DERAND

  module Fips : sig
    module Mlkem512 : Ml_kem.Fips.INTERNAL
    module Mlkem768 : Ml_kem.Fips.INTERNAL
    module Mlkem1024 : Ml_kem.Fips.INTERNAL
    module Mldsa44 : Ml_dsa.Fips.INTERNAL
    module Mldsa65 : Ml_dsa.Fips.INTERNAL
    module Mldsa87 : Ml_dsa.Fips.INTERNAL
  end

  module Native : sig
    module Mlkem512 : Ml_kem.Native.DERAND
    module Mlkem768 : Ml_kem.Native.DERAND
    module Mlkem1024 : Ml_kem.Native.DERAND
    module Mldsa44 : Ml_dsa.Native.DERAND
    module Mldsa65 : Ml_dsa.Native.DERAND
    module Mldsa87 : Ml_dsa.Native.DERAND
  end
end
