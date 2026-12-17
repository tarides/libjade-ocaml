(* The deterministic entry points (Pqc.Ml_kem.DERAND) over one libjade
   parameter set, for known-answer tests. *)

module Make (R : Raw.S) : Pqc.Ml_kem.DERAND = struct
  let guard () = Cpu.guard ("libjade " ^ R.name)
  let encapsulation_key_size = R.encapsulation_key_size
  let expanded_decapsulation_key_size = R.expanded_decapsulation_key_size
  let ciphertext_size = R.ciphertext_size
  let ( let* ) = Result.bind

  let keygen ~d ~z =
    let* () = Raw.check_length "d" 32 d in
    let* () = Raw.check_length "z" 32 z in
    guard ();
    let ek = Bytes.create encapsulation_key_size in
    let dk = Bytes.create expanded_decapsulation_key_size in
    if R.keypair ek dk (d ^ z) = 0 then
      Ok (Bytes.unsafe_to_string dk, Bytes.unsafe_to_string ek)
    else failwith ("libjade " ^ R.name ^ ": keypair failed")

  let encapsulate ~encapsulation_key ~randomness =
    let* () =
      Raw.check_length "encapsulation key" encapsulation_key_size
        encapsulation_key
    in
    let* () = Raw.check_length "randomness" Raw.enc_coins_size randomness in
    guard ();
    let c = Bytes.create ciphertext_size in
    let k = Bytes.create Raw.shared_secret_size in
    if R.enc c k encapsulation_key randomness = 0 then
      Ok (Bytes.unsafe_to_string c, Bytes.unsafe_to_string k)
    else Error (Pqc.Ml_kem.Invalid_encoding "encapsulation key")

  let decapsulate ~expanded_decapsulation_key ~ciphertext =
    let* () =
      Raw.check_length "decapsulation key" expanded_decapsulation_key_size
        expanded_decapsulation_key
    in
    let* () = Raw.check_length "ciphertext" ciphertext_size ciphertext in
    guard ();
    let k = Bytes.create Raw.shared_secret_size in
    if R.dec k ciphertext expanded_decapsulation_key = 0 then
      Ok (Bytes.unsafe_to_string k)
    else Error (Pqc.Ml_kem.Invalid_encoding "decapsulation key")

  let check_encapsulation_key s =
    String.length s = encapsulation_key_size
    && (guard ();
        R.check_pk s = 0)

  let check_decapsulation_key s =
    String.length s = expanded_decapsulation_key_size
    && (guard ();
        R.check_sk s = 0)
end
