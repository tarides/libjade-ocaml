# Trusted base register

Everything that `pqc-libjade` relies on without a proof checked in this
repository is listed here, with why it is trusted and what backs it. An entry
without evidence is an open question, not an accepted risk. Nothing in this
repository is proved yet (phase 1): the binding is tested and reviewed, and its
proofs come later, against `Spec.v` in Rocq.

Scope: `pqc-libjade` (ML-KEM-512, -768 and -1024, and the module types of
`Pqc_libjade.Ml_kem`), libjade commit
`202256f392c2fb2a9b3fbf97a019a49b4b901e7f`.

Reviewer: blank until someone signs the entry off.

## Upstream: libjade

| Entry | Why it is trusted | Evidence | Reviewer |
| --- | --- | --- | --- |
| Functional correctness of `keypair_derand`, `enc_derand`, `dec` | Proved in EasyCrypt upstream, not in Rocq | `keygen_correct`, `encaps_correct`, `decaps_correct` in `proofs/mlkem/avx2/sct/correctness/<n>/correctness<n>.ec`; the encapsulation and decapsulation lemmas include the modulus and hash checks and the return code. Known-answer tests through the OCaml API (ACVP, Wycheproof, CCTV); byte-for-byte comparison with ocaml-pq's `mlkem`, an independent implementation (`test/test_differential.ml`) | |
| Security of ML-KEM (IND-CCA) | Proved in EasyCrypt upstream for the specification only, and only for ML-KEM-768 and -1024; no theorem carries it to the code (libjade's ProvSec claim is `functional`); ML-KEM-512 has no security theorem and no ProvSec claim | `mlkem768_secure` and `mlkem1024_secure` in `proofs/mlkem/spec/properties/Security768.ec` and `Security1024.ec`; `provsec = "functional"` in `src/mlkem/avx2/sct/{768,1024}/meta.toml`, none in `512/meta.toml`. The binding itself makes no security claim beyond these | |
| Correctness of `check_pk` and `check_sk` | Only their safety is proved upstream | ACVP `encapsulationKeyCheck` and `decapsulationKeyCheck` groups, CCTV `modulus` (every invalid coefficient in every position), Wycheproof invalid keys; same verdicts as `mlkem` on altered and random encapsulation keys | |
| Memory safety of the exported functions | Proved in EasyCrypt upstream (`hoare` judgements, termination not covered) | `jade_kem_mlkem_mlkem<n>_amd64_avx2_*_proof` in `proofs/mlkem/avx2/sct/safety/<n>/safety<n>.ec`; Valgrind memcheck over the test suites (`dune build @memcheck`) | |
| Exported wrappers (misspeculation-flag initialisation, stack zeroing) | Outside the correctness proofs, per libjade's `docs/assurance.md` | Known-answer tests run through them | |
| C headers `mlkem<n>.h` | Declare the assembly's C interface; not verified | Review against the assembly's argument order; known-answer tests | |
| EasyCrypt, its SMT solvers (Z3, CVC5), `jasmin2ec`, the EasyCrypt model of Jasmin (`eclib`) | No small kernel rechecks them, and no theorem links EasyCrypt to Rocq | libjade's `docs/assurance.md` lists them as its trusted base; known-answer tests | |
| Jasmin compiler outside its Rocq proof (front end, assembly printer), the assembler and linker | Not covered by the compiler's correctness proof | `scripts/check-provenance.sh --rebuild` recompiles the assembly with jasmin 2026.09.0; known-answer tests on the built objects | |
| Constant time and speculative constant time | No theorem covers them; `jasmin-ct` checks the Jasmin source, and preservation by the current compiler is not machine-checked | `jasmin-ct --doit` upstream; this repository's `dune build @ct`: memcheck with the secrets of encapsulation and decapsulation marked undefined, through the OCaml API and stubs, with a control run that must report a deliberate leak. Key generation is not covered by `@ct`: libjade declassifies rho, derived from the secret seed, by design | |
| x86-64 semantics of the Jasmin model | Assumed faithful to the processor | Known-answer tests on real hardware | |

## This repository

| Entry | Why it is trusted | Evidence | Reviewer |
| --- | --- | --- | --- |
| Vendored files are libjade's | Copied, not built here from Jasmin | `src/libjade/VENDOR.md` (SHA-256 per file); `scripts/check-provenance.sh` compares them with the pinned commit | |
| C stubs (`pqc_libjade_stubs.c`) | Not proved yet | Review; every external is `[@@noalloc]`, neither allocates nor raises nor calls back, and only passes pointers and returns libjade's int; known-answer tests | |
| OCaml wrapper (`raw*.ml`, `kem.ml`, `derand.ml`) | Not proved yet | Review: every length is checked in OCaml before a C call; inputs are immutable strings and outputs fresh bytes, so libjade's no-overlap and no-concurrent-writer preconditions hold; known-answer, API and differential tests | |
| Sizes in `raw<n>.ml` | Copied from the headers by hand | Known-answer tests fail on any wrong size | |
| CPU feature check (`available`) | Not proved | Checks CPUID AVX, AVX2, BMI1, BMI2, POPCNT and OSXSAVE, and XCR0 bits 1 and 2: the instructions the vendored assembly uses outside SSE (`andn`, `rorx`, `popcnt`, VEX). The false path is not tested yet (no machine without AVX2 at hand) | |
| Sequential execution | The future proofs model one thread | Inputs are immutable strings and outputs are allocated per call, so no other domain can write them; the OCaml 5 test runs the binding in an effect handler and in four domains at once | |
| The caller's `random` function | The binding can check only the length of what it returns | Documented in `Pqc_libjade.Ml_kem.S` | |
| Secret lifetime in the OCaml heap | Keys and shared secrets are OCaml strings: the GC may copy them, and nothing zeroes them | Documented limit (libjade zeroes the stack it used) | |
| C and OCaml compilers, OCaml runtime | Unverified | Tests of the built native and bytecode programs | |
| Test oracles | External | ACVP-Server, C2SP CCTV and Wycheproof at pinned revisions, with SHA-256 (`test/vectors/REVISIONS`, `SHA256SUMS`); CCTV `unluckysample` and the accumulated pq-crystals hashes left out: both date from 2023 and follow the FIPS 203 draft's key generation, G(d) instead of G(d \|\| k). ocaml-pq's `mlkem` 0.2.1 for the differential test | |

## Not covered by `@memcheck`

`test/test_runtime.exe` (effect handlers and domains) is not run under
memcheck: memcheck does not model the OCaml 5 runtime's fiber stacks and
reports the runtime's own stack switches (in `caml_perform` and
`caml_c_call`), none of them in libjade or the stubs.
