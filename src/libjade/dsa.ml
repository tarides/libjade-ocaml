(* The public interface (Ml_dsa.S) over one libjade parameter set. *)

module Make (R : Raw_dsa.S) : Ml_dsa.S = struct
  let backend = "libjade " ^ R.name ^ " amd64 avx2 sct"
  let available () = Cpu.ok
  let guard () = Cpu.guard backend

  type nonrec error = Ml_dsa.error =
    | Invalid_length of { what : string; expected : int; actual : int }
    | Invalid_encoding of string
    | Context_too_long of int
    | Signing_failed
    | Rng_failure

  let pp_error = Ml_dsa.pp_error

  (* The seed, and what libjade's keygen derives from it: the expanded
     private key that sign takes, and the public key. *)
  type private_key = { seed : string; sk : string; pk : string }
  type public_key = string
  type signature = string

  let seed_size = Raw_dsa.seed_size
  let private_key_size = R.private_key_size
  let public_key_size = R.public_key_size
  let signature_size = R.signature_size
  let ( let* ) = Result.bind

  let draw ~random n =
    let s = random n in
    if String.length s <> n then
      invalid_arg
        (Printf.sprintf "%s: random %d returned %d bytes" backend n
           (String.length s));
    s

  let expand seed =
    guard ();
    let pk = Bytes.create public_key_size in
    let sk = Bytes.create private_key_size in
    (* libjade's keygen returns nothing; its stub returns 0. *)
    ignore (R.keygen pk sk seed : int);
    { seed; sk = Bytes.unsafe_to_string sk; pk = Bytes.unsafe_to_string pk }

  let generate ~random () =
    let key = expand (draw ~random seed_size) in
    (key.pk, key)

  let private_key_of_seed seed =
    let* () = Raw_dsa.check_length "private key seed" seed_size seed in
    Ok (expand seed)

  let private_key_to_seed key = key.seed
  let private_key_to_octets key = key.sk
  let public_key_of_private_key key = key.pk

  let public_key_of_octets s =
    let* () = Raw_dsa.check_length "public key" public_key_size s in
    Ok s

  let public_key_to_octets pk = pk

  let signature_of_octets s =
    let* () = Raw_dsa.check_length "signature" signature_size s in
    Ok s

  let signature_to_octets s = s

  (* key.sk comes from keygen, so its s1 and s2 are in range; the context
     has been checked, so libjade's -1 can only mean that the signing loop
     reached its bound. *)
  let sign_with ~context key ~message rnd =
    guard ();
    let s = Bytes.create signature_size in
    if R.sign s key.sk context message rnd = 0 then
      Ok (Bytes.unsafe_to_string s)
    else Error Signing_failed

  let sign ?(context = "") ~random key ~message =
    let* () = Raw_dsa.check_context context in
    sign_with ~context key ~message (draw ~random Raw_dsa.randomness_size)

  let zeros = String.make Raw_dsa.randomness_size '\000'

  let sign_deterministic ?(context = "") key ~message =
    let* () = Raw_dsa.check_context context in
    sign_with ~context key ~message zeros

  let verify ?(context = "") pk ~message signature =
    String.length context <= Raw_dsa.max_context_size
    && (guard ();
        R.verify pk context message signature = 0)
end
