(* What Dsa needs from one parameter set: Raw_dsa44, Raw_dsa65, Raw_dsa87,
   named and shaped as libjade's C functions and size macros
   (vendor/src/include).

   The externals take outputs first, as the libjade functions do, and return
   libjade's int result (keygen returns nothing: its stub returns 0). Their
   preconditions, which Dsa establishes: every key,
   signature and randomness argument has the size given here (xi and rnd: 32
   bytes), the context holds at most 255 bytes, the signing key given to sign
   passes check_signing_key, and the machine passes Cpu.ok. *)

module type S = sig
  val name : string

  val eta : int
  (** The bound of the coefficients of s1 and s2. *)

  val k : int
  (** The number of polynomials of s2 (the rows of A). *)

  val l : int
  (** The number of polynomials of s1 (the columns of A). *)

  val verification_key_size : int
  val signing_key_size : int
  val signature_size : int

  val keygen : bytes -> bytes -> string -> int
  (** [keygen verification_key signing_key randomness] *)

  val sign : bytes -> string -> string -> string -> string -> int
  (** [sign signature signing_key context message randomness] *)

  val verify : string -> string -> string -> string -> int
  (** [verify verification_key context message signature] *)
end

let randomness_size = 32
let max_context_size = 255

let check_length what expected s =
  let actual = String.length s in
  if actual = expected then Ok ()
  else Error (Ml_dsa.Invalid_length { what; expected; actual })

let check_context context =
  let n = String.length context in
  if n <= max_context_size then Ok () else Error (Ml_dsa.Context_too_long n)

(* libjade's sign requires the coefficients of s1 and s2 to lie in
   [-eta, eta] (its header, and valid_s1_bytes / valid_s2_bytes in its
   EasyCrypt proof). The expanded private key of FIPS 204 (skEncode,
   Algorithm 24) is rho (32 bytes), K (32), tr (64), then s1 (l polynomials)
   and s2 (k polynomials), each coefficient c packed as eta - c in 3 bits for
   eta = 2 and 4 bits for eta = 4, least significant bit first: c is in range
   when that field is at most 2 eta. Keys from keygen always pass; this check
   is for the expanded keys that the known-answer tests give to
   Dsa.Encoded.sign. It branches on the key, which is acceptable there only. *)
let check_signing_key (module R : S) sk =
  let polys = R.l + R.k in
  let max = 2 * R.eta in
  let byte i = Char.code (String.unsafe_get sk i) in
  let ok =
    match R.eta with
    | 2 ->
        (* 256 fields of 3 bits: 32 groups of 3 bytes holding 8 fields. *)
        let rec go g =
          g >= polys * 32
          ||
          let o = 128 + (3 * g) in
          let x = byte o lor (byte (o + 1) lsl 8) lor (byte (o + 2) lsl 16) in
          let rec fields i =
            i >= 8 || ((x lsr (3 * i)) land 7 <= max && fields (i + 1))
          in
          fields 0 && go (g + 1)
        in
        go 0
    | 4 ->
        (* 256 fields of 4 bits: 128 bytes holding 2 fields. *)
        let rec go i =
          i >= polys * 128
          ||
          let b = byte (128 + i) in
          b land 15 <= max && b lsr 4 <= max && go (i + 1)
        in
        go 0
    | eta -> invalid_arg (Printf.sprintf "Raw_dsa: eta %d" eta)
  in
  if ok then Ok () else Error (Ml_dsa.Invalid_encoding "signing key")
