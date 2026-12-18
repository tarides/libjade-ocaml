(** ML-KEM (FIPS 203): the interface of the parameter-set modules.

    {!S} uses the names and the output orders of FIPS 203: an encapsulation
    key, a decapsulation key, a ciphertext and a shared secret key;
    {!S.generate} returns [(ek, dk)] like ML-KEM.KeyGen and {!S.encapsulate}
    returns [(K, c)] like ML-KEM.Encaps. Otherwise it follows the
    parameter-set modules of the opam package [mlkem] ([Mlkem.Mlkem768] and
    its siblings), plus {!S.backend} and {!S.available}. [mlkem] names the
    shared secret key [shared_secret] and returns the pairs the other way
    round, and its error type has the constructors of {!error} but is a
    distinct type. Where [hpke] expects [mlkem]'s names, a three-line adapter
    renames the shared secret key and swaps the result of {!S.encapsulate},
    as the README shows.

    {!DERAND} holds the deterministic, expanded-key entry points of FIPS 203.
    It is for known-answer tests and for stating proofs, not for protocols:
    only the [pqc-libjade.for_testing] library documents modules of this
    type. *)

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

type keypair = {
  encapsulation_key : string;
  expanded_decapsulation_key : string;
}
(** The result of {!DERAND.keygen}. *)

type encapsulation = { shared_secret_key : string; ciphertext : string }
(** The result of {!DERAND.encapsulate}. *)

(** One ML-KEM parameter set. *)
module type S = sig
  val backend : string
  (** [backend] names the implementation, for instance
      ["libjade mlkem768 amd64 avx2 sct"]. *)

  val available : unit -> bool
  (** [available ()] is [true] when this implementation can run on this
      machine. When it is [false], every function that runs its code raises
      [Invalid_argument]; the length checks still answer. *)

  type nonrec error = error =
    | Invalid_length of { what : string; expected : int; actual : int }
    | Invalid_encoding of string

  val pp_error : Format.formatter -> error -> unit
  (** [pp_error] formats an error for humans. *)

  type encapsulation_key
  type decapsulation_key
  type ciphertext
  type shared_secret_key

  val seed_size : int
  (** The size of a seed-encoded decapsulation key: 64 bytes ([d || z]). *)

  val encapsulation_key_size : int
  (** 800, 1184 or 1568 bytes for ML-KEM-512, -768 or -1024. *)

  val ciphertext_size : int
  (** 768, 1088 or 1568 bytes for ML-KEM-512, -768 or -1024. *)

  val shared_secret_key_size : int
  (** 32 bytes. *)

  val generate :
    random:(int -> string) -> unit -> encapsulation_key * decapsulation_key
  (** [generate ~random ()] is [(ek, dk)], a key pair made from the 64 bytes
      [random 64] (ML-KEM.KeyGen, FIPS 203, Algorithm 19).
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
  val shared_secret_key_to_octets : shared_secret_key -> string
  (** The result is secret key material. *)

  val encapsulate :
    random:(int -> string) ->
    encapsulation_key ->
    shared_secret_key * ciphertext
  (** [encapsulate ~random ek] is [(K, c)] (ML-KEM.Encaps, FIPS 203,
      Algorithm 20), with the 32 bytes [random 32] as the randomness m; a
      result of another length raises [Invalid_argument]. [random] must be
      cryptographically secure: K depends only on [ek] and m, so whoever
      predicts m computes K. *)

  val decapsulate : decapsulation_key -> ciphertext -> shared_secret_key
  (** [decapsulate dk c] always returns a shared secret key (ML-KEM.Decaps,
      FIPS 203, Algorithm 21): a ciphertext of the right length that was not
      made for [dk] gets the implicit-rejection key of FIPS 203. *)
end

(** The deterministic entry points of one parameter set, on encodings. *)
module type DERAND = sig
  type nonrec keypair = keypair = {
    encapsulation_key : string;
    expanded_decapsulation_key : string;
  }

  type nonrec encapsulation = encapsulation = {
    shared_secret_key : string;
    ciphertext : string;
  }

  val encapsulation_key_size : int

  val expanded_decapsulation_key_size : int
  (** The size of the decapsulation key of FIPS 203, Algorithm 16. *)

  val ciphertext_size : int

  val keygen : d:string -> z:string -> (keypair, error) result
  (** [keygen ~d ~z] is ML-KEM.KeyGen_internal(d, z) (FIPS 203, Algorithm
      16). *)

  val encapsulate :
    encapsulation_key:string ->
    randomness:string ->
    (encapsulation, error) result
  (** [encapsulate ~encapsulation_key ~randomness] is ML-KEM.Encaps_internal
      (Algorithm 17), after the length and modulus checks of the key. *)

  val decapsulate :
    expanded_decapsulation_key:string ->
    ciphertext:string ->
    (string, error) result
  (** [decapsulate ~expanded_decapsulation_key ~ciphertext] is the shared
      secret key of ML-KEM.Decaps_internal (Algorithm 18), after the length
      checks and the hash check of the key (FIPS 203, Section 7.3). *)

  val check_encapsulation_key : string -> bool
  (** The length and modulus checks of FIPS 203, Section 7.2. *)

  val check_decapsulation_key : string -> bool
  (** The length and hash checks of FIPS 203, Section 7.3. *)
end
