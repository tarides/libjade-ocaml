# Benchmarks

No standard post-quantum benchmark runs OCaml code: SUPERCOP/eBACS, liboqs's
`speed_kem`/`speed_sig` and pqm4 all time C behind a C interface. This
directory applies the method of libjade's own benchmark (`bench/bench.c` in
formosa-libjade) to the OCaml ML-KEM and ML-DSA libraries, and runs each
binding's C code under libjade's `bench.c` itself, so that the difference
between a binding and its C baseline is what OCaml adds.

## What is measured

| OCaml backend | what it runs | C baseline | ML-KEM 512/768/1024 | ML-DSA 44 | ML-DSA 65/87 |
| --- | --- | --- | --- | --- | --- |
| `libjade` (this repository) | libjade's avx2 assembly | `libjade-c` | yes | yes | yes |
| `ocaml-pq` (opam `mlkem`, `mldsa`) | pure OCaml | none | yes | yes | yes |
| `nox-crypto-pq` ([ocaml-crypto](https://tangled.org/gazagnaire.org/ocaml-crypto)) | libcrux's C++ extraction: ML-KEM portable, ML-DSA AVX2 | `libcrux-c` | yes | no | yes |
| `ocaml-mldsa-native` ([Nitrokey](https://github.com/Nitrokey/ocaml-mldsa-native)) | mldsa-native's C, AVX2 backend | `mldsa-native-c` | no | yes | yes |

ocaml-pq's `slhdsa` has no counterpart until libjade's SLH-DSA is merged.

Method, from `bench.c`: one process per scheme and backend; a 300M-iteration
spin to bring the core to its steady frequency; each operation (keypair,
encaps, decaps; keygen, sign, verify) run `BENCH_ITERS` times (default
10,000), each time on fresh inputs made untimed beforehand; the median of
the `rdtscp` differences. The inputs are `bench.c`'s, byte for byte: the
same LCG for the fixed ones (a 64-byte message, an empty context) and the
same xorshift64, restarted for each operation, for the seeds and
randomness. Every backend therefore computes the same keys, ciphertexts and
signatures, and ML-DSA's signing loop goes round the same number of times
in each. `BENCH_DIGEST=1` makes the OCaml drivers print the MD5 of their
last outputs (ek, ciphertext and shared secret; public key and signature).
On 2026-12-18, at 100 iterations, the four OCaml backends agreed on every
scheme they have, and so did the 14 C baselines, run through a copy of
`bench.c`'s loops that prints the same outputs.

`scripts/bench.sh` runs `REPS` passes (default 5), each over every scheme
and backend in turn, so that drift hits every backend alike; the report
gives the median of the per-pass medians and their range.

### The C baselines

Each is a `<backend>_<scheme>.so` that exposes libjade's bench interface
(`bench/adapters/common_abi.h`) over the code the binding runs, with what
the binding's C stubs do and without the OCaml values:

- `libjade-c`: libjade's own jasmin adapters (`kem_shim.c`, `sig_shim.c`)
  over the assembly in `src/libjade/vendor/`, which is what
  `libjade_stubs.c` calls;
- `mldsa-native-c`: `native/mldsa_native_shim.c`, the calls of
  ocaml-mldsa-native's `mldsa_stubs.c` (its single translation unit, its
  configuration), with its own `mldsa_native_asm.o`;
- `libcrux-c`: `native/libcrux_shim.cpp`, the bodies of nox-crypto-pq's
  `mlkem_stubs.cpp` (copies into libcrux's arrays and wipes included), and
  for ML-DSA the pointer-level entry points of its `mldsa_avx2.cpp`, linked
  from its own `mldsa_avx2.o`.

To compile each shim with the very flags of the binding, the script copies
the binding's sources (`_bench/trees/`), replaces the stub file with a
two-line wrapper that includes the shim, and lets the binding's dune rules
build it, in the release profile as opam does. The libraries are linked
with libjade's `-fno-semantic-interposition -Wl,-Bsymbolic`, so that calls
inside them are direct, as in the static link of an OCaml program.

What the overhead column then contains: the OCaml-side checks of each
binding, the allocation of its results (keys of more than 2 KB go straight
to the major heap), the garbage collector's share, the calls through the
driver's functor (one indirect call, as `bench.c` calls through `dlsym`),
and anything else the binding does in OCaml (for nox-crypto-pq, its
`Secret` handling).

## Running

The default switch can run `libjade`, `libjade-c` and, with `mlkem` and
`mldsa` installed, `ocaml-pq`. The other two need their packages, which are
not in opam-repository: nox-crypto-pq comes from an overlay repository whose
590 packages include some that also exist in opam-repository (`cstruct`,
`bytesrw`, `hpke`…), so they go in a switch of their own, pinned at
recorded commits (the C baselines are built from the pinned sources):

```
opam switch create libjade-bench ocaml-base-compiler.5.5.2 --no-switch \
  --repositories=default,samoht=https://tangled.org/gazagnaire.org/opam-overlay.git
opam pin add --switch=libjade-bench -n -y mldsa-native \
  'git+https://github.com/Nitrokey/ocaml-mldsa-native#92010b683a10eb1c5ed7eae57716bb41d049a0a3'
for p in nox-crypto nox-crypto-rng nox-crypto-pq; do
  opam pin add --switch=libjade-bench -n -y $p \
    'git+https://tangled.org/gazagnaire.org/ocaml-crypto#8d70c252bb8267ae8c11d6c82f39e89cb3328dd9'
done
opam pin add --switch=libjade-bench -n -y secret \
  'git+https://tangled.org/gazagnaire.org/ocaml-secret#9e9dedc1b6729c9c737692d325deb81a5ab34cf5'
opam pin add --switch=libjade-bench -n -y hash \
  'git+https://tangled.org/gazagnaire.org/ocaml-hash#42ad7a1dec096e37f79bdbd756bfe7ebe464ec96'
opam install --switch=libjade-bench -y dune mlkem.0.2.1 mldsa.0.2.1 mldsa-native nox-crypto-pq
```

`hash` itself pins `bytesrw` to a fork at a fixed commit (its
`pin-depends`). The script reads the pinned sources from
`.opam-switch/sources/` and records each pin's url in `_bench/meta.txt`.

nox-crypto-pq's ML-DSA needs gcc 14 or later, or clang: gcc 13 runs out of
memory on it at -O3.

Then, from the repository root:

```
opam exec --switch=libjade-bench -- scripts/bench.sh --human
```

`REPS`, `BENCH_ITERS`, `SCHEMES` and `CPU` change the defaults (see the
script). With the defaults a run should take about 45 minutes on an i7-1260P
(estimated from shorter runs), nearly all of it ocaml-pq's ML-DSA. The CSV stays in `_bench/results.csv`,
the run's provenance (CPU, pinned core, governor, turbo, compilers, commits
and pins) in `_bench/meta.txt`; record a run with the lab notebook.

`rdtsc` counts ticks of a fixed-rate clock, not core cycles. The script pins
the process to the core with the highest maximum frequency (a P-core on a
hybrid CPU) but cannot set the frequency: for stable figures, set the
`performance` governor and turn turbo off first (both need root), as libjade
recommends.

## Files

- `bench_common.ml`: the port of `bench.c`'s method, and the module types
  each driver fills in; `bench_rdtsc.c`: the counter;
- `bench_libjade.ml`: the driver of this repository's library;
- `bench_<backend>.real.ml`: the driver of another library; where it is not
  installed, dune builds `bench_<backend>.missing.ml` instead, which runs
  nothing;
- `bench_report.ml`: the Markdown report from the CSV;
- `native/`: the shims of the C baselines.
