(* The native view: the names of the C interface that ML-KEM and ML-DSA
   implementations share (NIST's api.h: libjade, pq-crystals, PQClean,
   mlkem-native, mldsa-native, liboqs), and the inputs and outputs of its
   functions, in their order. Types only; the FIPS view (fips.ml) has the same
   skeleton under FIPS 203 and FIPS 204's names, so that

     diff fips.ml native.ml

   shows what the two standards name and order differently. api.h has no
   deterministic signing, so this view has none. Libjade.Native.Make gives a
   module of type S, and Libjade_for_testing.Native one of type
   DETERMINISTIC. *)

(** {1 ML-KEM} *)

type mlkem_keypair = { public_key : string; secret_key : string }
(** The result of {!MLKEM_DETERMINISTIC.keypair_derand}. *)

type mlkem_encapsulation = { ciphertext : string; shared_secret : string }
(** The result of {!MLKEM_DETERMINISTIC.enc_derand}. *)

(** One ML-KEM parameter set. *)
module type MLKEM = sig
  val backend : string
  (** [backend] names the implementation, for instance
      ["libjade mlkem768 amd64 avx2 sct"]. *)

  val available : unit -> bool
  (** [available ()] is [true] when this implementation can run on this
      machine. When it is [false], every function that runs its code
      raises [Invalid_argument]; the length checks still answer. *)

  type error = Ml_kem.error =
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
module type MLKEM_DETERMINISTIC = sig
  type keypair = mlkem_keypair = { public_key : string; secret_key : string }

  type encapsulation = mlkem_encapsulation = {
    ciphertext : string;
    shared_secret : string;
  }

  val public_key_size : int
  val secret_key_size : int
  val ciphertext_size : int

  val keypair_derand : coins:string -> (keypair, Ml_kem.error) result
  (** [keypair_derand ~coins] from the 64 bytes [coins] ([d || z]). *)

  val enc_derand :
    public_key:string -> coins:string -> (encapsulation, Ml_kem.error) result
  (** [enc_derand ~public_key ~coins] with the 32 bytes [coins] (m), after
      the length and modulus checks of [public_key]. *)

  val dec :
    ciphertext:string -> secret_key:string -> (string, Ml_kem.error) result
  (** [dec ~ciphertext ~secret_key], after the length checks and the hash
      check of [secret_key] (FIPS 203, Section 7.3). *)

  val check_pk : string -> bool
  (** The checks of FIPS 203, Section 7.2. *)

  val check_sk : string -> bool
  (** The checks of FIPS 203, Section 7.3. *)
end

(** {1 ML-DSA} *)

type mldsa_keypair = mlkem_keypair = {
  public_key : string;
  secret_key : string;
}
(** The result of {!MLDSA_DETERMINISTIC.keypair_internal}. *)

(** One ML-DSA parameter set. *)
module type MLDSA = sig
  val backend : string
  (** [backend] names the implementation, for instance
      ["libjade mldsa65 amd64 avx2 sct"]. *)

  val available : unit -> bool
  (** [available ()] is [true] when this implementation can run on this
      machine. When it is [false], every function that runs its code
      raises [Invalid_argument]; the length checks still answer. *)

  type error = Ml_dsa.error =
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
module type MLDSA_DETERMINISTIC = sig
  type keypair = mldsa_keypair = { public_key : string; secret_key : string }

  val public_key_size : int
  val secret_key_size : int
  val signature_size : int

  val keypair_internal : seed:string -> (keypair, Ml_dsa.error) result
  (** [keypair_internal ~seed] from the 32-byte [seed]. *)

  val signature :
    message:string ->
    context:string ->
    rnd:string ->
    secret_key:string ->
    (string, Ml_dsa.error) result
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

(** {1 The six parameter sets} *)

(** What [Make] gives: the six parameter sets, under the native C interface's
    names. *)
module type S = sig
  module Mlkem512 : MLKEM
  module Mlkem768 : MLKEM
  module Mlkem1024 : MLKEM
  module Mldsa44 : MLDSA
  module Mldsa65 : MLDSA
  module Mldsa87 : MLDSA
end

(** The deterministic entry points of the six parameter sets, on encodings,
    for known-answer tests only: what [libjade.for_testing] gives. *)
module type DETERMINISTIC = sig
  module Mlkem512 : MLKEM_DETERMINISTIC
  module Mlkem768 : MLKEM_DETERMINISTIC
  module Mlkem1024 : MLKEM_DETERMINISTIC
  module Mldsa44 : MLDSA_DETERMINISTIC
  module Mldsa65 : MLDSA_DETERMINISTIC
  module Mldsa87 : MLDSA_DETERMINISTIC
end
