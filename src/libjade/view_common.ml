(* What the two views' adapters (Fips_view, Native_view) share: the random
   generator they are applied to, drawing from it, relabelling the core's
   error messages, and the signatures of the cores (Kem, Dsa) they adapt.

   The randomized operations of the main views draw from the RNG they are
   applied to, as FIPS 203 and FIPS 204 have the module generate its
   randomness and as api.h's functions call randombytes: a failure, or bytes
   of the wrong length, is Rng_failure, FIPS's ⊥. The core reports errors
   under libjade's names (public key, secret key, coins; verification key,
   signing key, randomness); each view relabels them into its own. *)

module type RNG = sig
  val generate : int -> string option
end

(* n bytes from R, or None. *)
let draw (module R : RNG) n =
  match R.generate n with
  | Some s when String.length s = n -> Some s
  | _ -> None

(* The view's name for the thing the core named [what]. *)
let relabel names what = Option.value ~default:what (List.assoc_opt what names)

let relabel_kem names = function
  | Ml_kem.Invalid_length r ->
      Ml_kem.Invalid_length { r with what = relabel names r.what }
  | Ml_kem.Invalid_encoding what -> Ml_kem.Invalid_encoding (relabel names what)
  | e -> e

let relabel_dsa names = function
  | Ml_dsa.Invalid_length r ->
      Ml_dsa.Invalid_length { r with what = relabel names r.what }
  | Ml_dsa.Invalid_encoding what -> Ml_dsa.Invalid_encoding (relabel names what)
  | e -> e

(* What the views need from Kem.Make. *)
module type KEM = sig
  val backend : string
  val available : unit -> bool
  val public_key_size : int
  val secret_key_size : int
  val ciphertext_size : int
  val shared_secret_size : int
  val keypair_coin_size : int
  val enc_coin_size : int

  module Encoded : sig
    val keypair_derand : coins:string -> (string * string, Ml_kem.error) result

    val enc_derand :
      public_key:string ->
      coins:string ->
      (string * string, Ml_kem.error) result

    val dec :
      ciphertext:string -> secret_key:string -> (string, Ml_kem.error) result

    val check_pk : string -> bool
    val check_sk : string -> bool
  end

  type public_key
  type secret_key
  type ciphertext
  type shared_secret

  val keypair_derand :
    coins:string -> (public_key * secret_key, Ml_kem.error) result

  val enc_derand :
    public_key ->
    coins:string ->
    (ciphertext * shared_secret, Ml_kem.error) result

  val dec : ciphertext -> secret_key -> shared_secret
  val public_key_of_octets : string -> (public_key, Ml_kem.error) result
  val public_key_to_octets : public_key -> string
  val public_key_of_secret_key : secret_key -> public_key
  val secret_key_of_coins : string -> (secret_key, Ml_kem.error) result
  val secret_key_to_coins : secret_key -> string
  val secret_key_to_octets : secret_key -> string
  val ciphertext_of_octets : string -> (ciphertext, Ml_kem.error) result
  val ciphertext_to_octets : ciphertext -> string
  val shared_secret_to_octets : shared_secret -> string
end

(* Coins drawn from R, then [f] on them. *)
let with_coins (module R : RNG) n f =
  match draw (module R) n with
  | None -> Error Ml_kem.Rng_failure
  | Some coins -> f coins

(* What the views need from Dsa.Make. *)
module type DSA = sig
  val backend : string
  val available : unit -> bool
  val verification_key_size : int
  val signing_key_size : int
  val signature_size : int
  val randomness_size : int

  module Encoded : sig
    val keygen : randomness:string -> (string * string, Ml_dsa.error) result

    val sign :
      signing_key:string ->
      context:string ->
      message:string ->
      randomness:string ->
      (string, Ml_dsa.error) result

    val verify :
      verification_key:string ->
      context:string ->
      message:string ->
      signature:string ->
      bool
  end

  type verification_key
  type signing_key
  type signature

  val keygen :
    randomness:string -> (verification_key * signing_key, Ml_dsa.error) result

  val sign :
    signing_key ->
    context:string ->
    message:string ->
    randomness:string ->
    (signature, Ml_dsa.error) result

  val verify :
    verification_key -> context:string -> message:string -> signature -> bool

  val signing_key_of_seed : string -> (signing_key, Ml_dsa.error) result
  val signing_key_to_seed : signing_key -> string
  val signing_key_to_octets : signing_key -> string
  val verification_key_of_signing_key : signing_key -> verification_key

  val verification_key_of_octets :
    string -> (verification_key, Ml_dsa.error) result

  val verification_key_to_octets : verification_key -> string
  val signature_of_octets : string -> (signature, Ml_dsa.error) result
  val signature_to_octets : signature -> string
end

let zeros = String.make Raw_dsa.randomness_size '\000'

(* As FIPS 204's Algorithm 2: the context first, then rnd. *)
let sign_drawing (module R : RNG) sign ~context =
  match Raw_dsa.check_context context with
  | Error _ as e -> e
  | Ok () -> (
      match draw (module R) Raw_dsa.randomness_size with
      | None -> Error Ml_dsa.Rng_failure
      | Some randomness -> sign ~randomness)
