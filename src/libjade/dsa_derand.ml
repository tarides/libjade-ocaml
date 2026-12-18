(* The deterministic entry points (Ml_dsa.DERAND) over one libjade
   parameter set, for known-answer tests. *)

module Make (R : Raw_dsa.S) : Ml_dsa.DERAND = struct
  type keypair = Ml_dsa.keypair = {
    public_key : string;
    expanded_private_key : string;
  }

  let backend = "libjade " ^ R.name
  let guard () = Cpu.guard backend
  let private_key_size = R.private_key_size
  let public_key_size = R.public_key_size
  let signature_size = R.signature_size
  let ( let* ) = Result.bind

  let keygen ~xi =
    let* () = Raw_dsa.check_length "xi" Raw_dsa.seed_size xi in
    guard ();
    let pk = Bytes.create public_key_size in
    let sk = Bytes.create private_key_size in
    ignore (R.keygen pk sk xi : int);
    Ok
      {
        Ml_dsa.public_key = Bytes.unsafe_to_string pk;
        expanded_private_key = Bytes.unsafe_to_string sk;
      }

  let sign ~expanded_private_key ~context ~message ~randomness =
    let* () =
      Raw_dsa.check_length "private key" private_key_size expanded_private_key
    in
    let* () =
      Raw_dsa.check_length "randomness" Raw_dsa.randomness_size randomness
    in
    let* () = Raw_dsa.check_context context in
    let* () = Raw_dsa.check_private_key (module R) expanded_private_key in
    guard ();
    let s = Bytes.create signature_size in
    if R.sign s expanded_private_key context message randomness = 0 then
      Ok (Bytes.unsafe_to_string s)
    else Error Ml_dsa.Signing_failed

  let verify ~public_key ~context ~message ~signature =
    String.length public_key = public_key_size
    && String.length signature = signature_size
    && String.length context <= Raw_dsa.max_context_size
    && (guard ();
        R.verify public_key context message signature = 0)
end
