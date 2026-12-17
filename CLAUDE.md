# CLAUDE.md

Guidance for working in this repository.

## What this is

`pqc-ocaml` (this directory will be renamed to that): post-quantum cryptography
for OCaml by binding existing verified implementations, held to one standard: an
explicitly documented trusted base. The design and its phases are in the
Claude Docs document "Verified post-quantum bindings for OCaml"
(https://claude.ai/artifact/BdHmWJ2GN2TUXuucjWYcTo); read it before design work.

Two opam packages, one repository:

- `pqc` (`src/pqc/`): the interface only. `Pqc.Ml_kem.S` is, member for member,
  the interface of ocaml-pq's opam package `mlkem` (`Mlkem.Mlkem768`), plus
  `backend` and `available`. `Pqc.Ml_kem.DERAND` holds the deterministic,
  expanded-key entry points for known-answer tests and future proofs.
  Later phases add the portable mlkem-native/mldsa-native backend here.
- `pqc-libjade` (`src/libjade/`, x86-64 only): libjade's ML-KEM-512/768/1024
  `avx2`/`sct` assembly behind `Pqc.Ml_kem.S`. Libraries:
  - `pqc-libjade.internal` (`raw*.ml`, `cpu.ml`, `kem.ml`, `derand.ml`, the C
    stubs and the assembly): not an interface of its own;
  - `pqc-libjade` (`Pqc_libjade.Mlkem512/768/1024`);
  - `pqc-libjade.for_testing` (`Pqc_libjade_for_testing.*`, `DERAND`).

## Build and test

Always through `opam exec --`, from the repository root:

```
opam exec -- dune build
opam exec -- dune runtest             # vectors, API, mlkem comparison, OCaml 5, bytecode
opam exec -- dune build @memcheck     # Valgrind memcheck over the vector and API tests
opam exec -- dune build @ct           # constant-time check under Valgrind
scripts/check-provenance.sh           # vendored files = pinned libjade commit
opam exec -- scripts/check-provenance.sh --rebuild   # + recompile with jasminc 2026.09.0
scripts/fetch-vectors.sh --check      # test vectors = recorded SHA-256
opam lint pqc.opam pqc-libjade.opam
```

The `*.opam` files are generated from `dune-project`; edit that (and
`pqc-libjade.opam.template` for `available`), never the `.opam` files.
Test dependencies: alcotest, yojson, ohex, mirage-crypto-rng, mlkem; the
`@memcheck`/`@ct` aliases need Valgrind; `--rebuild` needs `jasmin` 2026.09.0.

## Rules

- **The trusted base register is part of every change.** Anything a change
  makes the code rely on without proof (a new stub, a new assumption, a test
  left out, an oracle added or dropped) gets an entry or an update in
  `REGISTER.md`: why it is trusted, the evidence, a blank reviewer.
- **Never edit `src/libjade/vendor/`.** Change the pinned commit with
  `scripts/vendor-libjade.sh <commit>` (files listed in
  `scripts/libjade-files.sh`), then run the provenance check with `--rebuild`.
- **Test vectors come only from external oracles at pinned revisions**, via
  `scripts/fetch-vectors.sh` (revisions in the script, hashes in
  `test/vectors/SHA256SUMS`). Never hand-edit `test/vectors/`. Vectors written
  for the FIPS 203 draft (CCTV `unluckysample`, CCTV accumulated hashes) fail
  on the final standard and stay out.
- **Stub discipline.** Every external is `[@@noalloc]`: it takes immutable
  `string` inputs and `bytes` outputs freshly allocated in OCaml, never
  allocates, raises or calls back, and returns libjade's int. Every length is
  checked in OCaml before the call, and every function that runs libjade calls
  `Cpu.guard` first.
- **Keep the public interface aligned with `mlkem`.** `test/test_api.ml`
  applies a copy of `hpke`'s `MLKEM` module type to each module, and
  `test/test_differential.ml` compares results with `mlkem` byte for byte;
  both must keep passing. Additions beyond `mlkem`'s interface need a reason.
- `pqc` must keep building on OCaml 4.14 (CI tests 4.14 and 5); OCaml 5-only
  tests go behind `build_if (>= %{ocaml_version} 5.0)`: in a `test` stanza,
  `enabled_if` only skips the run, and the executable is still compiled.
- `test_runtime.exe` stays out of `@memcheck`: Valgrind does not model OCaml 5
  fiber stacks. `@ct` keeps its control run, which must report a deliberate leak.

## Facts that shape the design

- The vendored assembly uses AVX2, BMI1 (`andn`), BMI2 (`rorx`) and POPCNT;
  `Cpu.ok` checks all of them plus OS-enabled AVX state (XCR0).
- Solo5 never enables AVX for its guests, so `pqc-libjade` cannot run on
  MirageOS/Solo5. Solo5 support is a nice-to-have for the portable backend only.
- libjade proves functional correctness of keypair, enc and dec (including
  their input checks), but only the safety of the standalone `check_pk` and
  `check_sk`.
- libjade's largest ML-KEM stack frame is about 25 KB; ML-DSA-87 needs about
  170 KB, which matters for the ML-DSA phase (small thread stacks).
- libjade has no release tags: it is pinned by commit (`src/libjade/VENDOR.commit`).
