(* The two views (Libjade.Fips, Libjade.Native) and their deterministic
   counterparts (Libjade_for_testing.Fips and .Native) against each other: on
   the same seeds and randomness, every one gives the same bytes. Keys made
   through the FIPS view are passed to the native view's functions, which
   compiles only if the views share their types (Libjade.Types). The views are
   applied to a test generator whose answers each test sets, and which counts
   its calls: a failing generator, or one that gives the wrong length, must
   give Rng_failure, and a context that is too long must be refused before the
   generator is called. *)

let bytes = Alcotest.testable Ohex.pp String.equal
let get = Result.get_ok
let source : (int -> string option) ref = ref (fun _ -> None)
let calls = ref 0

module Test_rng = struct
  let generate n =
    incr calls;
    !source n
end

module Fips = Libjade.Fips.Make (Test_rng)
module Native = Libjade.Native.Make (Test_rng)

(* The generator gives [s], whatever it is asked for. *)
let giving s = source := fun _ -> Some s
let failing () = source := fun _ -> None

(* Not random: a reproducible byte stream. *)
let stream seed =
  let state = ref seed in
  fun n ->
    String.init n (fun _ ->
        state := (!state * 1103515245) + 12345;
        Char.chr ((!state lsr 16) land 0xff))

let kem (type ek dk ct k)
    (module F : Libjade.Fips.MLKEM
      with type encapsulation_key = ek
       and type decapsulation_key = dk
       and type ciphertext = ct
       and type shared_secret_key = k)
    (module N : Libjade.Native.MLKEM
      with type public_key = ek
       and type secret_key = dk
       and type ciphertext = ct
       and type shared_secret = k)
    (module FI : Libjade.Fips.MLKEM_DETERMINISTIC)
    (module ND : Libjade.Native.MLKEM_DETERMINISTIC) () =
  let gen = stream 7 in
  for _ = 1 to 20 do
    let seed = gen 64 and m = gen 32 in
    let d = String.sub seed 0 32 and z = String.sub seed 32 32 in
    (* Keys from the seed, through each view and each deterministic one. *)
    let dk = get (F.decapsulation_key_of_seed seed) in
    let ek = F.encapsulation_key_of_decapsulation_key dk in
    let ek_octets = F.encapsulation_key_to_octets ek in
    let dk_octets = F.decapsulation_key_to_octets dk in
    Alcotest.check bytes "native pk" ek_octets
      N.(public_key_to_octets (public_key_of_secret_key dk));
    Alcotest.check bytes "native sk" dk_octets (N.secret_key_to_octets dk);
    Alcotest.check bytes "native seed" seed (N.secret_key_to_seed dk);
    let fkp = get (FI.keygen_internal ~d ~z) in
    Alcotest.check bytes "keygen_internal ek" ek_octets fkp.encapsulation_key;
    Alcotest.check bytes "keygen_internal dk" dk_octets fkp.decapsulation_key;
    let nkp = get (ND.keypair_derand ~coins:seed) in
    Alcotest.check bytes "keypair_derand pk" ek_octets nkp.public_key;
    Alcotest.check bytes "keypair_derand sk" dk_octets nkp.secret_key;
    (* Key generation from the same randomness. *)
    giving seed;
    let ek', _ = get (F.keygen ()) in
    Alcotest.check bytes "FIPS keygen" ek_octets
      (F.encapsulation_key_to_octets ek');
    let pk', _ = get (N.keypair ()) in
    Alcotest.check bytes "native keypair" ek_octets
      (N.public_key_to_octets pk');
    (* Encapsulation and decapsulation, in each view's order. *)
    giving m;
    let k, c = get (F.encaps ek) in
    let k_octets = F.shared_secret_key_to_octets k in
    let c_octets = F.ciphertext_to_octets c in
    let nct, nss = get (N.enc ek) in
    Alcotest.check bytes "native ct" c_octets (N.ciphertext_to_octets nct);
    Alcotest.check bytes "native ss" k_octets (N.shared_secret_to_octets nss);
    Alcotest.check bytes "FIPS decaps" k_octets
      (F.shared_secret_key_to_octets (F.decaps dk c));
    Alcotest.check bytes "native dec" k_octets
      (N.shared_secret_to_octets (N.dec c dk));
    let fe = get (FI.encaps_internal ~encapsulation_key:ek_octets ~m) in
    Alcotest.check bytes "encaps_internal K" k_octets fe.shared_secret_key;
    Alcotest.check bytes "encaps_internal c" c_octets fe.ciphertext;
    let ne = get (ND.enc_derand ~public_key:ek_octets ~coins:m) in
    Alcotest.check bytes "enc_derand ct" c_octets ne.ciphertext;
    Alcotest.check bytes "enc_derand ss" k_octets ne.shared_secret;
    Alcotest.check bytes "decaps_internal" k_octets
      (get
         (FI.decaps_internal ~decapsulation_key:dk_octets
            ~ciphertext:c_octets));
    Alcotest.check bytes "derand dec" k_octets
      (get (ND.dec ~ciphertext:c_octets ~secret_key:dk_octets));
    Alcotest.(check bool) "check_pk" true (ND.check_pk ek_octets);
    Alcotest.(check bool) "check_sk" true (ND.check_sk dk_octets);
    Alcotest.(check bool)
      "check_encapsulation_key" true
      (FI.check_encapsulation_key ek_octets);
    Alcotest.(check bool)
      "check_decapsulation_key" true
      (FI.check_decapsulation_key dk_octets)
  done;
  let rng_failure what = function
    | Error Libjade.Ml_kem.Rng_failure -> ()
    | _ -> Alcotest.failf "%s: no Rng_failure" what
  in
  let dk = get (F.decapsulation_key_of_seed (String.make 64 's')) in
  let ek = F.encapsulation_key_of_decapsulation_key dk in
  failing ();
  rng_failure "FIPS keygen" (F.keygen ());
  rng_failure "FIPS encaps" (F.encaps ek);
  rng_failure "native keypair" (N.keypair ());
  rng_failure "native enc" (N.enc ek);
  giving (String.make 31 'm');
  rng_failure "FIPS encaps, 31 bytes" (F.encaps ek);
  rng_failure "native enc, 31 bytes" (N.enc ek);
  match ND.keypair_derand ~coins:(String.make 63 'c') with
  | Error
      (Libjade.Ml_kem.Invalid_length
         { what = "coins"; expected = 64; actual = 63 }) ->
      ()
  | _ -> Alcotest.fail "keypair_derand accepted 63 bytes of coins"

let dsa (type pk sk sg)
    (module F : Libjade.Fips.MLDSA
      with type public_key = pk
       and type private_key = sk
       and type signature = sg)
    (module N : Libjade.Native.MLDSA
      with type public_key = pk
       and type secret_key = sk
       and type signature = sg)
    (module FI : Libjade.Fips.MLDSA_DETERMINISTIC)
    (module ND : Libjade.Native.MLDSA_DETERMINISTIC) () =
  let gen = stream 11 in
  for _ = 1 to 5 do
    let xi = gen 32 and rnd = gen 32 and message = gen 50 in
    let context = gen 9 in
    let sk = get (F.private_key_of_seed xi) in
    let pk = F.public_key_of_private_key sk in
    let pk_octets = F.public_key_to_octets pk in
    let sk_octets = F.private_key_to_octets sk in
    Alcotest.check bytes "native pk" pk_octets
      N.(public_key_to_octets (public_key_of_secret_key sk));
    Alcotest.check bytes "native sk" sk_octets (N.secret_key_to_octets sk);
    giving xi;
    let fpk, _ = get (F.keygen ()) in
    Alcotest.check bytes "FIPS keygen" pk_octets (F.public_key_to_octets fpk);
    let npk, _ = get (N.keypair ()) in
    Alcotest.check bytes "native keypair" pk_octets
      (N.public_key_to_octets npk);
    giving rnd;
    let s = get (F.sign ~context sk ~message) in
    let s_octets = F.signature_to_octets s in
    Alcotest.check bytes "native signature" s_octets
      (N.signature_to_octets (get (N.signature ~context ~message sk)));
    Alcotest.(check bool) "FIPS verify" true (F.verify ~context pk ~message s);
    Alcotest.(check bool)
      "native verify" true
      (N.verify ~context s ~message pk);
    Alcotest.(check bool)
      "native verify, other context" false
      (N.verify ~context:"other" s ~message pk);
    let fkp = get (FI.keygen_internal ~xi) in
    Alcotest.check bytes "keygen_internal pk" pk_octets fkp.public_key;
    Alcotest.check bytes "keygen_internal sk" sk_octets fkp.private_key;
    let nkp = get (ND.keypair_internal ~seed:xi) in
    Alcotest.check bytes "keypair_internal pk" pk_octets nkp.public_key;
    Alcotest.check bytes "keypair_internal sk" sk_octets nkp.secret_key;
    Alcotest.check bytes "FIPS internal sign" s_octets
      (get (FI.sign ~private_key:sk_octets ~message ~context ~rnd));
    Alcotest.check bytes "native derand signature" s_octets
      (get (ND.signature ~message ~context ~rnd ~secret_key:sk_octets));
    Alcotest.(check bool)
      "FIPS internal verify" true
      (FI.verify ~public_key:pk_octets ~message ~signature:s_octets ~context);
    Alcotest.(check bool)
      "native derand verify" true
      (ND.verify ~signature:s_octets ~message ~context ~public_key:pk_octets);
    (* sign_deterministic is signing with a zero rnd. *)
    Alcotest.check bytes "sign_deterministic"
      (get
         (FI.sign ~private_key:sk_octets ~message ~context
            ~rnd:(String.make 32 '\000')))
      (F.signature_to_octets (get (F.sign_deterministic ~context sk ~message)))
  done;
  let rng_failure what = function
    | Error Libjade.Ml_dsa.Rng_failure -> ()
    | _ -> Alcotest.failf "%s: no Rng_failure" what
  in
  let sk = get (F.private_key_of_seed (String.make 32 'x')) in
  let message = "message" in
  failing ();
  rng_failure "FIPS keygen" (F.keygen ());
  rng_failure "FIPS sign" (F.sign sk ~message);
  rng_failure "native keypair" (N.keypair ());
  rng_failure "native signature" (N.signature ~message sk);
  giving (String.make 31 'r');
  rng_failure "FIPS sign, 31 bytes" (F.sign sk ~message);
  (* A context too long is refused before the generator is called. *)
  let long = String.make 256 'c' in
  let before = !calls in
  (match
     (F.sign ~context:long sk ~message, N.signature ~context:long ~message sk)
   with
  | ( Error (Libjade.Ml_dsa.Context_too_long 256),
      Error (Libjade.Ml_dsa.Context_too_long 256) ) ->
      ()
  | _ -> Alcotest.fail "a context of 256 bytes was not refused");
  Alcotest.(check int) "no draw for a context too long" before !calls

let () =
  let module T = Libjade_for_testing in
  Alcotest.run "libjade views"
    [
      ( "ML-KEM",
        [
          Alcotest.test_case "ML-KEM-512" `Quick
            (kem
               (module Fips.Mlkem512)
               (module Native.Mlkem512)
               (module T.Fips.Mlkem512)
               (module T.Native.Mlkem512));
          Alcotest.test_case "ML-KEM-768" `Quick
            (kem
               (module Fips.Mlkem768)
               (module Native.Mlkem768)
               (module T.Fips.Mlkem768)
               (module T.Native.Mlkem768));
          Alcotest.test_case "ML-KEM-1024" `Quick
            (kem
               (module Fips.Mlkem1024)
               (module Native.Mlkem1024)
               (module T.Fips.Mlkem1024)
               (module T.Native.Mlkem1024));
        ] );
      ( "ML-DSA",
        [
          Alcotest.test_case "ML-DSA-44" `Quick
            (dsa
               (module Fips.Mldsa44)
               (module Native.Mldsa44)
               (module T.Fips.Mldsa44)
               (module T.Native.Mldsa44));
          Alcotest.test_case "ML-DSA-65" `Quick
            (dsa
               (module Fips.Mldsa65)
               (module Native.Mldsa65)
               (module T.Fips.Mldsa65)
               (module T.Native.Mldsa65));
          Alcotest.test_case "ML-DSA-87" `Quick
            (dsa
               (module Fips.Mldsa87)
               (module Native.Mldsa87)
               (module T.Fips.Mldsa87)
               (module T.Native.Mldsa87));
        ] );
    ]
