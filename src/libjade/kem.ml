(* The public interface (Ml_kem.S) over one libjade parameter set, with the
   expanded decapsulation key that the FIPS 203 view (Views.Kem_fips) and the
   native view expose. Libjade's interface seals it. *)

module Make (R : Raw.S) = struct
  let backend = "libjade " ^ R.name ^ " amd64 avx2 sct"
  let available () = Cpu.ok
  let guard () = Cpu.guard backend

  type nonrec error = Ml_kem.error =
    | Invalid_length of { what : string; expected : int; actual : int }
    | Invalid_encoding of string
    | Rng_failure

  let pp_error = Ml_kem.pp_error

  type encapsulation_key = string

  (* The seed, and what libjade's keypair derives from it: the encapsulation
     key and the expanded decapsulation key that dec takes. *)
  type decapsulation_key = { seed : string; ek : string; dk : string }
  type ciphertext = string
  type shared_secret_key = string

  let seed_size = Raw.keypair_coins_size
  let encapsulation_key_size = R.encapsulation_key_size
  let decapsulation_key_size = R.expanded_decapsulation_key_size
  let ciphertext_size = R.ciphertext_size
  let shared_secret_key_size = Raw.shared_secret_key_size

  (* libjade's contract: keypair and enc return 0 whenever their inputs are
     well-formed, which the callers below have checked. Anything else is a
     broken contract, not an input error. *)
  let contract fn rc =
    if rc <> 0 then
      failwith (Printf.sprintf "%s: libjade %s returned %d" backend fn rc)

  let draw ~random n =
    let s = random n in
    if String.length s <> n then
      invalid_arg
        (Printf.sprintf "%s: random %d returned %d bytes" backend n
           (String.length s));
    s

  let expand seed =
    guard ();
    let ek = Bytes.create R.encapsulation_key_size in
    let dk = Bytes.create R.expanded_decapsulation_key_size in
    contract "keypair" (R.keypair ek dk seed);
    {
      seed;
      ek = Bytes.unsafe_to_string ek;
      dk = Bytes.unsafe_to_string dk;
    }

  let generate ~random () =
    let key = expand (draw ~random seed_size) in
    (key.ek, key)

  let decapsulation_key_of_seed seed =
    Result.map
      (fun () -> expand seed)
      (Raw.check_length "decapsulation key seed" seed_size seed)

  let decapsulation_key_to_seed key = key.seed
  let encapsulation_key_of_decapsulation_key key = key.ek

  let encapsulation_key_of_octets s =
    match Raw.check_length "encapsulation key" encapsulation_key_size s with
    | Error _ as e -> e
    | Ok () ->
        guard ();
        if R.check_pk s = 0 then Ok s
        else Error (Invalid_encoding "encapsulation key")

  let encapsulation_key_to_octets ek = ek

  let ciphertext_of_octets s =
    Result.map (fun () -> s) (Raw.check_length "ciphertext" ciphertext_size s)

  let ciphertext_to_octets c = c
  let shared_secret_key_to_octets k = k

  let encapsulate ~random ek =
    guard ();
    let m = draw ~random Raw.enc_coins_size in
    let c = Bytes.create ciphertext_size in
    let k = Bytes.create shared_secret_key_size in
    contract "enc" (R.enc c k ek m);
    (Bytes.unsafe_to_string k, Bytes.unsafe_to_string c)

  let decapsulate key c =
    guard ();
    let k = Bytes.create shared_secret_key_size in
    (* key.dk comes from keypair, so it passes the hash check and dec
       returns 0. *)
    contract "dec" (R.dec k c key.dk);
    Bytes.unsafe_to_string k

  let decapsulation_key_to_octets key = key.dk
end
