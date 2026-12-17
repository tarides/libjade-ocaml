(* The externals of libjade's ML-KEM-768 and the sizes of its header
   (vendor/src/include/mlkem768.h). Raw512, Raw768 and Raw1024 differ only in
   these numbers and names. *)

let name = "mlkem768"
let encapsulation_key_size = 1184
let expanded_decapsulation_key_size = 2400
let ciphertext_size = 1088

external keypair : bytes -> bytes -> string -> int
  = "pqc_libjade_mlkem768_keypair"
[@@noalloc]

external enc : bytes -> bytes -> string -> string -> int
  = "pqc_libjade_mlkem768_enc"
[@@noalloc]

external dec : bytes -> string -> string -> int = "pqc_libjade_mlkem768_dec"
[@@noalloc]

external check_pk : string -> int = "pqc_libjade_mlkem768_check_pk"
[@@noalloc]

external check_sk : string -> int = "pqc_libjade_mlkem768_check_sk"
[@@noalloc]
