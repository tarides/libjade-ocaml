# libjade-ocaml

OCaml bindings to [libjade](https://github.com/formosa-crypto/formosa-libjade),
Formosa Crypto's verified post-quantum cryptography for x86-64, with every
unproved component written down.

`pqc-libjade` provides ML-KEM-512, -768 and -1024 (FIPS 203) and ML-DSA-44,
-65 and -87 (FIPS 204) from libjade's assembly, whose functional correctness
and memory safety are proved in EasyCrypt and whose constant-time behaviour is
checked by `jasmin-ct`. The assembly is vendored unmodified from a pinned
commit (`src/libjade/VENDOR.md`).

- Each ML-KEM module has type `Pqc_libjade.Ml_kem.S`: the interface of the
  opam package [`mlkem`](https://github.com/thevilledev/ocaml-pq), plus
  `backend` and `available`, so it can stand in wherever that interface is
  expected (for instance `hpke`'s ML-KEM functor).
- Each ML-DSA module has type `Pqc_libjade.Ml_dsa.S`: the interface of the
  opam package `mldsa` with the key names of FIPS 204 (`private_key`,
  `public_key`), private keys made only from their 32-byte seed, and pure
  ML-DSA only (no HashML-DSA, no external mu); the module's documentation
  lists the differences.

The design and the plan are in the document "Verified post-quantum bindings
for OCaml". [`REGISTER.md`](REGISTER.md) lists what the binding trusts and the
evidence for each entry.

This is not a FIPS 140 validated module.

## Status

ML-KEM and ML-DSA are bound, with their test evidence and the trusted base
register. Nothing in this repository is proved yet. Still to come:

- SLH-DSA (FIPS 205), once libjade merges it;
- a Rocq specification of FIPS 203 (`Spec.v`) and proofs of the stubs against it.

The package name, `pqc-libjade`, is provisional.

## Use

```ocaml
let () =
  Mirage_crypto_rng_unix.use_default ();
  (* random n must return n cryptographically secure random bytes *)
  let random n = Mirage_crypto_rng.generate n in
  let module K = Pqc_libjade.Mlkem768 in
  assert (K.available ());
  let dk, ek = K.generate ~random () in
  let c, k = K.encapsulate ~random ek in
  assert (
    K.shared_secret_to_octets k
    = K.shared_secret_to_octets (K.decapsulate dk c));
  let module S = Pqc_libjade.Mldsa65 in
  let sk, pk = S.generate ~random () in
  let message = "hello" and context = "example" in
  match S.sign ~context ~random sk ~message with
  | Ok signature -> assert (S.verify ~context pk ~message signature)
  | Error e -> failwith (Format.asprintf "%a" S.pp_error e)
```

(`test/readme_example.ml` is this example, compiled and run by `dune runtest`.)

`pqc-libjade` needs x86-64 with AVX2, BMI1, BMI2 and POPCNT, and an operating
system that enables AVX state; `available ()` says whether it can run. It does
not run on MirageOS/Solo5, which does not enable AVX for its guests.

libjade's ML-DSA uses large stack frames: about 170 KB to sign with ML-DSA-87.
Sign on a thread whose stack is larger than that (glibc's default is 8 MB,
musl's only 128 KB).

## Build and test

```
opam exec -- dune build
opam exec -- dune runtest            # known answers, API, comparison with mlkem
                                     # and mldsa, OCaml 5 runtime, bytecode
opam exec -- dune build @memcheck    # the tests under Valgrind memcheck
opam exec -- dune build @ct          # ML-KEM constant-time check under Valgrind
opam exec -- scripts/check-ct-mldsa.sh
                                     # ML-DSA signing: constant time up to
                                     # libjade's declassifications
scripts/check-provenance.sh          # vendored files = the pinned libjade commit
opam exec -- scripts/check-provenance.sh --rebuild
                                     # also recompile them with jasminc 2026.09.0
scripts/fetch-vectors.sh --check     # test vectors = their recorded hashes
```

## Licence

ISC for this repository's own code (`LICENSE`): the licence of mirage-crypto,
awa-ssh and ocaml-pq, and compatible with the BSD-2-Clause of `tls` and `x509`.
The vendored libjade files are CC0-1.0 OR Apache-2.0
(`src/libjade/vendor/LICENSE`). The test vectors keep their own licences: NIST
ACVP, public domain; C2SP CCTV, CC0-1.0; Wycheproof, Apache-2.0
(`test/vectors/wycheproof/LICENSE`).
