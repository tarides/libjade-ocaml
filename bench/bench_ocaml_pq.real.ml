(* ocaml-pq's mlkem and mldsa, pure OCaml. *)

module type MLKEM = sig
  type encapsulation_key
  type decapsulation_key
  type ciphertext
  type shared_secret
  type error

  val decapsulation_key_of_seed : string -> (decapsulation_key, error) result

  val encapsulation_key_of_decapsulation_key :
    decapsulation_key -> encapsulation_key

  val encapsulation_key_to_octets : encapsulation_key -> string
  val ciphertext_to_octets : ciphertext -> string
  val shared_secret_to_octets : shared_secret -> string

  val encapsulate :
    random:(int -> string) -> encapsulation_key -> ciphertext * shared_secret

  val decapsulate : decapsulation_key -> ciphertext -> shared_secret
end

module type MLDSA = sig
  type signing_key
  type verification_key
  type signature
  type error

  val signing_key_of_seed : string -> (signing_key, error) result
  val verification_key_of_signing_key : signing_key -> verification_key
  val verification_key_to_octets : verification_key -> string
  val signature_to_octets : signature -> string

  val sign :
    ?context:string ->
    random:(int -> string) ->
    signing_key ->
    message:string ->
    (signature, error) result

  val verify :
    ?context:string -> verification_key -> message:string -> signature -> bool
end

module Kem (M : MLKEM) = struct
  type seed = string
  type coins = int -> string
  type keypair = (M.decapsulation_key, M.error) result
  type dk = M.decapsulation_key
  type ek = M.encapsulation_key
  type encaps = M.ciphertext * M.shared_secret
  type ct = M.ciphertext
  type ss = M.shared_secret

  let seed s = s
  let coins m _ = m
  let keypair = M.decapsulation_key_of_seed
  let encaps ek random = M.encapsulate ~random ek
  let decaps = M.decapsulate
  let dk = Result.get_ok
  let ek kp = M.encapsulation_key_of_decapsulation_key (dk kp)
  let ct = fst
  let ss = snd
  let ek_octets = M.encapsulation_key_to_octets
  let ct_octets = M.ciphertext_to_octets
  let ss_octets = M.shared_secret_to_octets
end

module Sig (M : MLDSA) = struct
  type seed = string
  type rnd = int -> string
  type keygen = (M.signing_key, M.error) result
  type sk = M.signing_key
  type pk = M.verification_key
  type sign = (M.signature, M.error) result
  type sg = M.signature

  let seed s = s
  let rnd r _ = r
  let keygen = M.signing_key_of_seed
  let sign sk message random = M.sign ~random sk ~message
  let verify pk message sg = M.verify pk ~message sg
  let sk = Result.get_ok
  let pk kp = M.verification_key_of_signing_key (sk kp)
  let sg = Result.get_ok
  let pk_octets = M.verification_key_to_octets
  let sg_octets = M.signature_to_octets
end

let () =
  let open Bench_common in
  main ~backend:"ocaml-pq"
    [
      ("ML-KEM-512", Kem (module Kem (Mlkem.Mlkem512)));
      ("ML-KEM-768", Kem (module Kem (Mlkem.Mlkem768)));
      ("ML-KEM-1024", Kem (module Kem (Mlkem.Mlkem1024)));
      ("ML-DSA-44", Sig (module Sig (Mldsa.Mldsa44)));
      ("ML-DSA-65", Sig (module Sig (Mldsa.Mldsa65)));
      ("ML-DSA-87", Sig (module Sig (Mldsa.Mldsa87)));
    ]
