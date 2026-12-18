(* The core of one ML-DSA parameter set, named and shaped as libjade's C
   functions (keygen, sign, verify, with their verification key, signing key,
   signature, context and randomness), over the externals of Raw_dsa. The
   views (Views) show it under FIPS 204's names and under api.h's, and draw
   its randomness from their random bit generator.

   The stub discipline holds here, and only here: every length, and the
   context's, is checked before a call, inputs are immutable strings and
   outputs bytes allocated for the call, and Cpu.guard runs before libjade
   does. *)

let ( let* ) = Result.bind

module Make (R : Raw_dsa.S) = struct
  let backend = "libjade " ^ R.name ^ " amd64 avx2 sct"
  let available () = Cpu.ok
  let guard () = Cpu.guard backend
  let verification_key_size = R.verification_key_size
  let signing_key_size = R.signing_key_size
  let signature_size = R.signature_size
  let randomness_size = Raw_dsa.randomness_size

  let keygen_raw randomness =
    guard ();
    let vk = Bytes.create verification_key_size in
    let sk = Bytes.create signing_key_size in
    (* libjade's keygen returns nothing; its stub returns 0. *)
    ignore (R.keygen vk sk randomness : int);
    (Bytes.unsafe_to_string vk, Bytes.unsafe_to_string sk)

  (* The signing key's s1 and s2 are in range (keys from keygen always are)
     and the context has been checked, so libjade's -1 can only mean that the
     signing loop reached its bound. *)
  let sign_raw signing_key ~context ~message ~randomness =
    guard ();
    let s = Bytes.create signature_size in
    if R.sign s signing_key context message randomness = 0 then
      Ok (Bytes.unsafe_to_string s)
    else Error Ml_dsa.Signing_failed

  let verify_raw verification_key ~context ~message signature =
    String.length context <= Raw_dsa.max_context_size
    && (guard ();
        R.verify verification_key context message signature = 0)

  (* On encodings, with the checks libjade needs: what Libjade_for_testing
     shows. *)
  module Encoded = struct
    let keygen ~randomness =
      let* () = Raw_dsa.check_length "randomness" randomness_size randomness in
      Ok (keygen_raw randomness)

    let sign ~signing_key ~context ~message ~randomness =
      let* () =
        Raw_dsa.check_length "signing key" signing_key_size signing_key
      in
      let* () = Raw_dsa.check_length "randomness" randomness_size randomness in
      let* () = Raw_dsa.check_context context in
      let* () = Raw_dsa.check_signing_key (module R) signing_key in
      sign_raw signing_key ~context ~message ~randomness

    let verify ~verification_key ~context ~message ~signature =
      String.length verification_key = verification_key_size
      && String.length signature = signature_size
      && verify_raw verification_key ~context ~message signature
  end

  (* Typed keys, for the views. A signing key comes only from its seed (the
     randomness of keygen, xi in FIPS 204), and keeps it and its
     verification key. *)
  type verification_key = string

  type signing_key = {
    seed : string;
    signing_key : string;
    verification_key : string;
  }

  type signature = string

  let keygen ~randomness =
    let* verification_key, signing_key = Encoded.keygen ~randomness in
    Ok (verification_key, { seed = randomness; signing_key; verification_key })

  let sign key ~context ~message ~randomness =
    let* () = Raw_dsa.check_length "randomness" randomness_size randomness in
    let* () = Raw_dsa.check_context context in
    sign_raw key.signing_key ~context ~message ~randomness

  let verify verification_key ~context ~message signature =
    verify_raw verification_key ~context ~message signature

  let signing_key_of_seed seed = Result.map snd (keygen ~randomness:seed)
  let signing_key_to_seed key = key.seed
  let signing_key_to_octets key = key.signing_key
  let verification_key_of_signing_key key = key.verification_key

  let verification_key_of_octets s =
    let* () =
      Raw_dsa.check_length "verification key" verification_key_size s
    in
    Ok s

  let verification_key_to_octets vk = vk

  let signature_of_octets s =
    let* () = Raw_dsa.check_length "signature" signature_size s in
    Ok s

  let signature_to_octets s = s
end
