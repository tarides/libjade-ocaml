(* The externals of libjade's ML-KEM-512 and the sizes of its header
   (vendor/src/include/mlkem512.h). Raw512, Raw768 and Raw1024 differ only in
   these numbers and names. *)

let name = "mlkem512"
let encapsulation_key_size = 800
let expanded_decapsulation_key_size = 1632
let ciphertext_size = 768

external keypair : bytes -> bytes -> string -> int
  = "pqc_libjade_mlkem512_keypair"
[@@noalloc]

external enc : bytes -> bytes -> string -> string -> int
  = "pqc_libjade_mlkem512_enc"
[@@noalloc]

external dec : bytes -> string -> string -> int = "pqc_libjade_mlkem512_dec"
[@@noalloc]

external check_pk : string -> int = "pqc_libjade_mlkem512_check_pk"
[@@noalloc]

external check_sk : string -> int = "pqc_libjade_mlkem512_check_sk"
[@@noalloc]
