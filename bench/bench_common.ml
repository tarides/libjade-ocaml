(* A port of formosa-libjade's bench/bench.c; the comments name the parts of
   bench.c that each piece reproduces. *)

module type KEM = sig
  type seed
  type coins
  type keypair
  type dk
  type ek
  type encaps
  type ct
  type ss

  val seed : string -> seed

  val coins : string -> coins

  val keypair : seed -> keypair
  val encaps : ek -> coins -> encaps
  val decaps : dk -> ct -> ss

  val dk : keypair -> dk

  val ek : keypair -> ek
  val ct : encaps -> ct
  val ss : encaps -> ss
  val ek_octets : ek -> string
  val ct_octets : ct -> string
  val ss_octets : ss -> string
end

module type SIG = sig
  type seed
  type rnd
  type keygen
  type sk
  type pk
  type sign
  type sg

  val seed : string -> seed

  val rnd : string -> rnd

  val keygen : seed -> keygen
  val sign : sk -> string -> rnd -> sign
  val verify : pk -> string -> sg -> bool

  val sk : keygen -> sk

  val pk : keygen -> pk
  val sg : sign -> sg
  val pk_octets : pk -> string
  val sg_octets : sg -> string
end

type scheme = Kem of (module KEM) | Sig of (module SIG)

external rdtscp : unit -> (int[@untagged])
  = "bench_rdtscp_byte" "bench_rdtscp"
[@@noalloc]

(* fill: the LCG of the fixed inputs (coins, seed, rnd, msg, in that order). *)
let prng_state = ref 0x1234567L

let fill n =
  String.init n (fun _ ->
      prng_state :=
        Int64.(add (mul !prng_state 6364136223846793005L) 1442695040888963407L);
      Char.unsafe_chr
        (Int64.to_int (Int64.shift_right_logical !prng_state 33) land 0xff))

(* RND_SEED and next_rnd: the xorshift64 of the per-iteration inputs, which
   overwrites the first n bytes (a multiple of 8) of a buffer, little-endian
   as bench.c's memcpy on x86-64. *)
let rnd_seed = 0x9e3779b97f4a7c15L
let rnd_state = ref rnd_seed

let next_rnd buf n =
  let s = ref !rnd_state in
  let i = ref 0 in
  while !i < n do
    s := Int64.(logxor !s (shift_left !s 13));
    s := Int64.(logxor !s (shift_right_logical !s 7));
    s := Int64.(logxor !s (shift_left !s 17));
    Bytes.set_int64_le buf !i !s;
    i := !i + 8
  done;
  rnd_state := !s

(* BENCH: time [f] on [iters] inputs, each made by an untimed [setup], the
   xorshift restarting from RND_SEED; the median, and the last result for
   the operations that follow. The major heap is emptied first, so that a
   series does not pay for the garbage of the previous one. *)
let bench samples ~setup f =
  let iters = Array.length samples in
  rnd_state := rnd_seed;
  Gc.full_major ();
  let last = ref None in
  for i = 0 to iters - 1 do
    let x = setup () in
    let t0 = rdtscp () in
    let r = f x in
    let t1 = rdtscp () in
    samples.(i) <- t1 - t0;
    last := Some r
  done;
  Array.sort Int.compare samples;
  (samples.(iters / 2), Option.get !last)

(* warmup: spin to bring the core to its steady frequency before timing. *)
let warmup () =
  let x = ref 0 in
  for i = 0 to 300_000_000 - 1 do
    x := Sys.opaque_identity (!x + (i * i) + (!x lsr 1))
  done

let csv =
  match Sys.getenv_opt "BENCH_FORMAT" with Some "csv" -> true | _ -> false

(* report *)
let report ~backend scheme (o0, m0) (o1, m1) (o2, m2) =
  if csv then
    List.iter
      (fun (o, m) -> Printf.printf "%s,%s,%s,%d\n" scheme backend o m)
      [ (o0, m0); (o1, m1); (o2, m2) ]
  else
    Printf.printf "  %-22s %s=%-10d %s=%-10d %s=%-10d\n" backend o0 m0 o1 m1 o2
      m2

let digest ~backend scheme parts =
  if Sys.getenv_opt "BENCH_DIGEST" <> None then
    Printf.eprintf "%s,%s,digest,%s\n%!" scheme backend
      (Digest.to_hex (Digest.string (String.concat "" parts)))

let fail ~backend scheme what =
  Printf.eprintf "%s %s: %s\n%!" backend scheme what;
  exit 1

let run_kem ~backend scheme (module K : KEM) samples =
  let coins = Bytes.of_string (fill 64) in
  let _seed = fill 32 and _rnd = fill 32 and _msg = fill 64 in
  let m32 () = K.coins (Bytes.sub_string coins 0 32) in
  ignore (K.encaps (K.ek (K.keypair (K.seed (Bytes.to_string coins)))) (m32 ()));
  let m0, kp =
    bench samples
      ~setup:(fun () ->
        next_rnd coins 64;
        K.seed (Bytes.to_string coins))
      K.keypair
  in
  let dk = K.dk kp and ek = K.ek kp in
  let m1, _ =
    bench samples
      ~setup:(fun () ->
        next_rnd coins 32;
        m32 ())
      (fun m -> K.encaps ek m)
  in
  let last = ref None in
  let m2, ss' =
    bench samples
      ~setup:(fun () ->
        next_rnd coins 32;
        let e = K.encaps ek (m32 ()) in
        last := Some e;
        K.ct e)
      (fun ct -> K.decaps dk ct)
  in
  let e = Option.get !last in
  let ss = K.ss_octets (K.ss e) in
  if ss <> K.ss_octets ss' then
    fail ~backend scheme "decapsulation does not give the encapsulated secret";
  report ~backend scheme ("keypair", m0) ("encaps", m1) ("decaps", m2);
  digest ~backend scheme [ K.ek_octets ek; K.ct_octets (K.ct e); ss ]

let run_sig ~backend scheme (module S : SIG) samples =
  let _coins = fill 64 in
  let seed = Bytes.of_string (fill 32) in
  let rnd = Bytes.of_string (fill 32) in
  let msg = fill 64 in
  ignore
    (S.sign (S.sk (S.keygen (S.seed (Bytes.to_string seed)))) msg
       (S.rnd (Bytes.to_string rnd)));
  let m0, kp =
    bench samples
      ~setup:(fun () ->
        next_rnd seed 32;
        S.seed (Bytes.to_string seed))
      S.keygen
  in
  let sk = S.sk kp and pk = S.pk kp in
  let m1, _ =
    bench samples
      ~setup:(fun () ->
        next_rnd rnd 32;
        S.rnd (Bytes.to_string rnd))
      (fun r -> S.sign sk msg r)
  in
  let last = ref None in
  let m2, ok =
    bench samples
      ~setup:(fun () ->
        next_rnd rnd 32;
        let sg = S.sg (S.sign sk msg (S.rnd (Bytes.to_string rnd))) in
        last := Some sg;
        sg)
      (fun sg -> S.verify pk msg sg)
  in
  if not ok then fail ~backend scheme "the signature does not verify";
  report ~backend scheme ("keygen", m0) ("sign", m1) ("verify", m2);
  digest ~backend scheme [ S.pk_octets pk; S.sg_octets (Option.get !last) ]

let usage () =
  prerr_endline
    "usage: bench_<backend>.exe <scheme> | --schemes\n\
     schemes: ML-KEM-512 ML-KEM-768 ML-KEM-1024 ML-DSA-44 ML-DSA-65 ML-DSA-87";
  exit 2

let main ~backend schemes =
  match Sys.argv with
  | [| _; "--schemes" |] -> List.iter (fun (n, _) -> print_endline n) schemes
  | [| _; name |] -> (
      match List.assoc_opt name schemes with
      | None ->
          Printf.eprintf "%s has no scheme %s\n" backend name;
          exit 2
      | Some scheme ->
          let iters =
            match Sys.getenv_opt "BENCH_ITERS" with
            | None -> 10_000
            | Some s -> (
                match int_of_string_opt s with
                | Some n when n > 0 -> n
                | _ ->
                    Printf.eprintf "BENCH_ITERS=%s: not a positive integer\n" s;
                    exit 2)
          in
          let samples = Array.make iters 0 in
          warmup ();
          (match scheme with
          | Kem k -> run_kem ~backend name k samples
          | Sig s -> run_sig ~backend name s samples);
          flush stdout)
  | _ -> usage ()
