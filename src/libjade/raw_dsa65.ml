(* The externals of libjade's ML-DSA-65 and the sizes of its header
   (vendor/src/include/mldsa65.h), with eta, k and l from FIPS 204, Table 1.
   Raw_dsa44, Raw_dsa65 and Raw_dsa87 differ only in these numbers and
   names. *)

let name = "mldsa65"
let eta = 4
let k = 6
let l = 5
let public_key_size = 1952
let private_key_size = 4032
let signature_size = 3309

external keygen : bytes -> bytes -> string -> int
  = "pqc_libjade_mldsa65_keygen"
[@@noalloc]

external sign : bytes -> string -> string -> string -> string -> int
  = "pqc_libjade_mldsa65_sign"
[@@noalloc]

external verify : string -> string -> string -> string -> int
  = "pqc_libjade_mldsa65_verify"
[@@noalloc]
