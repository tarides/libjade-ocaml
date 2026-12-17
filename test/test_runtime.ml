(* libjade under the OCaml 5 runtime: inside an effect handler, where OCaml
   code runs on a small fiber stack while libjade needs up to 25 KB of C stack
   for ML-KEM-1024 and 170 KB for signing with ML-DSA-87, and from several
   domains at once. Results must equal those of plain sequential calls. *)

module K = Pqc_libjade.Mlkem1024
module D = Pqc_libjade.Mldsa87

let seed i = String.init 64 (fun j -> Char.chr (((i * 7) + j) land 0xff))
let coins i = String.init 32 (fun j -> Char.chr (((i * 13) + j) land 0xff))
let fixed s _ = s

let run_kem i =
  let dk = Result.get_ok (K.decapsulation_key_of_seed (seed i)) in
  let ek = K.encapsulation_key_of_decapsulation_key dk in
  let k, c = K.encapsulate ~random:(fixed (coins i)) ek in
  let k' = K.decapsulate dk c in
  ( K.encapsulation_key_to_octets ek,
    K.ciphertext_to_octets c,
    K.shared_secret_key_to_octets k,
    K.shared_secret_key_to_octets k' )

let run_dsa i =
  let sk = Result.get_ok (D.private_key_of_seed (String.sub (seed i) 0 32)) in
  let pk = D.public_key_of_private_key sk in
  let message = seed (i + 1) in
  let s = Result.get_ok (D.sign ~random:(fixed (coins i)) sk ~message) in
  (D.public_key_to_octets pk, D.signature_to_octets s, D.verify pk ~message s)

let run i = (run_kem i, run_dsa i)

let n = 64
let expected = Array.init n run

type _ Effect.t += Yield : unit Effect.t

let in_fiber () =
  let open Effect.Deep in
  let results = Array.make n expected.(0) in
  match_with
    (fun () ->
      for i = 0 to n - 1 do
        Effect.perform Yield;
        results.(i) <- run i
      done)
    ()
    {
      retc = (fun () -> ());
      exnc = raise;
      effc =
        (fun (type a) (e : a Effect.t) ->
          match e with
          | Yield -> Some (fun (k : (a, unit) continuation) -> continue k ())
          | _ -> None);
    };
  Array.iteri
    (fun i r -> Alcotest.(check bool) "same result in a fiber" true (r = expected.(i)))
    results

let in_domains () =
  let domains =
    List.init 4 (fun _ -> Domain.spawn (fun () -> Array.init n run))
  in
  List.iter
    (fun d ->
      let results = Domain.join d in
      Array.iteri
        (fun i r ->
          Alcotest.(check bool) "same result in a domain" true (r = expected.(i)))
        results)
    domains

let () =
  Alcotest.run "pqc-libjade runtime"
    [
      ( "ocaml 5",
        [
          Alcotest.test_case "effect handler" `Quick in_fiber;
          Alcotest.test_case "domains" `Quick in_domains;
        ] );
    ]
