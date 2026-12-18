(* Nitrokey's ocaml-mldsa-native (opam package mldsa-native, library
   Mldsa): mldsa-native's C, with its AVX2 backend on x86-64. ML-DSA only. *)

module Sig (M : Mldsa.S) = struct
  type seed = string
  type rnd = string
  type keygen = M.priv * M.pub
  type sk = M.priv
  type pk = M.pub
  type sign = (string, Mldsa.error) result
  type sg = string

  let seed s = s
  let rnd r = r
  let keygen seed = M.generate ~seed
  let sign sk msg rnd = M.sign ~rnd sk msg
  let verify pk msg sg = M.verify pk ~msg sg
  let sk = fst
  let pk = snd
  let sg = Result.get_ok
  let pk_octets = M.pub_to_octets
  let sg_octets s = s
end

let () =
  let open Bench_common in
  main ~backend:"ocaml-mldsa-native"
    [
      ("ML-DSA-44", Sig (module Sig (Mldsa.Mldsa44)));
      ("ML-DSA-65", Sig (module Sig (Mldsa.Mldsa65)));
      ("ML-DSA-87", Sig (module Sig (Mldsa.Mldsa87)));
    ]
