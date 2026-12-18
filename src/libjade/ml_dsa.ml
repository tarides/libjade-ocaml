(** ML-DSA (FIPS 204): the error type that both views share (see
    {!Libjade.Fips} and {!Libjade.Native}).

    What libjade imposes on both views:
    - a private key enters only from its 32-byte seed (FIPS 204, Section
      3.6.3, allows storing only the seed): libjade cannot derive the public
      key of an expanded private key, nor check one;
    - a signature is parsed by its length only: verification rejects a
      malformed hint, as FIPS 204 requires;
    - pure ML-DSA only, with a context string: libjade has no entry point for
      HashML-DSA or external mu.

    libjade keeps only the private key and rnd secret: it treats the message,
    the context, the public key and the signature as public. The views do not
    protect a confidential message or a signature used as a bearer token
    (FIPS 204, Section 3.6.3). Signing and verification hash the whole message
    in one call that holds the OCaml runtime (see [Libjade]). *)

(** What can go wrong, as a value: FIPS 204's ⊥, its input checks, and
    libjade's bound on the signing loop. *)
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
  | Rbg_failure
      (** The random bit generator of a view failed, or gave bytes of the wrong
          length: FIPS 204's ⊥ for a failure of random bit generation. *)

(** [pp_error] formats an error for humans. *)
let pp_error ppf = function
  | Invalid_length { what; expected; actual } ->
      Format.fprintf ppf "invalid %s length: expected %d bytes, got %d" what
        expected actual
  | Invalid_encoding what -> Format.fprintf ppf "invalid %s encoding" what
  | Context_too_long n ->
      Format.fprintf ppf "context of %d bytes, longer than 255" n
  | Signing_failed ->
      Format.pp_print_string ppf "signing reached its iteration bound"
  | Rbg_failure -> Format.pp_print_string ppf "random bit generation failed"
