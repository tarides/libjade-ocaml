# pqc-ocaml

Post-quantum cryptography for OCaml from existing verified implementations,
with every unproved component written down.

- `pqc`: the interface. `Pqc.Ml_kem.S` is the interface of the opam package
  [`mlkem`](https://github.com/thevilledev/ocaml-pq) for one ML-KEM parameter
  set, plus `backend` and `available`, so a backend can stand in wherever that
  interface is expected (for instance `hpke`'s ML-KEM functor).
- `pqc-libjade`: ML-KEM-512, -768 and -1024 (FIPS 203) on x86-64, from
  [libjade](https://github.com/formosa-crypto/formosa-libjade)'s assembly,
  whose functional correctness and memory safety are proved in EasyCrypt and
  whose constant-time behaviour is checked by `jasmin-ct`. The assembly is
  vendored unmodified from a pinned commit (`src/libjade/VENDOR.md`).

The design and the plan are in the document "Verified post-quantum bindings
for OCaml". [`REGISTER.md`](REGISTER.md) lists what the binding trusts and the
evidence for each entry.

This is not a FIPS 140 validated module.

## Status

Phase 1 of the plan, for ML-KEM on x86-64, is done: the binding, its test
evidence and the first trusted base register. Nothing in this repository is
proved yet. Still to come:

- a portable backend from [mlkem-native](https://github.com/pq-code-package/mlkem-native)
  and [mldsa-native](https://github.com/pq-code-package/mldsa-native), in the
  `pqc` package;
- ML-DSA (FIPS 204) from libjade and mldsa-native;
- a Rocq specification of FIPS 203 (`Spec.v`) and proofs of the stubs against it.

## Use

```ocaml
module K = Pqc_libjade.Mlkem768

let () =
  Mirage_crypto_rng_unix.use_default ();
  (* random n must return n cryptographically secure random bytes *)
  let random n = Mirage_crypto_rng.generate n in
  assert (K.available ());
  let dk, ek = K.generate ~random () in
  let c, k = K.encapsulate ~random ek in
  assert (
    K.shared_secret_to_octets k
    = K.shared_secret_to_octets (K.decapsulate dk c))
```

(`test/readme_example.ml` is this example, compiled and run by `dune runtest`.)

`pqc-libjade` needs x86-64 with AVX2, BMI1, BMI2 and POPCNT, and an operating
system that enables AVX state; `available ()` says whether it can run. It does
not run on MirageOS/Solo5, which does not enable AVX for its guests.

## Build and test

```
opam exec -- dune build
opam exec -- dune runtest            # known answers, API, comparison with mlkem,
                                     # OCaml 5 runtime, bytecode
opam exec -- dune build @memcheck    # the tests under Valgrind memcheck
opam exec -- dune build @ct          # constant-time check under Valgrind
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
