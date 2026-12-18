(** ML-DSA (FIPS 204): the error type and the module types of the two views.

    {!Fips} shows each parameter set under FIPS 204's names: the data names,
    the algorithm names ([keygen], [sign], [verify]) and the orders of its
    algorithms. {!Native} shows it under the names of the C interface that
    ML-DSA implementations share (NIST's [api.h]: [keypair], [signature],
    [verify]). Both draw their randomness from the generator they are applied
    to (see [Libjade.RNG]); their [INTERNAL] and [DERAND] counterparts take
    it as bytes, for known-answer tests: only the [libjade.for_testing]
    library has modules of those types.

    What libjade imposes on both views:
    - a private key enters only from its 32-byte seed (FIPS 204, Section
      3.6.3, allows storing only the seed): libjade cannot derive the public
      key of an expanded private key, nor check one;
    - a signature is parsed by its length only: verification rejects a
      malformed hint, as FIPS 204 requires;
    - pure ML-DSA only, with a context string: libjade has no entry point for
      HashML-DSA or external mu.

    libjade keeps only the private key and rnd secret: it treats the message,
    the context, the public key and the signature as public. These modules do
    not protect a confidential message or a signature used as a bearer token
    (FIPS 204, Section 3.6.3). Signing and verification hash the whole message
    in one call that holds the OCaml runtime (see [Libjade]). *)

type error =
  | Invalid_length of { what : string; expected : int; actual : int }
      (** An input of the wrong length: [what] names it. *)
  | Invalid_encoding of string
      (** An input of the right length that cannot be used: the string names
          it.
          Only the deterministic signing of [libjade.for_testing] returns it,
          for an expanded private key whose s1 or s2 has a coefficient outside
          \[-eta, eta\]. *)
  | Context_too_long of int
      (** A context string longer than the 255 bytes FIPS 204 allows; the
          argument is its length. *)
  | Signing_failed
      (** The signing loop reached libjade's iteration bound (9361 iterations
          for ML-DSA-87, more for the others; FIPS 204 requires at least 814).
          Reaching it is negligibly unlikely. *)
  | Rng_failure
      (** The random generator of a view failed, or gave bytes of the wrong
          length: FIPS 204's ⊥ for a failure of random bit generation. *)

let pp_error ppf = function
  | Invalid_length { what; expected; actual } ->
      Format.fprintf ppf "invalid %s length: expected %d bytes, got %d" what
        expected actual
  | Invalid_encoding what -> Format.fprintf ppf "invalid %s encoding" what
  | Context_too_long n ->
      Format.fprintf ppf "context of %d bytes, longer than 255" n
  | Signing_failed ->
      Format.pp_print_string ppf "signing reached its iteration bound"
  | Rng_failure -> Format.pp_print_string ppf "random bit generation failed"

(** The FIPS 204 view: FIPS 204's names for the data, its algorithm names for
    the operations (ML-DSA.KeyGen, ML-DSA.Sign, ML-DSA.Verify), and the inputs
    and outputs of its algorithms, in their order. *)
module Fips = struct
  type keypair = { public_key : string; private_key : string }
  (** The result of {!INTERNAL.keygen_internal}. *)

  (** One parameter set. *)
  module type S = sig
    val backend : string
    (** [backend] names the implementation, for instance
        ["libjade mldsa65 amd64 avx2 sct"]. *)

    val available : unit -> bool
    (** [available ()] is [true] when this implementation can run on this
        machine. When it is [false], every function that runs its code
        raises [Invalid_argument]; the length checks still answer. *)

    type nonrec error = error =
      | Invalid_length of { what : string; expected : int; actual : int }
      | Invalid_encoding of string
      | Context_too_long of int
      | Signing_failed
      | Rng_failure

    val pp_error : Format.formatter -> error -> unit

    type public_key
    type private_key
    type signature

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
        xi drawn from the view's random generator, or [Error Rng_failure]
        (FIPS 204's ⊥) if it fails. *)

    val sign :
      ?context:string ->
      private_key ->
      message:string ->
      (signature, error) result
    (** [sign ?context sk ~message] is ML-DSA.Sign(sk, M, ctx) (Algorithm 2),
        hedged, with rnd drawn from the view's random generator. As in
        Algorithm 2, the context is checked first: more than 255 bytes give
        [Error (Context_too_long n)] without drawing; then a failure of the
        generator gives [Error Rng_failure]. The context defaults to [""]. *)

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
    val public_key_of_octets : string -> (public_key, error) result
    val public_key_to_octets : public_key -> string

    val signature_of_octets : string -> (signature, error) result
    (** Checks the length only: {!verify} rejects a malformed hint. *)

    val signature_to_octets : signature -> string
  end

  (** The internal and deterministic entry points of one parameter set, on
      encodings: for known-answer tests, not for protocols. *)
  module type INTERNAL = sig
    type nonrec keypair = keypair = {
      public_key : string;
      private_key : string;
    }

    val public_key_size : int
    val private_key_size : int
    val signature_size : int

    val keygen_internal : xi:string -> (keypair, error) result
    (** ML-DSA.KeyGen_internal(xi) (FIPS 204, Algorithm 6). *)

    val sign :
      private_key:string ->
      message:string ->
      context:string ->
      rnd:string ->
      (string, error) result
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
end

(** The native view: the names of the C interface that ML-DSA implementations
    share (NIST's [api.h], mldsa-native, pq-crystals, PQClean): a public key
    and a secret key; [keypair], [signature] and [verify] (the detached
    signature functions of [api.h]), with their inputs and outputs in the
    order of that interface. [api.h] has no deterministic signing, so this
    view has none. *)
module Native = struct
  type keypair = { public_key : string; secret_key : string }
  (** The result of {!DERAND.keypair_internal}. *)

  (** One parameter set. *)
  module type S = sig
    val backend : string
    (** [backend] names the implementation, for instance
        ["libjade mldsa65 amd64 avx2 sct"]. *)

    val available : unit -> bool
    (** [available ()] is [true] when this implementation can run on this
        machine. When it is [false], every function that runs its code
        raises [Invalid_argument]; the length checks still answer. *)

    type nonrec error = error =
      | Invalid_length of { what : string; expected : int; actual : int }
      | Invalid_encoding of string
      | Context_too_long of int
      | Signing_failed
      | Rng_failure

    val pp_error : Format.formatter -> error -> unit

    type public_key
    type secret_key
    type signature

    val seed_size : int
    (** The size of the seed of key generation: 32 bytes. *)

    val public_key_size : int
    (** 1312, 1952 or 2592 bytes for ML-DSA-44, -65 or -87. *)

    val secret_key_size : int
    (** 2560, 4032 or 4896 bytes for ML-DSA-44, -65 or -87. *)

    val signature_size : int
    (** 2420, 3309 or 4627 bytes for ML-DSA-44, -65 or -87. *)

    val keypair : unit -> (public_key * secret_key, error) result
    (** [keypair ()] is [(pk, sk)], with its seed drawn from the view's random
        generator, or [Error Rng_failure] if it fails. *)

    val signature :
      ?context:string ->
      message:string ->
      secret_key ->
      (signature, error) result
    (** [signature ?context ~message sk] is the hedged signature of
        [message], with rnd drawn from the view's random generator. A context
        of more than 255 bytes gives [Error (Context_too_long n)] without
        drawing; a failure of the generator gives [Error Rng_failure]. The
        context defaults to [""]. *)

    val verify :
      ?context:string -> signature -> message:string -> public_key -> bool
    (** [verify ?context sig ~message pk] is [true] only when [sig] is a valid
        signature of [message] under [pk] with this context. *)

    val secret_key_of_seed : string -> (secret_key, error) result
    (** [secret_key_of_seed s] is the key derived from the 32-byte seed [s]. *)

    val secret_key_to_seed : secret_key -> string
    (** Secret key material. *)

    val secret_key_to_octets : secret_key -> string
    (** Secret key material. *)

    val public_key_of_secret_key : secret_key -> public_key
    val public_key_of_octets : string -> (public_key, error) result
    val public_key_to_octets : public_key -> string

    val signature_of_octets : string -> (signature, error) result
    (** Checks the length only: {!verify} rejects a malformed hint. *)

    val signature_to_octets : signature -> string
  end

  (** The derandomized entry points of one parameter set, on encodings, as
      mldsa-native names them: for known-answer tests, not for protocols. *)
  module type DERAND = sig
    type nonrec keypair = keypair = { public_key : string; secret_key : string }

    val public_key_size : int
    val secret_key_size : int
    val signature_size : int

    val keypair_internal : seed:string -> (keypair, error) result
    (** [keypair_internal ~seed] from the 32-byte [seed]. *)

    val signature :
      message:string ->
      context:string ->
      rnd:string ->
      secret_key:string ->
      (string, error) result
    (** The signature of [message] with the 32 bytes [rnd], after the length
        checks and a check that the coefficients of s1 and s2 lie in
        \[-eta, eta\], which libjade requires. *)

    val verify :
      signature:string ->
      message:string ->
      context:string ->
      public_key:string ->
      bool
    (** Inputs of the wrong length, and a context longer than 255 bytes, give
        [false]. *)
  end
end
