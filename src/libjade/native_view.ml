(* The native view (native.ml) over the cores (Kem, Dsa): renaming,
   reordering, drawing randomness and relabelling error messages into api.h's
   names. fips_view.ml does the same for FIPS 203 and FIPS 204's. *)

open View_common

module Kem (R : RNG) (K : KEM) = struct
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

module Dsa (R : RNG) (S : DSA) = struct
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

module Kem_deterministic (K : KEM) = struct
  type keypair = Native.mlkem_keypair = {
    public_key : string;
    secret_key : string;
  }

  type encapsulation = Native.mlkem_encapsulation = {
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

module Dsa_deterministic (S : DSA) = struct
  let names =
    [
      ("verification key", "public key");
      ("signing key", "secret key");
      ("randomness", "rnd");
    ]

  let relabel r = Result.map_error (relabel_dsa names) r

  type keypair = Native.mldsa_keypair = {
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
