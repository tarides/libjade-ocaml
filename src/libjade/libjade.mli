(** ML-KEM (FIPS 203) and ML-DSA (FIPS 204) on x86-64, from libjade's verified
    assembly.

    The three parameter sets of FIPS 203 and the three of FIPS 204, in two
    views of the same code: {!Fips}, under the names, algorithm names and
    orders of FIPS 203 and FIPS 204, and {!Native}, under those of the C
    interface that implementations share (NIST's [api.h]). Both are applied,
    once, to the random generator they draw from ({!RNG}), and share their
    types ({!Types}): a key made through one serves in the other.

    {2 What is proved}

    They run libjade's [avx2]/[sct] assembly, vendored unmodified from a
    pinned upstream commit (see
    {{:https://github.com/tarides/libjade-ocaml/blob/main/src/libjade/VENDOR.md}VENDOR.md}).
    It is compiled from Jasmin code proved in EasyCrypt to be memory safe
    and, for key generation, encapsulation and decapsulation (with their
    input checks) and ML-DSA's internal key generation, signing and
    verification, functionally correct against FIPS 203 and FIPS 204. The
    standalone key check behind {!Ml_kem.Fips.S.encapsulation_key_of_octets} is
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
    enables AVX state. Check [available ()] of any module of a view first (all
    give the same answer): where it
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
(** The error type and the module types of the ML-KEM views. *)

module Ml_dsa = Ml_dsa
(** The error type and the module types of the ML-DSA views. *)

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

(** The types of each parameter set's keys, ciphertexts, secrets and
    signatures, named as in libjade's C interface, and shared by the two
    views. *)
module Types : sig
  module Mlkem512 : sig
    type public_key
    type secret_key
    type ciphertext
    type shared_secret
  end
  (** ML-KEM-512 (FIPS 203, security category 1). *)

  module Mlkem768 : sig
    type public_key
    type secret_key
    type ciphertext
    type shared_secret
  end
  (** ML-KEM-768 (FIPS 203, security category 3). *)

  module Mlkem1024 : sig
    type public_key
    type secret_key
    type ciphertext
    type shared_secret
  end
  (** ML-KEM-1024 (FIPS 203, security category 5). *)

  module Mldsa44 : sig
    type verification_key
    type signing_key
    type signature
  end
  (** ML-DSA-44 (FIPS 204, security category 2). *)

  module Mldsa65 : sig
    type verification_key
    type signing_key
    type signature
  end
  (** ML-DSA-65 (FIPS 204, security category 3). *)

  module Mldsa87 : sig
    type verification_key
    type signing_key
    type signature
  end
  (** ML-DSA-87 (FIPS 204, security category 5). *)
end

(** {1 Views}

    Both standards keep randomness out of the caller's hands: FIPS 203 and
    FIPS 204 have the cryptographic module generate it, and [api.h]'s
    functions call a [randombytes] that the application links in once. A
    view is applied, once, to the random generator it draws from, and its
    key generation, encapsulation and signing take no randomness argument.
    This makes the generator part of the view, not of each call; it does not
    make it an approved RBG, which this package cannot vouch for. *)

(** FIPS 203 and FIPS 204: [keygen], [encaps], [decaps]; [keygen], [sign],
    [sign_deterministic], [verify]. *)
module Fips (_ : RNG) : sig
  module Mlkem512 :
    Ml_kem.Fips.S
      with type encapsulation_key = Types.Mlkem512.public_key
       and type decapsulation_key = Types.Mlkem512.secret_key
       and type ciphertext = Types.Mlkem512.ciphertext
       and type shared_secret_key = Types.Mlkem512.shared_secret
  module Mlkem768 :
    Ml_kem.Fips.S
      with type encapsulation_key = Types.Mlkem768.public_key
       and type decapsulation_key = Types.Mlkem768.secret_key
       and type ciphertext = Types.Mlkem768.ciphertext
       and type shared_secret_key = Types.Mlkem768.shared_secret
  module Mlkem1024 :
    Ml_kem.Fips.S
      with type encapsulation_key = Types.Mlkem1024.public_key
       and type decapsulation_key = Types.Mlkem1024.secret_key
       and type ciphertext = Types.Mlkem1024.ciphertext
       and type shared_secret_key = Types.Mlkem1024.shared_secret
  module Mldsa44 :
    Ml_dsa.Fips.S
      with type public_key = Types.Mldsa44.verification_key
       and type private_key = Types.Mldsa44.signing_key
       and type signature = Types.Mldsa44.signature
  module Mldsa65 :
    Ml_dsa.Fips.S
      with type public_key = Types.Mldsa65.verification_key
       and type private_key = Types.Mldsa65.signing_key
       and type signature = Types.Mldsa65.signature
  module Mldsa87 :
    Ml_dsa.Fips.S
      with type public_key = Types.Mldsa87.verification_key
       and type private_key = Types.Mldsa87.signing_key
       and type signature = Types.Mldsa87.signature
end

(** The native C interface ([api.h]): [keypair], [enc], [dec]; [keypair],
    [signature], [verify]. *)
module Native (_ : RNG) : sig
  module Mlkem512 :
    Ml_kem.Native.S
      with type public_key = Types.Mlkem512.public_key
       and type secret_key = Types.Mlkem512.secret_key
       and type ciphertext = Types.Mlkem512.ciphertext
       and type shared_secret = Types.Mlkem512.shared_secret
  module Mlkem768 :
    Ml_kem.Native.S
      with type public_key = Types.Mlkem768.public_key
       and type secret_key = Types.Mlkem768.secret_key
       and type ciphertext = Types.Mlkem768.ciphertext
       and type shared_secret = Types.Mlkem768.shared_secret
  module Mlkem1024 :
    Ml_kem.Native.S
      with type public_key = Types.Mlkem1024.public_key
       and type secret_key = Types.Mlkem1024.secret_key
       and type ciphertext = Types.Mlkem1024.ciphertext
       and type shared_secret = Types.Mlkem1024.shared_secret
  module Mldsa44 :
    Ml_dsa.Native.S
      with type public_key = Types.Mldsa44.verification_key
       and type secret_key = Types.Mldsa44.signing_key
       and type signature = Types.Mldsa44.signature
  module Mldsa65 :
    Ml_dsa.Native.S
      with type public_key = Types.Mldsa65.verification_key
       and type secret_key = Types.Mldsa65.signing_key
       and type signature = Types.Mldsa65.signature
  module Mldsa87 :
    Ml_dsa.Native.S
      with type public_key = Types.Mldsa87.verification_key
       and type secret_key = Types.Mldsa87.signing_key
       and type signature = Types.Mldsa87.signature
end

(**/**)

(* The deterministic entry points, for libjade.for_testing, which
   re-exports them; not for applications. *)
module For_testing : sig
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
