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

The public API is two views of the same code, each following a standard to
the letter (the user's decisions; README, "The API and the standards"):

- `Libjade.Fips.Make (R)`: FIPS 203 and FIPS 204's data names, algorithm names
  (`keygen`/`encaps`/`decaps`, `keygen`/`sign`/`sign_deterministic`/`verify`)
  and argument and result orders (`(ek, dk)`, `(K, c)`, `(pk, sk)`).
- `Libjade.Native.Make (R)`: those of NIST's `api.h` (`keypair`/`enc`/`dec`,
  `keypair`/`signature`/`verify`; `(pk, sk)`, `(ct, ss)`, `dec ct sk`); no
  deterministic signing, as `api.h` has none.
- Both are functors over a `Libjade.RBG` (`generate : int -> string option`),
  applied once: FIPS has the module generate randomness and `api.h` calls
  `randombytes`, so key generation, encapsulation and signing take no
  randomness, and a failing generator gives `Error Rbg_failure` (FIPS's ⊥);
  signing checks the context before drawing.
- They share their types (`Libjade.Types`), so a key made through one view, or
  one application of a view, serves in another.
- `Libjade_for_testing.Fips` and `.Native`: the deterministic entry points on
  encodings (`keygen_internal`, `encaps_internal`, `decaps_internal`,
  `keygen_internal ~xi`, `sign ~rnd`; `keypair_derand`, `enc_derand`, `dec`,
  `keypair_internal`, `signature ~rnd`), for known-answer tests only, as FIPS
  asks; they return records.
- What libjade imposes on ML-DSA: private keys from their 32-byte seed only
  (libjade cannot derive the public key of an expanded key, nor check one),
  length-only signature parsing, pure ML-DSA only.
- ocaml-pq's `mlkem`/`mldsa` names are not a standard, so they are not a view;
  `hpke`'s ML-KEM functor gets them through an adapter over the FIPS view
  (README; `test/test_api.ml`). A common interface with the other OCaml PQC
  libraries must be a standard, de jure or de facto native (backlog).

The private core (`kem.ml`, `dsa.ml`) is named and shaped as libjade's C
API: `keypair_derand`, `enc_derand`, `dec`, `check_pk`, `check_sk` with
public key, secret key, ciphertext, shared secret and coins; `keygen`, `sign`,
`verify` with verification key, signing key and randomness. Its `Encoded`
submodule works on encodings, with every check; its typed functions take
the randomness as bytes.

Each view is one file of types and one of adapters, with the same skeleton
in both views, so that `diff fips.ml native.ml` shows exactly what the two
standards name and order differently: `fips.ml` and `native.ml` (records,
`MLKEM`, `MLDSA`, their `_DETERMINISTIC` counterparts, `S`, the result of
`Make`, and `DETERMINISTIC`), `fips_view.ml` and `native_view.ml` (the
adapters over the cores: renaming, reordering, drawing randomness,
relabelling error messages), with `view_common.ml` for what they share.
`Libjade.Fips` is `fips.ml`'s types plus `Make (R)`; the sharing of the views'
types (`Libjade.Types`) is declared once, in `libjade.mli`. `ml_kem.ml` and
`ml_dsa.ml` hold only the error types. Keep the two skeletons in step: a
change to one view's types is a change to the other's.

Libraries:

- `libjade` (`libjade.ml(i)`, `ml_kem.ml`, `ml_dsa.ml`, `fips.ml`,
  `native.ml`, `raw*.ml`, `kem.ml`, `raw_dsa*.ml`, `dsa.ml`, `view_common.ml`,
  `fips_view.ml`, `native_view.ml`, `cpu.ml`, the C stubs and the assembly):
  `Libjade.Ml_kem`, `Libjade.Ml_dsa` (the error types), `Libjade.RBG`,
  `Libjade.Types`, `Libjade.Fips`, `Libjade.Native` (each view's types and
  `Make`), and the undocumented `Libjade.For_testing`. The main
  module builds the cores and the views; the cores, the adapters, the
  externals and `Cpu` are `private_modules`, so no other library, test or
  benchmark can call libjade past the length checks (`test/ct/test_ct.ml`
  declares the three raw ML-DSA `sign` externals it needs itself);
- `libjade.for_testing` (`Libjade_for_testing.Fips`, `.Native`), which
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
- **Stub discipline.** It holds in the private cores (`kem.ml`, `dsa.ml`)
  and only there. Every external is `[@@noalloc]`: it takes immutable
  `string` inputs and `bytes` outputs freshly allocated in OCaml, never
  allocates, raises or calls back, and returns libjade's int. Every length is
  checked in OCaml before the call, and every function that runs libjade calls
  `Cpu.guard` first. Every stub that runs libjade probes the stack first
  (`LIBJADE_STACK_<set>` in the stubs: the largest frame of the set,
  read from the `.s` files, plus 4 KiB), so that a stack too small faults on
  its guard page instead of being written past; a re-pin re-reads the
  frames.
- **Standards only.** The public API is the two views: each follows its
  standard (FIPS 203/204, or NIST's `api.h`) in names, operation names and
  argument and result orders; the private core follows libjade's C names.
  `test/test_api.ml` applies a copy of `hpke`'s `MLKEM` module type to the
  README's adapter over the FIPS view, `test/test_differential.ml` and
  `test/test_dsa_differential.ml` compare the FIPS view with `mlkem` and
  `mldsa` byte for byte, and `test/test_views.ml` the views with each other;
  all must keep passing. Any departure from a standard needs a reason,
  recorded in the README's requirement table and `REGISTER.md`.
- **ML-DSA constant time is checked against a list.** libjade's signing
  declassifies secret-derived values by design, so Valgrind reports there;
  `scripts/check-ct-mldsa.sh` maps each report to a Jasmin line and allows
  only the lines tied to a `#declassify`. A re-pin that moves those lines
  updates the list, each line with its reason; never add a line without
  finding its `#declassify`. The test marks K, s1, s2, t0 and rnd secret:
  everything in the private key but rho and tr.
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
  sign, verify), with what they leak, and safety of the exports; `sign`
  requires the s1 and s2 coefficients in [-eta, eta] and checks nothing,
  which is why expanded private keys cannot be imported. It exposes pure
  ML-DSA only (no HashML-DSA, external mu or internal entry points). Since
  upstream PR #134 (pinned from 2026-12-23), signing no longer declassifies
  t0 and key generation declassifies only whether each s1/s2 candidate is
  accepted; `mldsa<n>.h` still says otherwise for t0. Its proofs use
  unreleased Jasmin compilers (main, safety-assert2), its assembly the
  2026.09.0 release. SLH-DSA (FIPS 205) is in open upstream PRs (#129-#132).
- libjade proves IND-CCA of its ML-KEM specification for 768 and 1024 only,
  and no theorem carries it to the code (ProvSec claim `functional`).
- libjade's largest ML-KEM stack frame is about 25 KB; signing with ML-DSA-87
  needs about 170 KB, more than musl's default 128 KB thread stack. libjade
  lowers `%rsp` by a whole frame at once: without the stubs' probe, a thread
  whose stack is too small is written past its guard page before it faults.
- Every call holds the OCaml runtime (noalloc externals): ML-DSA hashes the
  whole message in one call, about 1.6 ns per byte with ML-DSA-65.
- libjade has no release tags: it is pinned by commit (`src/libjade/VENDOR.commit`).
