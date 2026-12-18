(* nox-crypto-pq: libcrux's C++ extraction (ML-KEM portable, ML-DSA AVX2
   when the CPU has it). It has no ML-DSA-44. *)

module Kem (M : Crypto_pq.Kem) = struct
  type seed = Secret.t
  type coins = string
  type keypair = (M.priv * M.pub, Crypto_pq.error) result
  type dk = M.priv
  type ek = M.pub
  type encaps = string * string
  type ct = string
  type ss = (string, Crypto_pq.error) result

  let seed s = Secret.of_bytes (Bytes.of_string s)
  let coins m = m
  let keypair = M.of_seed
  let encaps ek randomness = M.encapsulate ~randomness ek
  let decaps = M.decapsulate
  let dk kp = fst (Result.get_ok kp)
  let ek kp = snd (Result.get_ok kp)
  let ct = fst
  let ss (_, s) = Ok s
  let ek_octets = M.pub_to_octets
  let ct_octets ct = ct
  let ss_octets = Result.get_ok
end

module Sig (M : Crypto_pq.Dsa) = struct
  type seed = Secret.t
  type rnd = M.variant
  type keygen = (M.priv * M.pub, Crypto_pq.error) result
  type sk = M.priv
  type pk = M.pub
  type sign = string
  type sg = string

  let seed s = Secret.of_bytes (Bytes.of_string s)
  let rnd r = `Rnd r
  let keygen = M.of_seed
  let sign key msg variant = M.sign ~variant ~key msg
  let verify key msg signature = M.verify ~key ~signature msg
  let sk kp = fst (Result.get_ok kp)
  let pk kp = snd (Result.get_ok kp)
  let sg s = s
  let pk_octets = M.pub_to_octets
  let sg_octets s = s
end

let () =
  let open Bench_common in
  main ~backend:"nox-crypto-pq"
    [
      ("ML-KEM-512", Kem (module Kem (Crypto_pq.Mlkem512)));
      ("ML-KEM-768", Kem (module Kem (Crypto_pq.Mlkem768)));
      ("ML-KEM-1024", Kem (module Kem (Crypto_pq.Mlkem1024)));
      ("ML-DSA-65", Sig (module Sig (Crypto_pq.Mldsa65)));
      ("ML-DSA-87", Sig (module Sig (Crypto_pq.Mldsa87)));
    ]
