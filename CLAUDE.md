# CLAUDE.md

Guidance for working in this repository.

## What this is

`libjade-ocaml` (github.com/tarides/libjade-ocaml): the OCaml binding of
Formosa Crypto's libjade (verified post-quantum cryptography for x86-64), held
to one standard: an explicitly documented trusted base. ML-KEM and ML-DSA are
done; SLH-DSA comes once libjade merges it. Other implementations
(mlkem-native, mldsa-native) are out of scope. The design and its phases are
in the Claude Docs document "Verified post-quantum bindings for OCaml"
(https://claude.ai/artifact/BdHmWJ2GN2TUXuucjWYcTo); read it before design
work.

One opam package, `libjade` (`src/libjade/`, x86-64 only; top-level module
`Libjade`), named after the upstream it binds, as hacl-star is: Formosa's
libjade's ML-KEM-512/768/1024 and ML-DSA-44/65/87 `avx2`/`sct` assembly. In
prose, "libjade" alone means the upstream library; the binding is "the
`libjade` package" or `Libjade`.

- Names and output orders follow FIPS 203 and FIPS 204 strictly (README,
  "Design decisions"): `shared_secret_key`, `generate` returning `(ek, dk)`
  and `(pk, sk)`, `encapsulate` returning `(k, c)`; ML-DSA keys are
  `public_key`/`private_key`. Otherwise the interfaces follow ocaml-pq's
  `mlkem` and `mldsa`, plus `backend` and `available`.
- `Libjade.Ml_kem.S` differs from `mlkem` (`Mlkem.Mlkem768`) only by
  those names and orders, and by its error type, which is distinct and has
  one more constructor, `Rng_failure`, that only the views return; `Libjade.Ml_dsa.S` differs from `mldsa`
  (`Mldsa.Mldsa65`) by them and by what libjade imposes: private keys from
  their 32-byte seed only (libjade cannot derive the public key of an
  expanded key, nor check one), `private_key_to_seed : private_key ->
  string`, length-only `signature_of_octets`, pure ML-DSA only.
- `Libjade.Fips` and `Libjade.Native` show the same six modules under each
  standard's names, operation names included (the user's decision, option
  B): FIPS `keygen`/`encaps`/`decaps`, `keygen`/`sign`/`verify`; native
  (NIST `api.h`) `keypair`/`enc`/`dec`, `keypair`/`signature`/`verify`, with
  arguments and results in each standard's order. Both are functors over a
  `Libjade.RNG` (`generate : int -> string option`), applied once: as FIPS
  has the module generate randomness and `api.h` calls `randombytes`, the
  views' key generation, encapsulation and signing take no randomness, and a
  failing generator gives `Error Rng_failure` (FIPS's ⊥). Their module types
  are `Ml_kem.Fips.S`, `Ml_kem.Native.S` and so on; they share their types
  with the main modules. `Libjade_for_testing.Fips` and `.Native` do the same for
  the deterministic entry points (`*_internal`, `*_derand`). `views.ml`
  holds the adapters; `test/test_views.ml` checks them byte for byte. A
  common interface with the other OCaml PQC libraries must be a standard (de
  jure or de facto native), never one library's names (backlog).
- `DERAND` in each holds the deterministic, expanded-key entry points for
  known-answer tests and future proofs; they return records
  (`Ml_kem.keypair`, `Ml_kem.encapsulation`, `Ml_dsa.keypair`), not pairs of
  strings that a swap would not catch.

Libraries:

- `libjade` (`libjade.ml(i)`, `ml_kem.ml`, `ml_dsa.ml`, `raw*.ml`,
  `kem.ml`, `derand.ml`, `raw_dsa*.ml`, `dsa.ml`, `dsa_derand.ml`,
  `cpu.ml`, the C stubs and the assembly): `Libjade.Ml_kem`,
  `Libjade.Ml_dsa`, `Libjade.Mlkem512/768/1024`,
  `Libjade.Mldsa44/65/87`, and the undocumented
  `Libjade.For_testing` (the `DERAND` modules). The main module applies
  the functors; the functors, the externals and `Cpu` are `private_modules`,
  so no other library, test or benchmark can call libjade past the length
  checks (`test/ct/test_ct.ml` declares the three raw ML-DSA `sign`
  externals it needs itself);
- `libjade.for_testing` (`Libjade_for_testing.*`, `DERAND`), which
  re-exports `Libjade.For_testing`.

`bench/` (not in the package) times this library, ocaml-pq, nox-crypto-pq
and ocaml-mldsa-native with the method and inputs of libjade's
`bench/bench.c`, and each binding against its own C code run by that
`bench.c`; the libraries other than ocaml-pq live in the `libjade-bench` switch
(bench/README.md), never in the default one.

## Build and test

Always through `opam exec --`, from the repository root:

```
opam exec -- dune build
opam exec -- dune runtest             # vectors, API, mlkem/mldsa comparison, OCaml 5, bytecode
opam exec -- dune build @memcheck     # Valgrind memcheck over the vector and API tests
opam exec -- dune build @ct           # ML-KEM constant-time check under Valgrind
opam exec -- scripts/check-ct-mldsa.sh   # ML-DSA signing, up to libjade's declassifications
scripts/check-provenance.sh           # vendored files = pinned libjade commit
opam exec -- scripts/check-provenance.sh --rebuild   # + recompile with jasminc 2026.09.0
scripts/fetch-vectors.sh --check      # test vectors = recorded SHA-256
opam exec --switch=libjade-bench -- scripts/bench.sh --human   # benchmarks, bench/README.md
opam lint libjade.opam
```

`libjade.opam` is generated from `dune-project`; edit that (and
`libjade.opam.template` for `available`), never the `.opam` file.
Test dependencies: alcotest, yojson, ohex, mirage-crypto-rng, mlkem, mldsa;
the `@memcheck`/`@ct` aliases need Valgrind; `--rebuild` needs `jasmin`
2026.09.0; `check-ct-mldsa.sh` needs both.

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
  `Cpu.guard` first. Every stub that runs libjade probes the stack first
  (`LIBJADE_STACK_<set>` in the stubs: the largest frame of the set,
  read from the `.s` files, plus 4 KiB), so that a stack too small faults on
  its guard page instead of being written past; a re-pin re-reads the
  frames.
- **FIPS names first, then `mlkem` and `mldsa`.** Public names and output
  orders are those of FIPS 203 and FIPS 204; where those leave a choice,
  follow ocaml-pq's `mlkem` and `mldsa`. `test/test_api.ml` applies a copy of
  `hpke`'s `MLKEM` module type to each ML-KEM module through the README's
  `Mlkem_names` adapter, and `test/test_differential.ml` and
  `test/test_dsa_differential.ml` compare results with `mlkem` and `mldsa`
  byte for byte; all must keep passing. Any other departure from their
  interfaces needs a reason, recorded in the module's documentation, the
  README's "Design decisions" and `REGISTER.md`.
- **ML-DSA constant time is checked against a list.** libjade's signing
  declassifies secret-derived values by design, so Valgrind reports there;
  `scripts/check-ct-mldsa.sh` maps each report to a Jasmin line and allows
  only the lines tied to a `#declassify`. A re-pin that moves those lines
  (PR #134 removes some declassifications) updates the list, each line with
  its reason; never add a line without finding its `#declassify`.
- The package must keep building on OCaml 4.14 (CI tests 4.14 and 5); OCaml
  5-only tests go behind `build_if (>= %{ocaml_version} 5.0)`: in a `test` stanza,
  `enabled_if` only skips the run, and the executable is still compiled.
- `test_runtime.exe` stays out of `@memcheck`: Valgrind does not model OCaml 5
  fiber stacks. `@ct` keeps its control run, which must report a deliberate leak.
- The ML-DSA vector tests count what they skip (ACVP internal, external-mu and
  HashML-DSA groups, Wycheproof mu-only cases: no libjade entry point): new
  vector files change the counts, which must then be checked, not just
  updated.

## Facts that shape the design

- The vendored assembly uses AVX2, BMI1 (`andn`, `tzcnt`), BMI2 (`pext`,
  `rorx`, `shrx`) and POPCNT; `Cpu.ok` checks all of them plus OS-enabled AVX
  state (XCR0).
- Solo5 never enables AVX for its guests, so the `libjade` package cannot
  run on MirageOS/Solo5.
- libjade proves functional correctness of keypair, enc and dec (including
  their input checks), but only the safety of the standalone `check_pk` and
  `check_sk`.
- libjade's ML-DSA proves correctness of the internal functions (keygen,
  sign, verify) and safety of the exports; `sign` requires the s1 and s2
  coefficients in [-eta, eta] and checks nothing, which is why expanded
  private keys cannot be imported. It exposes pure ML-DSA only (no
  HashML-DSA, external mu or internal entry points). Upstream PR #134 (open)
  regenerates the ML-DSA assembly with fewer declassifications, same API.
  SLH-DSA (FIPS 205) is in open upstream PRs (#129-#132).
- libjade proves IND-CCA of its ML-KEM specification for 768 and 1024 only,
  and no theorem carries it to the code (ProvSec claim `functional`).
- libjade's largest ML-KEM stack frame is about 25 KB; signing with ML-DSA-87
  needs about 170 KB, more than musl's default 128 KB thread stack. libjade
  lowers `%rsp` by a whole frame at once: without the stubs' probe, a thread
  whose stack is too small is written past its guard page before it faults.
- Every call holds the OCaml runtime (noalloc externals): ML-DSA hashes the
  whole message in one call, about 1.6 ns per byte with ML-DSA-65.
- libjade has no release tags: it is pinned by commit (`src/libjade/VENDOR.commit`).
