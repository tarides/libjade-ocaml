(* The FIPS view: FIPS 203 and FIPS 204's names for the data, their
   algorithm names for the operations, and the inputs and outputs of their
   algorithms, in their order. Types only; the native view (native.ml) has the
   same skeleton under api.h's names, so that

     diff fips.ml native.ml

   shows what the two standards name and order differently. Libjade.Fips.Make
   gives a module of type S, and Libjade_for_testing.Fips one of type
   DETERMINISTIC. *)

(** {1 ML-KEM} *)

type mlkem_keypair = { encapsulation_key : string; decapsulation_key : string }
(** The result of {!MLKEM_DETERMINISTIC.keygen_internal}. *)

type mlkem_encapsulation = { shared_secret_key : string; ciphertext : string }
(** The result of {!MLKEM_DETERMINISTIC.encaps_internal}. *)

(** One ML-KEM parameter set. *)
module type MLKEM = sig
  val backend : string
  (** [backend] names the implementation, for instance
      ["libjade mlkem768 amd64 avx2 sct"]. *)

  val available : unit -> bool
  (** [available ()] is [true] when this implementation can run on this
      machine. When it is [false], every function that runs its code
      raises [Invalid_argument]; the length checks still answer. *)

  (** The error type of ML-KEM ({!Ml_kem.error}), shared by both views. *)
  type error = Ml_kem.error =
    | Invalid_length of { what : string; expected : int; actual : int }
    | Invalid_encoding of string
    | Rbg_failure

  val pp_error : Format.formatter -> error -> unit
  (** [pp_error] formats an error for humans. *)

  type encapsulation_key
  (** An encapsulation key: made by {!keygen}, taken from a decapsulation key,
      or read and checked by {!encapsulation_key_of_octets}. *)

  type decapsulation_key
  (** A decapsulation key, made by {!keygen} or from its seed. Secret. *)

  type ciphertext
  (** A ciphertext of the right length. *)

  type shared_secret_key
  (** A shared secret key, K. Secret. *)

  val seed_size : int
  (** The size of the seed [d || z] of a decapsulation key: 64 bytes. *)

  val encapsulation_key_size : int
  (** 800, 1184 or 1568 bytes for ML-KEM-512, -768 or -1024. *)

  val decapsulation_key_size : int
  (** 1632, 2400 or 3168 bytes for ML-KEM-512, -768 or -1024. *)

  val ciphertext_size : int
  (** 768, 1088 or 1568 bytes for ML-KEM-512, -768 or -1024. *)

  val shared_secret_key_size : int
  (** 32 bytes. *)

  val keygen :
    unit -> (encapsulation_key * decapsulation_key, error) result
  (** [keygen ()] is ML-KEM.KeyGen (FIPS 203, Algorithm 19): [(ek, dk)],
      with [d || z] drawn from the view's random bit generator, or
      [Error Rbg_failure] (FIPS 203's ⊥) if it fails. *)

  val encaps :
    encapsulation_key -> (shared_secret_key * ciphertext, error) result
  (** [encaps ek] is ML-KEM.Encaps (Algorithm 20): [(K, c)], with m drawn
      from the view's random bit generator, or [Error Rbg_failure] if it
      fails. *)

  val decaps : decapsulation_key -> ciphertext -> shared_secret_key
  (** [decaps dk c] is ML-KEM.Decaps (Algorithm 21); a ciphertext not made
      for [dk] gets the implicit-rejection key. *)

  val encapsulation_key_of_octets :
    string -> (encapsulation_key, error) result
  (** The length check and the modulus check of FIPS 203, Section 7.2. *)

  val encapsulation_key_to_octets : encapsulation_key -> string
  (** The encoding of the encapsulation key, {!encapsulation_key_size}
      bytes. *)

  val encapsulation_key_of_decapsulation_key :
    decapsulation_key -> encapsulation_key
  (** The encapsulation key that goes with a decapsulation key. *)

  val decapsulation_key_of_seed : string -> (decapsulation_key, error) result
  (** [decapsulation_key_of_seed s] is the key that ML-KEM.KeyGen_internal
      derives from the 64-byte [s = d || z]. *)

  val decapsulation_key_to_seed : decapsulation_key -> string
  (** Secret key material. *)

  val decapsulation_key_to_octets : decapsulation_key -> string
  (** The decapsulation key of FIPS 203 ([dk], Algorithm 16). Secret key
      material. *)

  val ciphertext_of_octets : string -> (ciphertext, error) result
  (** Checks the length only: {!decaps} gives a ciphertext of the right length
      that was not made for its key the implicit-rejection key. *)

  val ciphertext_to_octets : ciphertext -> string
  (** The encoding of the ciphertext, {!ciphertext_size} bytes. *)

  val shared_secret_key_to_octets : shared_secret_key -> string
  (** Secret key material. *)
end

(** The internal algorithms of one parameter set, on encodings: for
    known-answer tests, not for protocols. *)
module type MLKEM_DETERMINISTIC = sig
  type keypair = mlkem_keypair = {
    encapsulation_key : string;
    decapsulation_key : string;
  }
  (** The result of {!keygen_internal}. *)

  type encapsulation = mlkem_encapsulation = {
    shared_secret_key : string;
    ciphertext : string;
  }
  (** The result of {!encaps_internal}. *)

  val encapsulation_key_size : int
  (** 800, 1184 or 1568 bytes. *)

  val decapsulation_key_size : int
  (** 1632, 2400 or 3168 bytes. *)

  val ciphertext_size : int
  (** 768, 1088 or 1568 bytes. *)

  val keygen_internal : d:string -> z:string -> (keypair, Ml_kem.error) result
  (** ML-KEM.KeyGen_internal(d, z) (FIPS 203, Algorithm 16). *)

  val encaps_internal :
    encapsulation_key:string -> m:string -> (encapsulation, Ml_kem.error) result
  (** ML-KEM.Encaps_internal(ek, m) (Algorithm 17), after the length and
      modulus checks of [ek]. *)

  val decaps_internal :
    decapsulation_key:string ->
    ciphertext:string ->
    (string, Ml_kem.error) result
  (** ML-KEM.Decaps_internal(dk, c) (Algorithm 18), after the length checks
      and the hash check of [dk] (Section 7.3). *)

  val check_encapsulation_key : string -> bool
  (** The checks of FIPS 203, Section 7.2. *)

  val check_decapsulation_key : string -> bool
  (** The checks of FIPS 203, Section 7.3. *)
end

(** {1 ML-DSA} *)

type mldsa_keypair = { public_key : string; private_key : string }
(** The result of {!MLDSA_DETERMINISTIC.keygen_internal}. *)

(** One ML-DSA parameter set. *)
module type MLDSA = sig
  val backend : string
  (** [backend] names the implementation, for instance
      ["libjade mldsa65 amd64 avx2 sct"]. *)

  val available : unit -> bool
  (** [available ()] is [true] when this implementation can run on this
      machine. When it is [false], every function that runs its code
      raises [Invalid_argument]; the length checks still answer. *)

  (** The error type of ML-DSA ({!Ml_dsa.error}), shared by both views. *)
  type error = Ml_dsa.error =
    | Invalid_length of { what : string; expected : int; actual : int }
    | Invalid_encoding of string
    | Context_too_long of int
    | Signing_failed
    | Rbg_failure

  val pp_error : Format.formatter -> error -> unit
  (** [pp_error] formats an error for humans. *)

  type public_key
  (** A public key: made by {!keygen}, taken from a private key, or read by
      {!public_key_of_octets}. *)

  type private_key
  (** A private key, made by {!keygen} or from its seed. Secret. *)

  type signature
  (** A signature of the right length. *)

  val seed_size : int
  (** The size of the seed xi of key generation: 32 bytes. *)

  val public_key_size : int
  (** 1312, 1952 or 2592 bytes for ML-DSA-44, -65 or -87. *)

  val private_key_size : int
  (** 2560, 4032 or 4896 bytes for ML-DSA-44, -65 or -87. *)

  val signature_size : int
  (** 2420, 3309 or 4627 bytes for ML-DSA-44, -65 or -87. *)

  val keygen : unit -> (public_key * private_key, error) result
  (** [keygen ()] is ML-DSA.KeyGen (FIPS 204, Algorithm 1): [(pk, sk)], with
      xi drawn from the view's random bit generator, or [Error Rbg_failure]
      (FIPS 204's ⊥) if it fails. *)

  val sign :
    ?context:string ->
    private_key ->
    message:string ->
    (signature, error) result
  (** [sign ?context sk ~message] is ML-DSA.Sign(sk, M, ctx) (Algorithm 2),
      hedged, with rnd drawn from the view's random bit generator. As in
      Algorithm 2, the context is checked first: more than 255 bytes give
      [Error (Context_too_long n)] without drawing; then a failure of the
      generator gives [Error Rbg_failure]. The context defaults to [""]. *)

  val sign_deterministic :
    ?context:string ->
    private_key ->
    message:string ->
    (signature, error) result
  (** The deterministic variant of ML-DSA.Sign (rnd is 32 zero bytes),
      which FIPS 204 (Section 3.4) advises against where side-channel or
      fault attacks are a concern. *)

  val verify :
    ?context:string -> public_key -> message:string -> signature -> bool
  (** [verify ?context pk ~message sigma] is ML-DSA.Verify(pk, M, sigma,
      ctx) (Algorithm 3). *)

  val private_key_of_seed : string -> (private_key, error) result
  (** [private_key_of_seed xi] is the key that ML-DSA.KeyGen_internal
      derives from the 32-byte [xi]. *)

  val private_key_to_seed : private_key -> string
  (** Secret key material. *)

  val private_key_to_octets : private_key -> string
  (** skEncode (FIPS 204, Algorithm 24). Secret key material. *)

  val public_key_of_private_key : private_key -> public_key
  (** The public key that goes with a private key. *)

  val public_key_of_octets : string -> (public_key, error) result
  (** Checks the length: every string of that length encodes a public key. *)

  val public_key_to_octets : public_key -> string
  (** The encoding of the public key, {!public_key_size} bytes. *)

  val signature_of_octets : string -> (signature, error) result
  (** Checks the length only: {!verify} rejects a malformed hint. *)

  val signature_to_octets : signature -> string
  (** The encoding of the signature, {!signature_size} bytes. *)
end

(** The internal and deterministic entry points of one parameter set, on
    encodings: for known-answer tests, not for protocols. *)
module type MLDSA_DETERMINISTIC = sig
  type keypair = mldsa_keypair = {
    public_key : string;
    private_key : string;
  }
  (** The result of {!keygen_internal}. *)

  val public_key_size : int
  (** 1312, 1952 or 2592 bytes. *)

  val private_key_size : int
  (** 2560, 4032 or 4896 bytes. *)

  val signature_size : int
  (** 2420, 3309 or 4627 bytes. *)

  val keygen_internal : xi:string -> (keypair, Ml_dsa.error) result
  (** ML-DSA.KeyGen_internal(xi) (FIPS 204, Algorithm 6). *)

  val sign :
    private_key:string ->
    message:string ->
    context:string ->
    rnd:string ->
    (string, Ml_dsa.error) result
  (** ML-DSA.Sign(sk, M, ctx) (Algorithm 2) with the 32 bytes [rnd] as its
      rnd, after the length checks and a check that the coefficients of s1
      and s2 lie in \[-eta, eta\], which libjade requires. *)

  val verify :
    public_key:string ->
    message:string ->
    signature:string ->
    context:string ->
    bool
  (** ML-DSA.Verify(pk, M, sigma, ctx) (Algorithm 3); inputs of the wrong
      length, and a context longer than 255 bytes, give [false]. *)
end

(** {1 The six parameter sets} *)

(** What [Make] gives: the six parameter sets, under FIPS 203 and FIPS 204's
    names. *)
module type S = sig
  module Mlkem512 : MLKEM
  (** ML-KEM-512 (FIPS 203, security category 1). *)

  module Mlkem768 : MLKEM
  (** ML-KEM-768 (FIPS 203, security category 3). *)

  module Mlkem1024 : MLKEM
  (** ML-KEM-1024 (FIPS 203, security category 5). *)

  module Mldsa44 : MLDSA
  (** ML-DSA-44 (FIPS 204, security category 2). *)

  module Mldsa65 : MLDSA
  (** ML-DSA-65 (FIPS 204, security category 3). *)

  module Mldsa87 : MLDSA
  (** ML-DSA-87 (FIPS 204, security category 5). *)
end

(** The deterministic entry points of the six parameter sets, on encodings,
    for known-answer tests only: what [libjade.for_testing] gives. *)
module type DETERMINISTIC = sig
  module Mlkem512 : MLKEM_DETERMINISTIC
  (** ML-KEM-512 (FIPS 203, security category 1). *)

  module Mlkem768 : MLKEM_DETERMINISTIC
  (** ML-KEM-768 (FIPS 203, security category 3). *)

  module Mlkem1024 : MLKEM_DETERMINISTIC
  (** ML-KEM-1024 (FIPS 203, security category 5). *)

  module Mldsa44 : MLDSA_DETERMINISTIC
  (** ML-DSA-44 (FIPS 204, security category 2). *)

  module Mldsa65 : MLDSA_DETERMINISTIC
  (** ML-DSA-65 (FIPS 204, security category 3). *)

  module Mldsa87 : MLDSA_DETERMINISTIC
  (** ML-DSA-87 (FIPS 204, security category 5). *)
end
