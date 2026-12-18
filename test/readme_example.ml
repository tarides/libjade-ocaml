(* The example of README.md, kept compiling and passing. *)

(* The kernel's generator, through mirage-crypto-rng: after [use_default]
   below, every draw is a getrandom(2) call. Whether that is an approved RBG
   depends on the kernel (README, "Randomness"). *)
module Rbg = struct
  let generate n =
    match Mirage_crypto_rng.generate n with
    | s -> Some s
    | exception _ -> None (* for instance, not seeded *)
end

module Fips = Libjade.Fips.Make (Rbg)

let () =
  Mirage_crypto_rng_unix.use_default ();
  let module K = Fips.Mlkem768 in
  assert (K.available ());
  let ek, dk = Result.get_ok (K.keygen ()) in
  let k, c = Result.get_ok (K.encaps ek) in
  assert (
    K.shared_secret_key_to_octets k
    = K.shared_secret_key_to_octets (K.decaps dk c));
  let module S = Fips.Mldsa65 in
  let pk, sk = Result.get_ok (S.keygen ()) in
  let message = "hello" and context = "example" in
  match S.sign ~context sk ~message with
  | Ok signature -> assert (S.verify ~context pk ~message signature)
  | Error e -> failwith (Format.asprintf "%a" S.pp_error e)
