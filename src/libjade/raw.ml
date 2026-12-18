(* What Kem needs from one parameter set: Raw512, Raw768, Raw1024, named and
   shaped as libjade's C functions and size macros (vendor/src/include).

   The externals take outputs first, as the libjade functions do, and return
   libjade's int result. Their preconditions, which Kem establishes: every
   argument has the size given here (the shared secret: 32 bytes; coins: 64
   bytes for keypair_derand, 32 for enc_derand), and the machine passes
   Cpu.ok. *)

module type S = sig
  val name : string
  val public_key_size : int
  val secret_key_size : int
  val ciphertext_size : int

  val keypair_derand : bytes -> bytes -> string -> int
  (** [keypair_derand public_key secret_key coins] *)

  val enc_derand : bytes -> bytes -> string -> string -> int
  (** [enc_derand ciphertext shared_secret public_key coins] *)

  val dec : bytes -> string -> string -> int
  (** [dec shared_secret ciphertext secret_key] *)

  val check_pk : string -> int
  val check_sk : string -> int
end

let shared_secret_size = 32
let keypair_coin_size = 64
let enc_coin_size = 32

let check_length what expected s =
  let actual = String.length s in
  if actual = expected then Ok ()
  else Error (Ml_kem.Invalid_length { what; expected; actual })
