(** ML-DSA (FIPS 204): the interface of the parameter-set modules.

    {!S} follows the parameter-set modules of the opam package [mldsa]
    ([Mldsa.Mldsa65] and its siblings), with the names and the output order
    of FIPS 204 and the differences that libjade's entry points impose:
    - the keys are a [private_key] and a [public_key], the names of FIPS 204,
      where [mldsa] has [signing_key] and [verification_key]; every function
      is renamed accordingly ([private_key_of_seed] for
      [signing_key_of_seed], [public_key_of_private_key] for
      [verification_key_of_signing_key], and so on);
    - {!S.generate} returns [(pk, sk)] like ML-DSA.KeyGen, where [mldsa]
      returns the private key first;
    - a private key enters only through {!S.generate} or its 32-byte seed
      (FIPS 204, Section 3.6.3, allows storing only the seed): there is no
      [private_key_of_octets], because libjade cannot derive the public key of
      an expanded private key, nor check one. {!S.private_key_to_seed}
      therefore returns a [string], not a [string option];
    - {!S.signature_of_octets} checks the length only: a signature with a
      malformed hint is rejected by {!S.verify}, as FIPS 204 requires;
    - {!S.backend} and {!S.available}, as for ML-KEM;
    - {!error} has the constructors of [mldsa]'s error type but is a distinct
      type.

    Signing is ML-DSA.Sign of FIPS 204 (pure ML-DSA, with a context string),
    hedged by default. HashML-DSA and external mu are not provided: libjade
    has no entry point for them.

    libjade keeps only the private key and rnd secret: it treats the message,
    the context, the public key and the signature as public. These modules do
    not protect a confidential message or a signature used as a bearer token
    (FIPS 204, Section 3.6.3). Signing and verification hash the whole message
    in one call that holds the OCaml runtime (see {!Pqc_libjade}).

    {!DERAND} holds the deterministic, expanded-key entry points. It is for
    known-answer tests and for stating proofs, not for protocols: only the
    [pqc-libjade.for_testing] library documents modules of this type. *)

type error =
  | Invalid_length of { what : string; expected : int; actual : int }
      (** An input of the wrong length: [what] names it. *)
  | Invalid_encoding of string
      (** An input of the right length that cannot be used: the string names
          it.
          Only {!DERAND.sign} returns it, for an expanded private key whose s1
          or s2 has a coefficient outside \[-eta, eta\]. *)
  | Context_too_long of int
      (** A context string longer than the 255 bytes FIPS 204 allows; the
          argument is its length. *)
  | Signing_failed
      (** The signing loop reached libjade's iteration bound (9361 iterations
          for ML-DSA-87, more for the others; FIPS 204 requires at least 814).
          Reaching it is negligibly unlikely. *)

let pp_error ppf = function
  | Invalid_length { what; expected; actual } ->
      Format.fprintf ppf "invalid %s length: expected %d bytes, got %d" what
        expected actual
  | Invalid_encoding what -> Format.fprintf ppf "invalid %s encoding" what
  | Context_too_long n ->
      Format.fprintf ppf "context of %d bytes, longer than 255" n
  | Signing_failed ->
      Format.pp_print_string ppf "signing reached its iteration bound"

type keypair = { public_key : string; expanded_private_key : string }
(** The result of {!DERAND.keygen}. *)

(** One ML-DSA parameter set. *)
module type S = sig
  val backend : string
  (** [backend] names the implementation, for instance
      ["libjade mldsa65 amd64 avx2 sct"]. *)

  val available : unit -> bool
  (** [available ()] is [true] when this implementation can run on this
      machine. When it is [false], every function that runs its code raises
      [Invalid_argument]; the length checks still answer. *)

  type nonrec error = error =
    | Invalid_length of { what : string; expected : int; actual : int }
    | Invalid_encoding of string
    | Context_too_long of int
    | Signing_failed

  val pp_error : Format.formatter -> error -> unit
  (** [pp_error] formats an error for humans. *)

  type private_key
  type public_key
  type signature

  val seed_size : int
  (** The size of a key-generation seed (xi in FIPS 204): 32 bytes. *)

  val private_key_size : int
  (** The size of the expanded private key of FIPS 204 (skEncode): 2560,
      4032 or 4896 bytes for ML-DSA-44, -65 or -87. *)

  val public_key_size : int
  (** 1312, 1952 or 2592 bytes for ML-DSA-44, -65 or -87. *)

  val signature_size : int
  (** 2420, 3309 or 4627 bytes for ML-DSA-44, -65 or -87. *)

  val generate : random:(int -> string) -> unit -> public_key * private_key
  (** [generate ~random ()] is [(pk, sk)], a key pair made from the 32 bytes
      [random 32] (ML-DSA.KeyGen, FIPS 204, Algorithm 1).
      [random n] must return [n] cryptographically secure random bytes; a
      result of another length raises [Invalid_argument]. *)

  val private_key_of_seed : string -> (private_key, error) result
  (** [private_key_of_seed seed] expands the 32-byte seed
      (ML-DSA.KeyGen_internal, FIPS 204, Algorithm 6). *)

  val private_key_to_seed : private_key -> string
  (** [private_key_to_seed key] is the 32-byte seed of [key]. The result is
      secret key material. *)

  val private_key_to_octets : private_key -> string
  (** [private_key_to_octets key] is the expanded encoding of [key]. The
      result is secret key material. *)

  val public_key_of_private_key : private_key -> public_key

  val public_key_of_octets : string -> (public_key, error) result
  (** [public_key_of_octets s] checks the length of [s]: every string of that
      length encodes a public key. *)

  val public_key_to_octets : public_key -> string

  val signature_of_octets : string -> (signature, error) result
  (** [signature_of_octets s] checks the length of [s]. *)

  val signature_to_octets : signature -> string

  val sign :
    ?context:string ->
    random:(int -> string) ->
    private_key ->
    message:string ->
    (signature, error) result
  (** [sign ?context ~random key ~message] is a hedged signature of [message]
      (ML-DSA.Sign, FIPS 204, Algorithm 2), with the 32 bytes [random 32] as
      rnd; a result of another length raises [Invalid_argument]. Prefer it to
      {!sign_deterministic}. rnd is a defence against side-channel and fault
      attacks: even a weak [random] is preferable to deterministic signing
      (FIPS 204, Section 3.6.1).

      [context] defaults to [""]. It may hold up to 255 bytes, and
      verification must use the same one; a longer one gives
      [Error (Context_too_long n)]. *)

  val sign_deterministic :
    ?context:string ->
    private_key ->
    message:string ->
    (signature, error) result
  (** [sign_deterministic ?context key ~message] is the deterministic variant
      of FIPS 204: rnd is 32 zero bytes, so the same key, message and context
      always give the same signature. FIPS 204 (Section 3.4) says it should
      not be used where side-channel attacks, fault attacks in particular,
      are a concern and cannot otherwise be mitigated; its timing also leaks
      information about the message (Section 3.6.1). *)

  val verify :
    ?context:string -> public_key -> message:string -> signature -> bool
  (** [verify ?context key ~message signature] is [true] only when
      [signature] is a valid signature of [message] under [key] with this
      [context] (ML-DSA.Verify, FIPS 204, Algorithm 3). A context longer than
      255 bytes gives [false]. *)
end

(** The deterministic entry points of one parameter set, on encodings. *)
module type DERAND = sig
  type nonrec keypair = keypair = {
    public_key : string;
    expanded_private_key : string;
  }

  val private_key_size : int
  val public_key_size : int
  val signature_size : int

  val keygen : xi:string -> (keypair, error) result
  (** [keygen ~xi] is ML-DSA.KeyGen_internal(xi) (FIPS 204, Algorithm 6). *)

  val sign :
    expanded_private_key:string ->
    context:string ->
    message:string ->
    randomness:string ->
    (string, error) result
  (** [sign ~expanded_private_key ~context ~message ~randomness] is
      ML-DSA.Sign (FIPS 204, Algorithm 2) with [randomness] as rnd, after the
      length checks and a check that the coefficients of s1 and s2 lie in
      \[-eta, eta\], which libjade requires. *)

  val verify :
    public_key:string ->
    context:string ->
    message:string ->
    signature:string ->
    bool
  (** [verify ~public_key ~context ~message ~signature] is ML-DSA.Verify
      (FIPS 204, Algorithm 3); inputs of the wrong length, and a context
      longer than 255 bytes, give [false]. *)
end
