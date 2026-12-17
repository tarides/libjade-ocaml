(* The examples of README.md, kept compiling and passing. *)

let () =
  Mirage_crypto_rng_unix.use_default ();
  (* random n must return n cryptographically secure random bytes *)
  let random n = Mirage_crypto_rng.generate n in
  let module K = Pqc_libjade.Mlkem768 in
  assert (K.available ());
  let ek, dk = K.generate ~random () in
  let k, c = K.encapsulate ~random ek in
  assert (
    K.shared_secret_key_to_octets k
    = K.shared_secret_key_to_octets (K.decapsulate dk c));
  let module S = Pqc_libjade.Mldsa65 in
  let pk, sk = S.generate ~random () in
  let message = "hello" and context = "example" in
  match S.sign ~context ~random sk ~message with
  | Ok signature -> assert (S.verify ~context pk ~message signature)
  | Error e -> failwith (Format.asprintf "%a" S.pp_error e)
