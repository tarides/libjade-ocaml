(* The externals of libjade's ML-KEM-768 and the sizes of its header
   (vendor/src/include/mlkem768.h). Raw512, Raw768 and Raw1024 differ only in
   these numbers and names. *)

let name = "mlkem768"
let public_key_size = 1184
let secret_key_size = 2400
let ciphertext_size = 1088

external keypair_derand : bytes -> bytes -> string -> int
  = "libjade_mlkem768_keypair"
[@@noalloc]

external enc_derand : bytes -> bytes -> string -> string -> int
  = "libjade_mlkem768_enc"
[@@noalloc]

external dec : bytes -> string -> string -> int = "libjade_mlkem768_dec"
[@@noalloc]

external check_pk : string -> int = "libjade_mlkem768_check_pk"
[@@noalloc]

external check_sk : string -> int = "libjade_mlkem768_check_sk"
[@@noalloc]
