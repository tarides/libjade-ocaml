(* The externals of libjade's ML-DSA-44 and the sizes of its header
   (vendor/src/include/mldsa44.h), with eta, k and l from FIPS 204, Table 1.
   Raw_dsa44, Raw_dsa65 and Raw_dsa87 differ only in these numbers and
   names. *)

let name = "mldsa44"
let eta = 2
let k = 4
let l = 4
let public_key_size = 1312
let private_key_size = 2560
let signature_size = 2420

external keygen : bytes -> bytes -> string -> int
  = "pqc_libjade_mldsa44_keygen"
[@@noalloc]

external sign : bytes -> string -> string -> string -> string -> int
  = "pqc_libjade_mldsa44_sign"
[@@noalloc]

external verify : string -> string -> string -> string -> int
  = "pqc_libjade_mldsa44_verify"
[@@noalloc]
