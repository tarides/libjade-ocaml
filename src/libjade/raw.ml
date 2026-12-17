(* What Kem and Derand need from one parameter set: Raw512, Raw768, Raw1024.

   The externals take outputs first, as the libjade functions do, and return
   libjade's int result. Their preconditions, which the callers in Kem and
   Derand establish: every argument has the size given here (the shared
   secret: 32 bytes; coins: 64 bytes for keypair, 32 for enc), and the
   machine passes Cpu.ok. *)

module type S = sig
  val name : string
  val encapsulation_key_size : int
  val expanded_decapsulation_key_size : int
  val ciphertext_size : int

  val keypair : bytes -> bytes -> string -> int
  (** [keypair ek dk coins] *)

  val enc : bytes -> bytes -> string -> string -> int
  (** [enc ciphertext shared_secret_key ek coins] *)

  val dec : bytes -> string -> string -> int
  (** [dec shared_secret_key ciphertext dk] *)

  val check_pk : string -> int
  val check_sk : string -> int
end

let shared_secret_key_size = 32
let keypair_coins_size = 64
let enc_coins_size = 32

let check_length what expected s =
  let actual = String.length s in
  if actual = expected then Ok ()
  else Error (Ml_kem.Invalid_length { what; expected; actual })
