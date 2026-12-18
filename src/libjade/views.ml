(* The FIPS and native views (Ml_kem.Fips, Ml_kem.Native, Ml_dsa.Fips,
   Ml_dsa.Native) over the cores of Kem and Dsa: the same functions under
   each standard's names, with their arguments and results in its order.
   The main views share their types with the core (Libjade's interface says
   so), so a key made through one view serves in the other.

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

module Kem_fips (R : RNG) (K : KEM) = struct
  let names =
    [
      ("public key", "encapsulation key");
      ("secret key", "decapsulation key");
      ("coins", "decapsulation key seed");
    ]

  let relabel r = Result.map_error (relabel_kem names) r
  let backend = K.backend
  let available = K.available

  type error = Ml_kem.error =
    | Invalid_length of { what : string; expected : int; actual : int }
    | Invalid_encoding of string
    | Rng_failure

  let pp_error = Ml_kem.pp_error

  type encapsulation_key = K.public_key
  type decapsulation_key = K.secret_key
  type ciphertext = K.ciphertext
  type shared_secret_key = K.shared_secret

  let seed_size = K.keypair_coin_size
  let encapsulation_key_size = K.public_key_size
  let decapsulation_key_size = K.secret_key_size
  let ciphertext_size = K.ciphertext_size
  let shared_secret_key_size = K.shared_secret_size

  let keygen () =
    with_coins (module R) K.keypair_coin_size (fun coins ->
        relabel (K.keypair_derand ~coins))

  let encaps ek =
    with_coins (module R) K.enc_coin_size (fun coins ->
        Result.map (fun (c, k) -> (k, c)) (relabel (K.enc_derand ek ~coins)))

  let decaps dk c = K.dec c dk
  let encapsulation_key_of_octets s = relabel (K.public_key_of_octets s)
  let encapsulation_key_to_octets = K.public_key_to_octets
  let encapsulation_key_of_decapsulation_key = K.public_key_of_secret_key
  let decapsulation_key_of_seed s = relabel (K.secret_key_of_coins s)
  let decapsulation_key_to_seed = K.secret_key_to_coins
  let decapsulation_key_to_octets = K.secret_key_to_octets
  let ciphertext_of_octets s = relabel (K.ciphertext_of_octets s)
  let ciphertext_to_octets = K.ciphertext_to_octets
  let shared_secret_key_to_octets = K.shared_secret_to_octets
end

module Kem_native (R : RNG) (K : KEM) = struct
  let names = [ ("coins", "seed") ]
  let relabel r = Result.map_error (relabel_kem names) r
  let backend = K.backend
  let available = K.available

  type error = Ml_kem.error =
    | Invalid_length of { what : string; expected : int; actual : int }
    | Invalid_encoding of string
    | Rng_failure

  let pp_error = Ml_kem.pp_error

  type public_key = K.public_key
  type secret_key = K.secret_key
  type ciphertext = K.ciphertext
  type shared_secret = K.shared_secret

  let seed_size = K.keypair_coin_size
  let public_key_size = K.public_key_size
  let secret_key_size = K.secret_key_size
  let ciphertext_size = K.ciphertext_size
  let shared_secret_size = K.shared_secret_size

  let keypair () =
    with_coins (module R) K.keypair_coin_size (fun coins ->
        relabel (K.keypair_derand ~coins))

  let enc pk =
    with_coins (module R) K.enc_coin_size (fun coins ->
        relabel (K.enc_derand pk ~coins))

  let dec = K.dec
  let public_key_of_octets s = relabel (K.public_key_of_octets s)
  let public_key_to_octets = K.public_key_to_octets
  let public_key_of_secret_key = K.public_key_of_secret_key
  let secret_key_of_seed s = relabel (K.secret_key_of_coins s)
  let secret_key_to_seed = K.secret_key_to_coins
  let secret_key_to_octets = K.secret_key_to_octets
  let ciphertext_of_octets s = relabel (K.ciphertext_of_octets s)
  let ciphertext_to_octets = K.ciphertext_to_octets
  let shared_secret_to_octets = K.shared_secret_to_octets
end

module Kem_fips_internal (K : KEM) = struct
  let names =
    [
      ("public key", "encapsulation key");
      ("secret key", "decapsulation key");
      ("coins", "m");
    ]

  let relabel r = Result.map_error (relabel_kem names) r

  type keypair = Ml_kem.Fips.keypair = {
    encapsulation_key : string;
    decapsulation_key : string;
  }

  type encapsulation = Ml_kem.Fips.encapsulation = {
    shared_secret_key : string;
    ciphertext : string;
  }

  let encapsulation_key_size = K.public_key_size
  let decapsulation_key_size = K.secret_key_size
  let ciphertext_size = K.ciphertext_size
  let ( let* ) = Result.bind

  let keygen_internal ~d ~z =
    let* () = Raw.check_length "d" 32 d in
    let* () = Raw.check_length "z" 32 z in
    let* ek, dk = K.Encoded.keypair_derand ~coins:(d ^ z) in
    Ok { encapsulation_key = ek; decapsulation_key = dk }

  let encaps_internal ~encapsulation_key ~m =
    let* ct, ss =
      relabel (K.Encoded.enc_derand ~public_key:encapsulation_key ~coins:m)
    in
    Ok { shared_secret_key = ss; ciphertext = ct }

  let decaps_internal ~decapsulation_key ~ciphertext =
    relabel (K.Encoded.dec ~ciphertext ~secret_key:decapsulation_key)

  let check_encapsulation_key = K.Encoded.check_pk
  let check_decapsulation_key = K.Encoded.check_sk
end

module Kem_native_derand (K : KEM) = struct
  type keypair = Ml_kem.Native.keypair = {
    public_key : string;
    secret_key : string;
  }

  type encapsulation = Ml_kem.Native.encapsulation = {
    ciphertext : string;
    shared_secret : string;
  }

  let public_key_size = K.public_key_size
  let secret_key_size = K.secret_key_size
  let ciphertext_size = K.ciphertext_size

  let keypair_derand ~coins =
    Result.map
      (fun (public_key, secret_key) -> { public_key; secret_key })
      (K.Encoded.keypair_derand ~coins)

  let enc_derand ~public_key ~coins =
    Result.map
      (fun (ciphertext, shared_secret) -> { ciphertext; shared_secret })
      (K.Encoded.enc_derand ~public_key ~coins)

  let dec = K.Encoded.dec
  let check_pk = K.Encoded.check_pk
  let check_sk = K.Encoded.check_sk
end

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

module Dsa_fips (R : RNG) (S : DSA) = struct
  let names =
    [
      ("verification key", "public key");
      ("signing key", "private key");
      ("randomness", "private key seed");
    ]

  let relabel r = Result.map_error (relabel_dsa names) r
  let backend = S.backend
  let available = S.available

  type error = Ml_dsa.error =
    | Invalid_length of { what : string; expected : int; actual : int }
    | Invalid_encoding of string
    | Context_too_long of int
    | Signing_failed
    | Rng_failure

  let pp_error = Ml_dsa.pp_error

  type public_key = S.verification_key
  type private_key = S.signing_key
  type signature = S.signature

  let seed_size = S.randomness_size
  let public_key_size = S.verification_key_size
  let private_key_size = S.signing_key_size
  let signature_size = S.signature_size

  let keygen () =
    match draw (module R) S.randomness_size with
    | None -> Error Rng_failure
    | Some randomness -> relabel (S.keygen ~randomness)

  let sign ?(context = "") sk ~message =
    sign_drawing (module R) ~context (fun ~randomness ->
        S.sign sk ~context ~message ~randomness)

  let sign_deterministic ?(context = "") sk ~message =
    S.sign sk ~context ~message ~randomness:zeros

  let verify ?(context = "") pk ~message sg = S.verify pk ~context ~message sg
  let private_key_of_seed s = relabel (S.signing_key_of_seed s)
  let private_key_to_seed = S.signing_key_to_seed
  let private_key_to_octets = S.signing_key_to_octets
  let public_key_of_private_key = S.verification_key_of_signing_key
  let public_key_of_octets s = relabel (S.verification_key_of_octets s)
  let public_key_to_octets = S.verification_key_to_octets
  let signature_of_octets s = relabel (S.signature_of_octets s)
  let signature_to_octets = S.signature_to_octets
end

module Dsa_native (R : RNG) (S : DSA) = struct
  let names =
    [
      ("verification key", "public key");
      ("signing key", "secret key");
      ("randomness", "seed");
    ]

  let relabel r = Result.map_error (relabel_dsa names) r
  let backend = S.backend
  let available = S.available

  type error = Ml_dsa.error =
    | Invalid_length of { what : string; expected : int; actual : int }
    | Invalid_encoding of string
    | Context_too_long of int
    | Signing_failed
    | Rng_failure

  let pp_error = Ml_dsa.pp_error

  type public_key = S.verification_key
  type secret_key = S.signing_key
  type signature = S.signature

  let seed_size = S.randomness_size
  let public_key_size = S.verification_key_size
  let secret_key_size = S.signing_key_size
  let signature_size = S.signature_size

  let keypair () =
    match draw (module R) S.randomness_size with
    | None -> Error Rng_failure
    | Some randomness -> relabel (S.keygen ~randomness)

  let signature ?(context = "") ~message sk =
    sign_drawing (module R) ~context (fun ~randomness ->
        S.sign sk ~context ~message ~randomness)

  let verify ?(context = "") sg ~message pk = S.verify pk ~context ~message sg
  let secret_key_of_seed s = relabel (S.signing_key_of_seed s)
  let secret_key_to_seed = S.signing_key_to_seed
  let secret_key_to_octets = S.signing_key_to_octets
  let public_key_of_secret_key = S.verification_key_of_signing_key
  let public_key_of_octets s = relabel (S.verification_key_of_octets s)
  let public_key_to_octets = S.verification_key_to_octets
  let signature_of_octets s = relabel (S.signature_of_octets s)
  let signature_to_octets = S.signature_to_octets
end

module Dsa_fips_internal (S : DSA) = struct
  let names =
    [
      ("verification key", "public key");
      ("signing key", "private key");
      ("randomness", "rnd");
    ]

  let relabel r = Result.map_error (relabel_dsa names) r

  type keypair = Ml_dsa.Fips.keypair = {
    public_key : string;
    private_key : string;
  }

  let public_key_size = S.verification_key_size
  let private_key_size = S.signing_key_size
  let signature_size = S.signature_size
  let ( let* ) = Result.bind

  let keygen_internal ~xi =
    let* () = Raw_dsa.check_length "xi" Raw_dsa.randomness_size xi in
    let* public_key, private_key = S.Encoded.keygen ~randomness:xi in
    Ok { public_key; private_key }

  let sign ~private_key ~message ~context ~rnd =
    relabel
      (S.Encoded.sign ~signing_key:private_key ~context ~message
         ~randomness:rnd)

  let verify ~public_key ~message ~signature ~context =
    S.Encoded.verify ~verification_key:public_key ~context ~message ~signature
end

module Dsa_native_derand (S : DSA) = struct
  let names =
    [
      ("verification key", "public key");
      ("signing key", "secret key");
      ("randomness", "rnd");
    ]

  let relabel r = Result.map_error (relabel_dsa names) r

  type keypair = Ml_dsa.Native.keypair = {
    public_key : string;
    secret_key : string;
  }

  let public_key_size = S.verification_key_size
  let secret_key_size = S.signing_key_size
  let signature_size = S.signature_size
  let ( let* ) = Result.bind

  let keypair_internal ~seed =
    let* () = Raw_dsa.check_length "seed" Raw_dsa.randomness_size seed in
    let* public_key, secret_key = S.Encoded.keygen ~randomness:seed in
    Ok { public_key; secret_key }

  let signature ~message ~context ~rnd ~secret_key =
    relabel
      (S.Encoded.sign ~signing_key:secret_key ~context ~message
         ~randomness:rnd)

  let verify ~signature ~message ~context ~public_key =
    S.Encoded.verify ~verification_key:public_key ~context ~message ~signature
end
