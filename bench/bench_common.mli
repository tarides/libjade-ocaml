(** libjade's benchmark method, for OCaml libraries.

    A port of [bench/bench.c] from formosa-libjade (at the commit in
    [src/libjade/VENDOR.commit]): one process runs one scheme of one backend;
    each operation runs [BENCH_ITERS] times (default 10,000), each time on
    fresh inputs made untimed beforehand, and its median [rdtscp] count is
    reported. The inputs are those of [bench.c], byte for byte: the same
    generators, seeds and order, so that every backend, in OCaml or in C,
    runs on the same keys, messages and randomness, and ML-DSA's signing
    loop goes round the same number of times. [BENCH_FORMAT=csv] prints
    [scheme,backend,operation,median_cycles] lines, as [bench.c] does. *)

(** One ML-KEM parameter set, as the library under test exposes it. Only
    [keypair], [encaps] and [decaps] are timed, and each should be one call
    of the library: unwrapping or reordering results belongs in the
    accessors ([dk], [ek], [ct], [ss]), and making inputs in [seed] and
    [coins], all of which run untimed. *)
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
  (** The 64-byte seed d || z. *)

  val coins : string -> coins
  (** The 32-byte m of encapsulation. *)

  val keypair : seed -> keypair
  val encaps : ek -> coins -> encaps
  val decaps : dk -> ct -> ss

  val dk : keypair -> dk
  (** Raises if [keypair] failed; likewise [ek], [ct] and [ss]. *)

  val ek : keypair -> ek
  val ct : encaps -> ct
  val ss : encaps -> ss
  val ek_octets : ek -> string
  val ct_octets : ct -> string
  val ss_octets : ss -> string
end

(** One ML-DSA parameter set, timed in [keygen], [sign] and [verify] as
    {!KEM} is. The context is empty and the message is 64 bytes, as in
    [bench.c]. *)
module type SIG = sig
  type seed
  type rnd
  type keygen
  type sk
  type pk
  type sign
  type sg

  val seed : string -> seed
  (** The 32-byte seed xi. *)

  val rnd : string -> rnd
  (** The 32-byte rnd of hedged signing. *)

  val keygen : seed -> keygen
  val sign : sk -> string -> rnd -> sign
  val verify : pk -> string -> sg -> bool

  val sk : keygen -> sk
  (** Raises if [keygen] failed; likewise [pk] and [sg]. *)

  val pk : keygen -> pk
  val sg : sign -> sg
  val pk_octets : pk -> string
  val sg_octets : sg -> string
end

type scheme = Kem of (module KEM) | Sig of (module SIG)

val main : backend:string -> (string * scheme) list -> unit
(** [main ~backend schemes] runs the scheme named by the command line, one of
    ["ML-KEM-512"], ["ML-KEM-768"], ["ML-KEM-1024"], ["ML-DSA-44"],
    ["ML-DSA-65"], ["ML-DSA-87"], and exits with 2 if [schemes] does not
    have it. [--schemes] lists [schemes] instead. With [BENCH_DIGEST] set, it
    also prints to standard error the MD5 of the last outputs (ek, ciphertext
    and shared secret; public key and signature), which must be the same
    for every backend. It exits with 1 if decapsulation does not give
    encapsulation's secret or a signature does not verify. *)
