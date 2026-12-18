(* libjade, through its FIPS view. The view is applied to a generator that
   gives the bytes set before each timed call (untimed), so that encapsulation
   and signing run on bench.c's inputs; drawing them is part of the timed
   call, as it is for any application. *)

let next = ref ""

module Fips = Libjade.Fips (struct
  let generate _ = Some !next
end)

module Kem (M : Libjade.Ml_kem.Fips.S) = struct
  type seed = string
  type coins = unit
  type keypair = (M.decapsulation_key, M.error) result
  type dk = M.decapsulation_key
  type ek = M.encapsulation_key
  type encaps = (M.shared_secret_key * M.ciphertext, M.error) result
  type ct = M.ciphertext
  type ss = M.shared_secret_key

  let seed s = s
  let coins m = next := m
  let keypair = M.decapsulation_key_of_seed
  let encaps ek () = M.encaps ek
  let decaps = M.decaps
  let dk = Result.get_ok
  let ek kp = M.encapsulation_key_of_decapsulation_key (dk kp)
  let ct e = snd (Result.get_ok e)
  let ss e = fst (Result.get_ok e)
  let ek_octets = M.encapsulation_key_to_octets
  let ct_octets = M.ciphertext_to_octets
  let ss_octets = M.shared_secret_key_to_octets
end

module Sig (M : Libjade.Ml_dsa.Fips.S) = struct
  type seed = string
  type rnd = unit
  type keygen = (M.private_key, M.error) result
  type sk = M.private_key
  type pk = M.public_key
  type sign = (M.signature, M.error) result
  type sg = M.signature

  let seed s = s
  let rnd r = next := r
  let keygen = M.private_key_of_seed
  let sign sk message () = M.sign sk ~message
  let verify pk message sg = M.verify pk ~message sg
  let sk = Result.get_ok
  let pk kp = M.public_key_of_private_key (sk kp)
  let sg = Result.get_ok
  let pk_octets = M.public_key_to_octets
  let sg_octets = M.signature_to_octets
end

let () =
  let open Bench_common in
  main ~backend:"libjade"
    [
      ("ML-KEM-512", Kem (module Kem (Fips.Mlkem512)));
      ("ML-KEM-768", Kem (module Kem (Fips.Mlkem768)));
      ("ML-KEM-1024", Kem (module Kem (Fips.Mlkem1024)));
      ("ML-DSA-44", Sig (module Sig (Fips.Mldsa44)));
      ("ML-DSA-65", Sig (module Sig (Fips.Mldsa65)));
      ("ML-DSA-87", Sig (module Sig (Fips.Mldsa87)));
    ]
