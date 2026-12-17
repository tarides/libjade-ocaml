(** ML-KEM (FIPS 203): the interface every pqc backend implements.

    {!S} is, member for member, the interface of the parameter-set modules of
    the opam package [mlkem] ([Mlkem.Mlkem768] and its siblings), plus
    {!S.backend} and {!S.available}. A module of type {!S} can therefore be
    used wherever that interface is expected, for instance by the functor of
    [hpke] over ML-KEM.

    {!DERAND} holds the deterministic, expanded-key entry points of FIPS 203.
    It is for known-answer tests and for stating proofs, not for protocols:
    backends export it only from their [for_testing] library. *)

type error =
  | Invalid_length of { what : string; expected : int; actual : int }
      (** An input of the wrong length: [what] names it. *)
  | Invalid_encoding of string
      (** An input of the right length that fails a FIPS 203 input check. *)

let pp_error ppf = function
  | Invalid_length { what; expected; actual } ->
      Format.fprintf ppf "invalid %s length: expected %d bytes, got %d" what
        expected actual
  | Invalid_encoding what -> Format.fprintf ppf "invalid %s encoding" what

(** One ML-KEM parameter set, as one backend implements it. *)
module type S = sig
  val backend : string
  (** [backend] names the implementation, for instance
      ["libjade mlkem768 amd64 avx2 sct"]. *)

  val available : unit -> bool
  (** [available ()] is [true] when this backend can run on this machine.
      When it is [false], every function that runs the backend's code raises
      [Invalid_argument]; the length checks still answer. *)

  type nonrec error = error =
    | Invalid_length of { what : string; expected : int; actual : int }
    | Invalid_encoding of string

  val pp_error : Format.formatter -> error -> unit
  (** [pp_error] formats an error for humans. *)

  type encapsulation_key
  type decapsulation_key
  type ciphertext
  type shared_secret

  val seed_size : int
  (** The size of a seed-encoded decapsulation key: 64 bytes ([d || z]). *)

  val encapsulation_key_size : int
  val ciphertext_size : int

  val shared_secret_size : int
  (** 32 bytes. *)

  val generate :
    random:(int -> string) -> unit -> decapsulation_key * encapsulation_key
  (** [generate ~random ()] creates a key pair from the 64 bytes [random 64].
      [random n] must return [n] cryptographically secure random bytes; a
      result of another length raises [Invalid_argument]. *)

  val decapsulation_key_of_seed : string -> (decapsulation_key, error) result
  (** [decapsulation_key_of_seed seed] expands the 64-byte [d || z] seed. *)

  val decapsulation_key_to_seed : decapsulation_key -> string
  (** [decapsulation_key_to_seed key] is the 64-byte seed of [key]. The result
      is secret key material. *)

  val encapsulation_key_of_decapsulation_key :
    decapsulation_key -> encapsulation_key

  val encapsulation_key_of_octets : string -> (encapsulation_key, error) result
  (** [encapsulation_key_of_octets s] checks the length of [s] and the modulus
      check of FIPS 203, Section 7.2. *)

  val encapsulation_key_to_octets : encapsulation_key -> string
  val ciphertext_of_octets : string -> (ciphertext, error) result
  val ciphertext_to_octets : ciphertext -> string
  val shared_secret_to_octets : shared_secret -> string

  val encapsulate :
    random:(int -> string) -> encapsulation_key -> ciphertext * shared_secret
  (** [encapsulate ~random key] encapsulates with the 32 bytes [random 32]; a
      result of another length raises [Invalid_argument]. *)

  val decapsulate : decapsulation_key -> ciphertext -> shared_secret
  (** [decapsulate key c] always returns a shared secret: a ciphertext of the
      right length that was not made for [key] gets the implicit-rejection
      secret of FIPS 203. *)
end

(** The deterministic entry points of one parameter set, on encodings. *)
module type DERAND = sig
  val encapsulation_key_size : int

  val expanded_decapsulation_key_size : int
  (** The size of the decapsulation key of FIPS 203, Algorithm 16. *)

  val ciphertext_size : int

  val keygen : d:string -> z:string -> (string * string, error) result
  (** [keygen ~d ~z] is [(expanded_decapsulation_key, encapsulation_key)],
      ML-KEM.KeyGen_internal(d, z) (FIPS 203, Algorithm 16). *)

  val encapsulate :
    encapsulation_key:string -> randomness:string -> (string * string, error) result
  (** [encapsulate ~encapsulation_key ~randomness] is
      [(ciphertext, shared_secret)], ML-KEM.Encaps_internal (Algorithm 17),
      after the length and modulus checks of the key. *)

  val decapsulate :
    expanded_decapsulation_key:string -> ciphertext:string -> (string, error) result
  (** [decapsulate ~expanded_decapsulation_key ~ciphertext] is the shared
      secret of ML-KEM.Decaps_internal (Algorithm 18), after the length checks
      and the hash check of the key (FIPS 203, Section 7.3). *)

  val check_encapsulation_key : string -> bool
  (** The length and modulus checks of FIPS 203, Section 7.2. *)

  val check_decapsulation_key : string -> bool
  (** The length and hash checks of FIPS 203, Section 7.3. *)
end
