(* The behaviour of the FIPS view of ML-KEM beyond the known answers: round
   trips, input checks, failing and misbehaving generators, implicit
   rejection, and conformance, through the adapter of README.md, to the
   ML-KEM interface that hpke consumes. *)

module type S = Libjade.Fips.MLKEM

(* hpke's MLKEM module type, copied from ocaml-hpke (lib/hpke.ml, ISC licence,
   (c) its contributors), so that drifting from it fails to compile. *)
module type HPKE_MLKEM = sig
  (* Only its shape matters here, not uses of its values. *)
  [@@@warning "-unused-value-declaration"]

  type error

  val pp_error : Format.formatter -> error -> unit

  type encapsulation_key
  type decapsulation_key
  type ciphertext
  type shared_secret

  val decapsulation_key_of_seed : string -> (decapsulation_key, error) result

  val encapsulation_key_of_decapsulation_key :
    decapsulation_key -> encapsulation_key

  val encapsulation_key_of_octets : string -> (encapsulation_key, error) result
  val encapsulation_key_to_octets : encapsulation_key -> string
  val ciphertext_of_octets : string -> (ciphertext, error) result
  val ciphertext_to_octets : ciphertext -> string
  val shared_secret_to_octets : shared_secret -> string

  val encapsulate :
    random:(int -> string) -> encapsulation_key -> ciphertext * shared_secret

  val decapsulate : decapsulation_key -> ciphertext -> shared_secret
end

(* The adapter of README.md: mlkem's names and output order, which hpke
   expects, and the randomness of each call, which hpke passes, from the FIPS
   view: the view is applied, for each encapsulation, to a generator made from
   that call's [random]. Its types do not depend on the generator, so keys
   made by one application serve in another. *)
module Mlkem768_for_hpke = struct
  module F = Libjade.Fips.Make (struct
    let generate _ = None
  end)

  include F.Mlkem768

  type shared_secret = shared_secret_key

  let shared_secret_to_octets = shared_secret_key_to_octets

  let encapsulate ~random ek =
    let module G = Libjade.Fips.Make (struct
      let generate n = Some (random n)
    end) in
    match G.Mlkem768.encaps ek with
    | Ok (k, c) -> (c, k)
    | Error e -> invalid_arg (Format.asprintf "%a" pp_error e)

  let decapsulate = decaps
end

(* Applied as hpke applies its Mlkem_kem functor. *)
module Hpke_accepts (_ : HPKE_MLKEM) = struct end
module _ = Hpke_accepts (Mlkem768_for_hpke)

(* The views draw from this generator, whose answers each test sets. *)
let source : (int -> string option) ref = ref (fun _ -> None)

module Fips = Libjade.Fips.Make (struct
  let generate n = !source n
end)

let sets : (int * (module S)) list =
  [
    (512, (module Fips.Mlkem512));
    (768, (module Fips.Mlkem768));
    (1024, (module Fips.Mlkem1024));
  ]

(* Not random: a reproducible byte stream, enough to drive the API. *)
let stream seed =
  let state = ref seed in
  fun n ->
    Some
      (String.init n (fun _ ->
           state := (!state * 1103515245) + 12345;
           Char.chr ((!state lsr 16) land 0xff)))

let error = Alcotest.testable Libjade.Ml_kem.pp_error ( = )
let bytes = Alcotest.testable Ohex.pp String.equal
let get = Result.get_ok

let for_all f () =
  List.iter
    (fun (n, m) ->
      try f n m
      with e ->
        Printf.eprintf "ML-KEM-%d\n%!" n;
        raise e)
    sets

let available _ (module K : S) =
  Alcotest.(check bool) "available on this machine" true (K.available ())

let round_trip _ (module K : S) =
  source := stream 1;
  for _ = 1 to 20 do
    let ek, dk = get (K.keygen ()) in
    let ek' =
      get (K.encapsulation_key_of_octets (K.encapsulation_key_to_octets ek))
    in
    let k, c = get (K.encaps ek') in
    let c' = get (K.ciphertext_of_octets (K.ciphertext_to_octets c)) in
    Alcotest.check bytes "shared secret key"
      (K.shared_secret_key_to_octets k)
      (K.shared_secret_key_to_octets (K.decaps dk c'));
    let dk' =
      get (K.decapsulation_key_of_seed (K.decapsulation_key_to_seed dk))
    in
    Alcotest.check bytes "same key from its seed"
      (K.encapsulation_key_to_octets ek)
      K.(encapsulation_key_to_octets (encapsulation_key_of_decapsulation_key dk'))
  done

let sizes _ (module K : S) =
  source := stream 2;
  let ek, dk = get (K.keygen ()) in
  let k, c = get (K.encaps ek) in
  Alcotest.(check int) "seed" 64 (String.length (K.decapsulation_key_to_seed dk));
  Alcotest.(check int)
    "encapsulation key" K.encapsulation_key_size
    (String.length (K.encapsulation_key_to_octets ek));
  Alcotest.(check int)
    "decapsulation key" K.decapsulation_key_size
    (String.length (K.decapsulation_key_to_octets dk));
  Alcotest.(check int)
    "ciphertext" K.ciphertext_size
    (String.length (K.ciphertext_to_octets c));
  Alcotest.(check int)
    "shared secret key" 32
    (String.length (K.shared_secret_key_to_octets k))

let lengths _ (module K : S) =
  let expect what expected actual r =
    match r with
    | Ok _ -> Alcotest.failf "%s of %d bytes accepted" what actual
    | Error e ->
        Alcotest.check error what
          (Libjade.Ml_kem.Invalid_length { what; expected; actual })
          e
  in
  List.iter
    (fun d ->
      let n = K.seed_size + d in
      expect "decapsulation key seed" K.seed_size n
        (K.decapsulation_key_of_seed (String.make n 'a'));
      let n = K.encapsulation_key_size + d in
      expect "encapsulation key" K.encapsulation_key_size n
        (K.encapsulation_key_of_octets (String.make n '\000'));
      let n = K.ciphertext_size + d in
      expect "ciphertext" K.ciphertext_size n
        (K.ciphertext_of_octets (String.make n '\000')))
    [ -1; 1; -K.seed_size ]

(* A failing generator, or one that gives the wrong length, is FIPS's ⊥. *)
let bad_generator _ (module K : S) =
  source := stream 4;
  let ek, _ = get (K.keygen ()) in
  let rng_failure what = function
    | Error Libjade.Ml_kem.Rbg_failure -> ()
    | _ -> Alcotest.failf "%s: no Rbg_failure" what
  in
  List.iter
    (fun (name, gen) ->
      source := gen;
      rng_failure ("keygen, " ^ name) (K.keygen ());
      rng_failure ("encaps, " ^ name) (K.encaps ek))
    [
      ("failing", fun _ -> None);
      ("short", fun n -> Some (String.make (n - 1) 'x'));
      ("long", fun n -> Some (String.make (n + 1) 'x'));
    ]

let implicit_rejection _ (module K : S) =
  source := stream 5;
  let ek, dk = get (K.keygen ()) in
  let k, c = get (K.encaps ek) in
  let raw = Bytes.of_string (K.ciphertext_to_octets c) in
  Bytes.set raw 0 (Char.chr (Char.code (Bytes.get raw 0) lxor 1));
  let c' = get (K.ciphertext_of_octets (Bytes.to_string raw)) in
  let k1 = K.shared_secret_key_to_octets (K.decaps dk c') in
  let k2 = K.shared_secret_key_to_octets (K.decaps dk c') in
  Alcotest.(check bool) "differs" false (k1 = K.shared_secret_key_to_octets k);
  Alcotest.check bytes "deterministic" k1 k2

let backend_names () =
  let names = List.map (fun (_, (module K : S)) -> K.backend) sets in
  Alcotest.(check (list string))
    "backends"
    [
      "libjade mlkem512 amd64 avx2 sct";
      "libjade mlkem768 amd64 avx2 sct";
      "libjade mlkem1024 amd64 avx2 sct";
    ]
    names

let internal_lengths () =
  let module D = Libjade_for_testing.Fips.Mlkem768 in
  match D.keygen_internal ~d:(String.make 31 'a') ~z:(String.make 32 'a') with
  | Error
      (Libjade.Ml_kem.Invalid_length
         { what = "d"; expected = 32; actual = 31 }) ->
      ()
  | _ -> Alcotest.fail "short d accepted"

(* The adapter gives what hpke expects: (c, K), with K the key decapsulation
   recovers. *)
let hpke_adapter () =
  let module H = Mlkem768_for_hpke in
  let random n = Option.get (stream 6 n) in
  let dk = get (H.decapsulation_key_of_seed (random 64)) in
  let ek = H.encapsulation_key_of_decapsulation_key dk in
  let c, k = H.encapsulate ~random ek in
  Alcotest.check bytes "K"
    (H.shared_secret_to_octets k)
    (H.shared_secret_to_octets (H.decapsulate dk c))

let () =
  let tc name f = Alcotest.test_case name `Quick (for_all f) in
  Alcotest.run "libjade api"
    [
      ( "api",
        [
          tc "available" available;
          tc "round trip" round_trip;
          tc "sizes" sizes;
          tc "lengths" lengths;
          tc "bad generator" bad_generator;
          tc "implicit rejection" implicit_rejection;
          Alcotest.test_case "backend names" `Quick backend_names;
          Alcotest.test_case "internal lengths" `Quick internal_lengths;
          Alcotest.test_case "hpke adapter" `Quick hpke_adapter;
        ] );
    ]
