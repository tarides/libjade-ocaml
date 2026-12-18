(* The FIPS view (fips.ml) over the cores (Kem, Dsa): renaming, reordering,
   drawing randomness and relabelling error messages into FIPS 203 and FIPS
   204's names. native_view.ml does the same for api.h's. *)

open View_common

module Kem (R : RNG) (K : KEM) = struct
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

module Dsa (R : RNG) (S : DSA) = struct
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

module Kem_deterministic (K : KEM) = struct
  let names =
    [
      ("public key", "encapsulation key");
      ("secret key", "decapsulation key");
      ("coins", "m");
    ]

  let relabel r = Result.map_error (relabel_kem names) r

  type keypair = Fips.mlkem_keypair = {
    encapsulation_key : string;
    decapsulation_key : string;
  }

  type encapsulation = Fips.mlkem_encapsulation = {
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

module Dsa_deterministic (S : DSA) = struct
  let names =
    [
      ("verification key", "public key");
      ("signing key", "private key");
      ("randomness", "rnd");
    ]

  let relabel r = Result.map_error (relabel_dsa names) r

  type keypair = Fips.mldsa_keypair = {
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
