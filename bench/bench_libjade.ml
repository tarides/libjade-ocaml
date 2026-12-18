(* pqc-libjade, through its public interface. *)

module Kem (M : Pqc_libjade.Ml_kem.S) = struct
  type seed = string
  type coins = int -> string
  type keypair = (M.decapsulation_key, M.error) result
  type dk = M.decapsulation_key
  type ek = M.encapsulation_key
  type encaps = M.shared_secret_key * M.ciphertext
  type ct = M.ciphertext
  type ss = M.shared_secret_key

  let seed s = s
  let coins m _ = m
  let keypair = M.decapsulation_key_of_seed
  let encaps ek random = M.encapsulate ~random ek
  let decaps = M.decapsulate
  let dk = Result.get_ok
  let ek kp = M.encapsulation_key_of_decapsulation_key (dk kp)
  let ct = snd
  let ss = fst
  let ek_octets = M.encapsulation_key_to_octets
  let ct_octets = M.ciphertext_to_octets
  let ss_octets = M.shared_secret_key_to_octets
end

module Sig (M : Pqc_libjade.Ml_dsa.S) = struct
  type seed = string
  type rnd = int -> string
  type keygen = (M.private_key, M.error) result
  type sk = M.private_key
  type pk = M.public_key
  type sign = (M.signature, M.error) result
  type sg = M.signature

  let seed s = s
  let rnd r _ = r
  let keygen = M.private_key_of_seed
  let sign sk message random = M.sign ~random sk ~message
  let verify pk message sg = M.verify pk ~message sg
  let sk = Result.get_ok
  let pk kp = M.public_key_of_private_key (sk kp)
  let sg = Result.get_ok
  let pk_octets = M.public_key_to_octets
  let sg_octets = M.signature_to_octets
end

let () =
  let open Bench_common in
  main ~backend:"pqc-libjade"
    [
      ("ML-KEM-512", Kem (module Kem (Pqc_libjade.Mlkem512)));
      ("ML-KEM-768", Kem (module Kem (Pqc_libjade.Mlkem768)));
      ("ML-KEM-1024", Kem (module Kem (Pqc_libjade.Mlkem1024)));
      ("ML-DSA-44", Sig (module Sig (Pqc_libjade.Mldsa44)));
      ("ML-DSA-65", Sig (module Sig (Pqc_libjade.Mldsa65)));
      ("ML-DSA-87", Sig (module Sig (Pqc_libjade.Mldsa87)));
    ]
