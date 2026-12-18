(** ML-KEM (FIPS 203): the error type and the module types of the two views.

    {!Fips} shows each parameter set under FIPS 203's names: the data names,
    the algorithm names ([keygen], [encaps], [decaps]) and the orders of its
    algorithms. {!Native} shows it under the names of the C interface that
    ML-KEM implementations share (NIST's [api.h]: [keypair], [enc], [dec]).
    Both draw their randomness from the generator they are applied to (see
    [Libjade.RNG]); their [INTERNAL] and [DERAND] counterparts take it as
    bytes, for known-answer tests: only the [libjade.for_testing] library
    has modules of those types. *)

type error =
  | Invalid_length of { what : string; expected : int; actual : int }
      (** An input of the wrong length: [what] names it. *)
  | Invalid_encoding of string
      (** An input of the right length that fails a FIPS 203 input check. *)
  | Rng_failure
      (** The random generator of a view failed, or gave bytes of the wrong
          length: FIPS 203's ⊥ for a failure of random bit generation. *)

let pp_error ppf = function
  | Invalid_length { what; expected; actual } ->
      Format.fprintf ppf "invalid %s length: expected %d bytes, got %d" what
        expected actual
  | Invalid_encoding what -> Format.fprintf ppf "invalid %s encoding" what
  | Rng_failure -> Format.pp_print_string ppf "random bit generation failed"

(** The FIPS 203 view: FIPS 203's names for the data, its algorithm names
    for the operations (ML-KEM.KeyGen, ML-KEM.Encaps, ML-KEM.Decaps), and the
    inputs and outputs of its algorithms, in their order. *)
module Fips = struct
  type keypair = { encapsulation_key : string; decapsulation_key : string }
  (** The result of {!INTERNAL.keygen_internal}. *)

  type encapsulation = { shared_secret_key : string; ciphertext : string }
  (** The result of {!INTERNAL.encaps_internal}. *)

  (** One parameter set. *)
  module type S = sig
    val backend : string
    (** [backend] names the implementation, for instance
        ["libjade mlkem768 amd64 avx2 sct"]. *)

    val available : unit -> bool
    (** [available ()] is [true] when this implementation can run on this
        machine. When it is [false], every function that runs its code
        raises [Invalid_argument]; the length checks still answer. *)

    type nonrec error = error =
      | Invalid_length of { what : string; expected : int; actual : int }
      | Invalid_encoding of string
      | Rng_failure

    val pp_error : Format.formatter -> error -> unit

    type encapsulation_key
    type decapsulation_key
    type ciphertext
    type shared_secret_key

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
        with [d || z] drawn from the view's random generator, or
        [Error Rng_failure] (FIPS 203's ⊥) if it fails. *)

    val encaps :
      encapsulation_key -> (shared_secret_key * ciphertext, error) result
    (** [encaps ek] is ML-KEM.Encaps (Algorithm 20): [(K, c)], with m drawn
        from the view's random generator, or [Error Rng_failure] if it
        fails. *)

    val decaps : decapsulation_key -> ciphertext -> shared_secret_key
    (** [decaps dk c] is ML-KEM.Decaps (Algorithm 21); a ciphertext not made
        for [dk] gets the implicit-rejection key. *)

    val encapsulation_key_of_octets :
      string -> (encapsulation_key, error) result
    (** The length check and the modulus check of FIPS 203, Section 7.2. *)

    val encapsulation_key_to_octets : encapsulation_key -> string

    val encapsulation_key_of_decapsulation_key :
      decapsulation_key -> encapsulation_key

    val decapsulation_key_of_seed : string -> (decapsulation_key, error) result
    (** [decapsulation_key_of_seed s] is the key that ML-KEM.KeyGen_internal
        derives from the 64-byte [s = d || z]. *)

    val decapsulation_key_to_seed : decapsulation_key -> string
    (** Secret key material. *)

    val decapsulation_key_to_octets : decapsulation_key -> string
    (** The decapsulation key of FIPS 203 ([dk], Algorithm 16). Secret key
        material. *)

    val ciphertext_of_octets : string -> (ciphertext, error) result
    val ciphertext_to_octets : ciphertext -> string

    val shared_secret_key_to_octets : shared_secret_key -> string
    (** Secret key material. *)
  end

  (** The internal algorithms of one parameter set, on encodings: for
      known-answer tests, not for protocols. *)
  module type INTERNAL = sig
    type nonrec keypair = keypair = {
      encapsulation_key : string;
      decapsulation_key : string;
    }

    type nonrec encapsulation = encapsulation = {
      shared_secret_key : string;
      ciphertext : string;
    }

    val encapsulation_key_size : int
    val decapsulation_key_size : int
    val ciphertext_size : int

    val keygen_internal : d:string -> z:string -> (keypair, error) result
    (** ML-KEM.KeyGen_internal(d, z) (FIPS 203, Algorithm 16). *)

    val encaps_internal :
      encapsulation_key:string -> m:string -> (encapsulation, error) result
    (** ML-KEM.Encaps_internal(ek, m) (Algorithm 17), after the length and
        modulus checks of [ek]. *)

    val decaps_internal :
      decapsulation_key:string -> ciphertext:string -> (string, error) result
    (** ML-KEM.Decaps_internal(dk, c) (Algorithm 18), after the length checks
        and the hash check of [dk] (Section 7.3). *)

    val check_encapsulation_key : string -> bool
    (** The checks of FIPS 203, Section 7.2. *)

    val check_decapsulation_key : string -> bool
    (** The checks of FIPS 203, Section 7.3. *)
  end
end

(** The native view: the names of the C interface that ML-KEM
    implementations share (NIST's [api.h], and libjade, pq-crystals,
    PQClean, mlkem-native, liboqs): a public key and a secret key, a
    ciphertext and a shared secret; [keypair], [enc] and [dec], with their
    inputs and outputs in the order of that interface. *)
module Native = struct
  type keypair = { public_key : string; secret_key : string }
  (** The result of {!DERAND.keypair_derand}. *)

  type encapsulation = { ciphertext : string; shared_secret : string }
  (** The result of {!DERAND.enc_derand}. *)

  (** One parameter set. *)
  module type S = sig
    val backend : string
    (** [backend] names the implementation, for instance
        ["libjade mlkem768 amd64 avx2 sct"]. *)

    val available : unit -> bool
    (** [available ()] is [true] when this implementation can run on this
        machine. When it is [false], every function that runs its code
        raises [Invalid_argument]; the length checks still answer. *)

    type nonrec error = error =
      | Invalid_length of { what : string; expected : int; actual : int }
      | Invalid_encoding of string
      | Rng_failure

    val pp_error : Format.formatter -> error -> unit

    type public_key
    type secret_key
    type ciphertext
    type shared_secret

    val seed_size : int
    (** The size of the seed of a secret key ([d || z] in FIPS 203): 64
        bytes. *)

    val public_key_size : int
    (** 800, 1184 or 1568 bytes for ML-KEM-512, -768 or -1024. *)

    val secret_key_size : int
    (** 1632, 2400 or 3168 bytes for ML-KEM-512, -768 or -1024. *)

    val ciphertext_size : int
    (** 768, 1088 or 1568 bytes for ML-KEM-512, -768 or -1024. *)

    val shared_secret_size : int
    (** 32 bytes. *)

    val keypair : unit -> (public_key * secret_key, error) result
    (** [keypair ()] is [(pk, sk)], with its coins drawn from the view's
        random generator (as [crypto_kem_keypair] draws them from
        [randombytes]), or [Error Rng_failure] if it fails. *)

    val enc : public_key -> (ciphertext * shared_secret, error) result
    (** [enc pk] is [(ct, ss)], with its coins drawn from the view's random
        generator, or [Error Rng_failure] if it fails. *)

    val dec : ciphertext -> secret_key -> shared_secret
    (** [dec ct sk] is the shared secret of [ct]; a ciphertext not made for
        [sk] gets the implicit-rejection secret of FIPS 203. *)

    val public_key_of_octets : string -> (public_key, error) result
    (** The length check and the modulus check of FIPS 203, Section 7.2. *)

    val public_key_to_octets : public_key -> string
    val public_key_of_secret_key : secret_key -> public_key

    val secret_key_of_seed : string -> (secret_key, error) result
    (** [secret_key_of_seed s] is the key derived from the 64-byte seed [s]. *)

    val secret_key_to_seed : secret_key -> string
    (** Secret key material. *)

    val secret_key_to_octets : secret_key -> string
    (** The encoding of [crypto_kem_keypair]'s secret key. Secret key
        material. *)

    val ciphertext_of_octets : string -> (ciphertext, error) result
    val ciphertext_to_octets : ciphertext -> string

    val shared_secret_to_octets : shared_secret -> string
    (** Secret key material. *)
  end

  (** The derandomized entry points of one parameter set, on encodings, as
      libjade and mlkem-native name them: for known-answer tests, not for
      protocols. *)
  module type DERAND = sig
    type nonrec keypair = keypair = { public_key : string; secret_key : string }

    type nonrec encapsulation = encapsulation = {
      ciphertext : string;
      shared_secret : string;
    }

    val public_key_size : int
    val secret_key_size : int
    val ciphertext_size : int

    val keypair_derand : coins:string -> (keypair, error) result
    (** [keypair_derand ~coins] from the 64 bytes [coins] ([d || z]). *)

    val enc_derand :
      public_key:string -> coins:string -> (encapsulation, error) result
    (** [enc_derand ~public_key ~coins] with the 32 bytes [coins] (m), after
        the length and modulus checks of [public_key]. *)

    val dec :
      ciphertext:string -> secret_key:string -> (string, error) result
    (** [dec ~ciphertext ~secret_key], after the length checks and the hash
        check of [secret_key] (FIPS 203, Section 7.3). *)

    val check_pk : string -> bool
    (** The checks of FIPS 203, Section 7.2. *)

    val check_sk : string -> bool
    (** The checks of FIPS 203, Section 7.3. *)
  end
end
