(* The example of README.md, kept compiling and passing. *)

module K = Pqc_libjade.Mlkem768

let () =
  Mirage_crypto_rng_unix.use_default ();
  (* random n must return n cryptographically secure random bytes *)
  let random n = Mirage_crypto_rng.generate n in
  assert (K.available ());
  let dk, ek = K.generate ~random () in
  let c, k = K.encapsulate ~random ek in
  assert (
    K.shared_secret_to_octets k
    = K.shared_secret_to_octets (K.decapsulate dk c))
