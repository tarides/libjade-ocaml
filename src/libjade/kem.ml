(* The core of one ML-KEM parameter set, named and shaped as libjade's C
   functions (keypair_derand, enc_derand, dec, check_pk, check_sk, with
   their public key, secret key, ciphertext, shared secret and coins), over
   the externals of Raw. The views (Views) show it under FIPS 203's names and
   under api.h's, and draw its coins from their random bit generator.

   The stub discipline holds here, and only here: every length is checked
   before a call, inputs are immutable strings and outputs bytes allocated
   for the call, and Cpu.guard runs before libjade does. *)

let ( let* ) = Result.bind

module Make (R : Raw.S) = struct
  let backend = "libjade " ^ R.name ^ " amd64 avx2 sct"
  let available () = Cpu.ok
  let guard () = Cpu.guard backend
  let public_key_size = R.public_key_size
  let secret_key_size = R.secret_key_size
  let ciphertext_size = R.ciphertext_size
  let shared_secret_size = Raw.shared_secret_size
  let keypair_coin_size = Raw.keypair_coin_size
  let enc_coin_size = Raw.enc_coin_size

  (* libjade's contract: keypair_derand returns 0 always, and enc_derand
     and dec return 0 on keys that passed check_pk and check_sk, which the
     typed functions below only take. Anything else is a broken contract,
     not an input error. *)
  let contract fn rc =
    if rc <> 0 then
      failwith (Printf.sprintf "%s: libjade %s returned %d" backend fn rc)

  let keypair coins =
    guard ();
    let pk = Bytes.create public_key_size in
    let sk = Bytes.create secret_key_size in
    contract "keypair_derand" (R.keypair_derand pk sk coins);
    (Bytes.unsafe_to_string pk, Bytes.unsafe_to_string sk)

  (* On encodings, with libjade's checks: what Libjade_for_testing shows. *)
  module Encoded = struct
    let keypair_derand ~coins =
      let* () = Raw.check_length "coins" keypair_coin_size coins in
      Ok (keypair coins)

    let enc_derand ~public_key ~coins =
      let* () = Raw.check_length "public key" public_key_size public_key in
      let* () = Raw.check_length "coins" enc_coin_size coins in
      guard ();
      let ct = Bytes.create ciphertext_size in
      let ss = Bytes.create shared_secret_size in
      (* enc_derand runs the modulus check of FIPS 203, Section 7.2. *)
      if R.enc_derand ct ss public_key coins = 0 then
        Ok (Bytes.unsafe_to_string ct, Bytes.unsafe_to_string ss)
      else Error (Ml_kem.Invalid_encoding "public key")

    let dec ~ciphertext ~secret_key =
      let* () = Raw.check_length "ciphertext" ciphertext_size ciphertext in
      let* () = Raw.check_length "secret key" secret_key_size secret_key in
      guard ();
      let ss = Bytes.create shared_secret_size in
      (* dec runs the hash check of FIPS 203, Section 7.3. *)
      if R.dec ss ciphertext secret_key = 0 then Ok (Bytes.unsafe_to_string ss)
      else Error (Ml_kem.Invalid_encoding "secret key")

    let check_pk s =
      String.length s = public_key_size
      && (guard ();
          R.check_pk s = 0)

    let check_sk s =
      String.length s = secret_key_size
      && (guard ();
          R.check_sk s = 0)
  end

  (* Typed keys, for the views. A public key has passed check_pk or comes
     from keypair_derand; a secret key comes only from its coins, so it passes
     check_sk, and keeps its coins and its public key. *)
  type public_key = string

  type secret_key = {
    coins : string;
    public_key : string;
    secret_key : string;
  }

  type ciphertext = string
  type shared_secret = string

  let keypair_derand ~coins =
    let* public_key, secret_key = Encoded.keypair_derand ~coins in
    Ok (public_key, { coins; public_key; secret_key })

  let enc_derand public_key ~coins =
    let* () = Raw.check_length "coins" enc_coin_size coins in
    guard ();
    let ct = Bytes.create ciphertext_size in
    let ss = Bytes.create shared_secret_size in
    contract "enc_derand" (R.enc_derand ct ss public_key coins);
    Ok (Bytes.unsafe_to_string ct, Bytes.unsafe_to_string ss)

  let dec ciphertext key =
    guard ();
    let ss = Bytes.create shared_secret_size in
    contract "dec" (R.dec ss ciphertext key.secret_key);
    Bytes.unsafe_to_string ss

  let public_key_of_octets s =
    let* () = Raw.check_length "public key" public_key_size s in
    if Encoded.check_pk s then Ok s
    else Error (Ml_kem.Invalid_encoding "public key")

  let public_key_to_octets pk = pk
  let public_key_of_secret_key key = key.public_key
  let secret_key_of_coins coins = Result.map snd (keypair_derand ~coins)
  let secret_key_to_coins key = key.coins
  let secret_key_to_octets key = key.secret_key

  let ciphertext_of_octets s =
    Result.map (fun () -> s) (Raw.check_length "ciphertext" ciphertext_size s)

  let ciphertext_to_octets c = c
  let shared_secret_to_octets ss = ss
end
