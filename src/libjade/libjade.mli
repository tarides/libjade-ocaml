(** ML-KEM (FIPS 203) and ML-DSA (FIPS 204) on x86-64, from libjade's verified
    assembly.

    The three parameter sets of FIPS 203 and the three of FIPS 204, in two
    views of the same code: {!Fips}, under the names, algorithm names and
    orders of FIPS 203 and FIPS 204, and {!Native}, under those of the C
    interface that implementations share (NIST's [api.h]). Both are applied,
    once, to the random bit generator they draw from ({!RBG}), and share their
    types ({!Types}): a key made through one serves in the other.

    {2 What is proved}

    They run libjade's [avx2]/[sct] assembly, vendored unmodified from a
    pinned upstream commit (see
    {{:https://github.com/tarides/libjade-ocaml/blob/main/src/libjade/VENDOR.md}VENDOR.md}).
    It is compiled from Jasmin code proved in EasyCrypt to be memory safe
    and, for key generation, encapsulation and decapsulation (with their
    input checks) and ML-DSA's internal key generation, signing and
    verification, functionally correct against FIPS 203 and FIPS 204. The
    standalone key check behind {!Fips.MLKEM.encapsulation_key_of_octets} is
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
      | ML-DSA-87   |             92 |            165 |               96 |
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

[@@@warning "-unused-functor-parameter"]

module Ml_kem = Ml_kem
(** The error type of ML-KEM, shared by both views. *)

module Ml_dsa = Ml_dsa
(** The error type of ML-DSA, shared by both views. *)

(** A random bit generator: [generate n] is [Some s], [n] bytes, or [None] if it
    failed. Both views turn [None], and bytes of another length, into
    [Error Rbg_failure], FIPS's ⊥. FIPS 203 and FIPS 204 require an approved
    RBG (SP 800-90A, -90B and -90C) with a security strength of at least 128,
    192 or 256 bits for ML-KEM-512, -768 or -1024, and of at least 192 or 256
    bits for ML-DSA-65 or -87 (ML-DSA-44: 128, and 192 to keep category 2);
    choosing one is the application's responsibility.

    The package supplies no generator and checks only the length of each
    draw: it cannot tell an approved generator from a predictable one, and a
    predictable one makes keys and shared secrets predictable. Never use
    [Stdlib.Random]; a generator seeded from the clock, a process id or a
    constant; a fixed or replayed one (deterministic inputs belong in
    [Libjade_for_testing], for known-answer tests); a generator whose state
    [fork] or a virtual machine snapshot can copy, unless it detects the copy
    and reseeds; or one state shared between domains without a lock. *)
module type RBG = sig
  val generate : int -> string option
  (** [generate n] is [Some s], [n] random bytes, or [None] if generation
      failed. *)
end

(** The types of each parameter set's keys, ciphertexts, secrets and
    signatures, named as in libjade's C interface, and shared by the two
    views. *)
module Types : sig
  module Mlkem512 : sig
    type public_key
    (** The encapsulation key of FIPS 203, the public key of [api.h]. *)

    type secret_key
    (** The decapsulation key of FIPS 203, the secret key of [api.h]. *)

    type ciphertext
    (** A ciphertext. *)

    type shared_secret
    (** The shared secret key K of FIPS 203, the shared secret of [api.h]. *)
  end
  (** ML-KEM-512 (FIPS 203, security category 1). *)

  module Mlkem768 : sig
    type public_key
    (** The encapsulation key of FIPS 203, the public key of [api.h]. *)

    type secret_key
    (** The decapsulation key of FIPS 203, the secret key of [api.h]. *)

    type ciphertext
    (** A ciphertext. *)

    type shared_secret
    (** The shared secret key K of FIPS 203, the shared secret of [api.h]. *)
  end
  (** ML-KEM-768 (FIPS 203, security category 3). *)

  module Mlkem1024 : sig
    type public_key
    (** The encapsulation key of FIPS 203, the public key of [api.h]. *)

    type secret_key
    (** The decapsulation key of FIPS 203, the secret key of [api.h]. *)

    type ciphertext
    (** A ciphertext. *)

    type shared_secret
    (** The shared secret key K of FIPS 203, the shared secret of [api.h]. *)
  end
  (** ML-KEM-1024 (FIPS 203, security category 5). *)

  module Mldsa44 : sig
    type verification_key
    (** The public key of FIPS 204 and of [api.h]. *)

    type signing_key
    (** The private key of FIPS 204, the secret key of [api.h]. *)

    type signature
    (** A signature. *)
  end
  (** ML-DSA-44 (FIPS 204, security category 2). *)

  module Mldsa65 : sig
    type verification_key
    (** The public key of FIPS 204 and of [api.h]. *)

    type signing_key
    (** The private key of FIPS 204, the secret key of [api.h]. *)

    type signature
    (** A signature. *)
  end
  (** ML-DSA-65 (FIPS 204, security category 3). *)

  module Mldsa87 : sig
    type verification_key
    (** The public key of FIPS 204 and of [api.h]. *)

    type signing_key
    (** The private key of FIPS 204, the secret key of [api.h]. *)

    type signature
    (** A signature. *)
  end
  (** ML-DSA-87 (FIPS 204, security category 5). *)
end

(** {1 Views}

    Both standards keep randomness out of the caller's hands: FIPS 203 and
    FIPS 204 have the cryptographic module generate it, and [api.h]'s
    functions call a [randombytes] that the application links in once. A
    view is applied, once, to the random bit generator it draws from, and its
    key generation, encapsulation and signing take no randomness argument.
    This makes the generator part of the view, not of each call; it does not
    make it an approved RBG, which this package cannot vouch for. *)

(** FIPS 203 and FIPS 204: [keygen], [encaps], [decaps]; [keygen], [sign],
    [sign_deterministic], [verify]. Its module types follow {!Native}'s one
    for one, so the two pages can be read side by side. *)
module Fips : sig
  include module type of Fips
  (** @inline *)

  (** [Make (R)] is the six parameter sets, drawing their randomness from
      [R]. Their types are those of {!Types}, whatever [R]: a key made
      through one application of a view serves in another, and in the other
      view. *)
  module Make (R : RBG) :
    S
      with type Mlkem512.encapsulation_key = Types.Mlkem512.public_key
       and type Mlkem512.decapsulation_key = Types.Mlkem512.secret_key
       and type Mlkem512.ciphertext = Types.Mlkem512.ciphertext
       and type Mlkem512.shared_secret_key = Types.Mlkem512.shared_secret
       and type Mlkem768.encapsulation_key = Types.Mlkem768.public_key
       and type Mlkem768.decapsulation_key = Types.Mlkem768.secret_key
       and type Mlkem768.ciphertext = Types.Mlkem768.ciphertext
       and type Mlkem768.shared_secret_key = Types.Mlkem768.shared_secret
       and type Mlkem1024.encapsulation_key = Types.Mlkem1024.public_key
       and type Mlkem1024.decapsulation_key = Types.Mlkem1024.secret_key
       and type Mlkem1024.ciphertext = Types.Mlkem1024.ciphertext
       and type Mlkem1024.shared_secret_key = Types.Mlkem1024.shared_secret
       and type Mldsa44.public_key = Types.Mldsa44.verification_key
       and type Mldsa44.private_key = Types.Mldsa44.signing_key
       and type Mldsa44.signature = Types.Mldsa44.signature
       and type Mldsa65.public_key = Types.Mldsa65.verification_key
       and type Mldsa65.private_key = Types.Mldsa65.signing_key
       and type Mldsa65.signature = Types.Mldsa65.signature
       and type Mldsa87.public_key = Types.Mldsa87.verification_key
       and type Mldsa87.private_key = Types.Mldsa87.signing_key
       and type Mldsa87.signature = Types.Mldsa87.signature
end

(** The native C interface ([api.h]): [keypair], [enc], [dec]; [keypair],
    [signature], [verify]. Its module types follow {!Fips}'s one for one, so
    the two pages can be read side by side. *)
module Native : sig
  include module type of Native
  (** @inline *)

  (** [Make (R)] is the six parameter sets, drawing their randomness from
      [R]. Their types are those of {!Types}, whatever [R]: a key made
      through one application of a view serves in another, and in the other
      view. *)
  module Make (R : RBG) :
    S
      with type Mlkem512.public_key = Types.Mlkem512.public_key
       and type Mlkem512.secret_key = Types.Mlkem512.secret_key
       and type Mlkem512.ciphertext = Types.Mlkem512.ciphertext
       and type Mlkem512.shared_secret = Types.Mlkem512.shared_secret
       and type Mlkem768.public_key = Types.Mlkem768.public_key
       and type Mlkem768.secret_key = Types.Mlkem768.secret_key
       and type Mlkem768.ciphertext = Types.Mlkem768.ciphertext
       and type Mlkem768.shared_secret = Types.Mlkem768.shared_secret
       and type Mlkem1024.public_key = Types.Mlkem1024.public_key
       and type Mlkem1024.secret_key = Types.Mlkem1024.secret_key
       and type Mlkem1024.ciphertext = Types.Mlkem1024.ciphertext
       and type Mlkem1024.shared_secret = Types.Mlkem1024.shared_secret
       and type Mldsa44.public_key = Types.Mldsa44.verification_key
       and type Mldsa44.secret_key = Types.Mldsa44.signing_key
       and type Mldsa44.signature = Types.Mldsa44.signature
       and type Mldsa65.public_key = Types.Mldsa65.verification_key
       and type Mldsa65.secret_key = Types.Mldsa65.signing_key
       and type Mldsa65.signature = Types.Mldsa65.signature
       and type Mldsa87.public_key = Types.Mldsa87.verification_key
       and type Mldsa87.secret_key = Types.Mldsa87.signing_key
       and type Mldsa87.signature = Types.Mldsa87.signature
end

(**/**)

(* The deterministic entry points, for libjade.for_testing, which
   re-exports them; not for applications. *)
module For_testing : sig
  module Fips : Fips.DETERMINISTIC
  module Native : Native.DETERMINISTIC
end
