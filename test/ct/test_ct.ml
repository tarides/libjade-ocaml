(* Constant-time test, meant to run under Valgrind memcheck (dune build @ct).

   The secret inputs of libjade's encapsulation (m) and decapsulation (the
   K-PKE decryption key and z inside the decapsulation key) are marked
   undefined before each call, through the same OCaml API and compiled stubs
   that applications use. Memcheck then reports any branch or memory address
   that depends on them, inside libjade, the stubs or the OCaml wrapper.
   Results are marked defined again before they are compared.

   Key generation is not covered: libjade declassifies rho, which it derives
   from the secret seed, by design (see its header), so memcheck would report
   it. jasmin-ct is the evidence there, as recorded in REGISTER.md.

   With the argument "leak", the program also branches on a secret byte: the
   @ct alias checks that memcheck reports it, so a silent harness cannot pass
   for a clean one.

   With the argument "mldsa44", "mldsa65" or "mldsa87", the program signs
   with ML-DSA instead, with K, s1, s2 and rnd secret. libjade's signing loop
   declassifies values derived from them by design, so memcheck reports
   there: scripts/check-ct-mldsa.sh, not @ct, runs these and checks that every
   report is at one of those declassifications. *)

external secret : bytes -> int -> int -> unit = "pqc_ct_secret" [@@noalloc]
external public : string -> unit = "pqc_ct_public" [@@noalloc]

module type DERAND = Pqc_libjade.Ml_kem.DERAND

let sets : (int * (module DERAND)) list =
  [
    (512, (module Pqc_libjade_for_testing.Mlkem512));
    (768, (module Pqc_libjade_for_testing.Mlkem768));
    (1024, (module Pqc_libjade_for_testing.Mlkem1024));
  ]

let bytes_of n c = String.make n c
let get = function Ok v -> v | Error _ -> failwith "unexpected error"

(* A copy of [s] whose bytes [off, off + len) are secret, for each range. *)
let with_secrets s ranges =
  let b = Bytes.of_string s in
  List.iter (fun (off, len) -> secret b off len) ranges;
  Bytes.unsafe_to_string b

let check name expected actual =
  public actual;
  if expected <> actual then failwith (name ^ ": result differs")

let run k (module D : DERAND) =
  let { D.encapsulation_key = ek; expanded_decapsulation_key = dk } =
    get (D.keygen ~d:(bytes_of 32 'd') ~z:(bytes_of 32 'z'))
  in
  let m = bytes_of 32 'm' in
  let { D.shared_secret_key = ss; ciphertext = c } =
    get (D.encapsulate ~encapsulation_key:ek ~randomness:m)
  in
  (* Encapsulation: m is secret. *)
  let { D.shared_secret_key = ss'; ciphertext = c' } =
    get
      (D.encapsulate ~encapsulation_key:ek
         ~randomness:(with_secrets m [ (0, 32) ]))
  in
  check "ciphertext" c c';
  check "shared secret key" ss ss';
  (* Decapsulation: the K-PKE decryption key (the first 384 k bytes) and z
     (the last 32 bytes) are secret; ek and H(ek) between them are public. *)
  let secret_dk =
    with_secrets dk [ (0, 384 * k); (String.length dk - 32, 32) ]
  in
  check "decapsulation" ss
    (get (D.decapsulate ~expanded_decapsulation_key:secret_dk ~ciphertext:c));
  (* Implicit rejection: a ciphertext not made for this key. *)
  let bad = Bytes.of_string c in
  Bytes.set bad 0 (Char.chr (Char.code c.[0] lxor 1));
  let bad = Bytes.unsafe_to_string bad in
  let rejected =
    get (D.decapsulate ~expanded_decapsulation_key:dk ~ciphertext:bad)
  in
  check "implicit rejection" rejected
    (get (D.decapsulate ~expanded_decapsulation_key:secret_dk ~ciphertext:bad))

module type DSA = Pqc_libjade.Ml_dsa.DERAND

(* libjade's sign itself, unchecked, as Raw_dsa<n>.sign declares it inside
   pqc-libjade, where it is private: the branch on its result must
   be in this file (see run_dsa). Its arguments come from D.keygen and are
   well-formed. *)
external sign44 : bytes -> string -> string -> string -> string -> int
  = "pqc_libjade_mldsa44_sign"
[@@noalloc]

external sign65 : bytes -> string -> string -> string -> string -> int
  = "pqc_libjade_mldsa65_sign"
[@@noalloc]

external sign87 : bytes -> string -> string -> string -> string -> int
  = "pqc_libjade_mldsa87_sign"
[@@noalloc]

(* ML-DSA signing: K (bytes 32-63), s1 and s2 (from byte 128, l + k packed
   polynomials of [poly] bytes) and rnd are secret. rho and tr are public, and
   t0 is declassified by libjade (see its header). *)
let run_dsa ~poly ~polys ~raw_sign (module D : DSA) =
  let { D.expanded_private_key = sk; _ } =
    get (D.keygen ~xi:(bytes_of 32 'x'))
  in
  let rnd = bytes_of 32 'r' and message = "message" and context = "context" in
  let s =
    get (D.sign ~expanded_private_key:sk ~context ~message ~randomness:rnd)
  in
  let sk' = with_secrets sk [ (32, 32); (128, poly * polys) ] in
  let rnd' = with_secrets rnd [ (0, 32) ] in
  let out = Bytes.create D.signature_size in
  (* The one branch on a secret-derived value here: on sign's result, which
     libjade declassifies. The call and the test stay on one line, the only
     line of this file that scripts/check-ct-mldsa.sh allows. *)
  if raw_sign out sk' context message rnd' <> 0 (* ct: declassified *) then
    failwith "sign";
  check "signature" s (Bytes.unsafe_to_string out)

let () =
  (match Sys.argv with
  | [| _; "mldsa44" |] ->
      run_dsa ~poly:96 ~polys:8 ~raw_sign:sign44
        (module Pqc_libjade_for_testing.Mldsa44);
      print_endline "ML-DSA-44: signing ran";
      exit 0
  | [| _; "mldsa65" |] ->
      run_dsa ~poly:128 ~polys:11 ~raw_sign:sign65
        (module Pqc_libjade_for_testing.Mldsa65);
      print_endline "ML-DSA-65: signing ran";
      exit 0
  | [| _; "mldsa87" |] ->
      run_dsa ~poly:96 ~polys:15 ~raw_sign:sign87
        (module Pqc_libjade_for_testing.Mldsa87);
      print_endline "ML-DSA-87: signing ran";
      exit 0
  | _ -> ());
  List.iter
    (fun (n, d) ->
      run (match n with 512 -> 2 | 768 -> 3 | _ -> 4) d;
      Printf.printf "ML-KEM-%d: encapsulation and decapsulation ran\n%!" n)
    sets;
  if Array.length Sys.argv > 1 && Sys.argv.(1) = "leak" then begin
    let s = with_secrets "x" [ (0, 1) ] in
    if s.[0] = 'x' then print_endline "leaked a secret-dependent branch"
  end
