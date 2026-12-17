(* The externals of libjade's ML-KEM-1024 and the sizes of its header
   (vendor/src/include/mlkem1024.h). Raw512, Raw768 and Raw1024 differ only in
   these numbers and names. *)

let name = "mlkem1024"
let encapsulation_key_size = 1568
let expanded_decapsulation_key_size = 3168
let ciphertext_size = 1568

external keypair : bytes -> bytes -> string -> int
  = "pqc_libjade_mlkem1024_keypair"
[@@noalloc]

external enc : bytes -> bytes -> string -> string -> int
  = "pqc_libjade_mlkem1024_enc"
[@@noalloc]

external dec : bytes -> string -> string -> int = "pqc_libjade_mlkem1024_dec"
[@@noalloc]

external check_pk : string -> int = "pqc_libjade_mlkem1024_check_pk"
[@@noalloc]

external check_sk : string -> int = "pqc_libjade_mlkem1024_check_sk"
[@@noalloc]
