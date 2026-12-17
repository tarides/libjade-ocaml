(* The externals of libjade's ML-DSA-87 and the sizes of its header
   (vendor/src/include/mldsa87.h), with eta, k and l from FIPS 204, Table 1.
   Raw_dsa44, Raw_dsa65 and Raw_dsa87 differ only in these numbers and
   names. *)

let name = "mldsa87"
let eta = 2
let k = 8
let l = 7
let public_key_size = 2592
let private_key_size = 4896
let signature_size = 4627

external keygen : bytes -> bytes -> string -> int
  = "pqc_libjade_mldsa87_keygen"
[@@noalloc]

external sign : bytes -> string -> string -> string -> string -> int
  = "pqc_libjade_mldsa87_sign"
[@@noalloc]

external verify : string -> string -> string -> string -> int
  = "pqc_libjade_mldsa87_verify"
[@@noalloc]
