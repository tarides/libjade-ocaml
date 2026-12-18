# Exp 001: OCaml ML-KEM / ML-DSA libraries, and each binding against its own C

## What

The first full run of `scripts/bench.sh`: median `rdtscp` ticks of
key generation, encapsulation/signing and decapsulation/verification for
the four OCaml libraries that implement ML-KEM or ML-DSA (this repository's
`pqc-libjade`, ocaml-pq's `mlkem`/`mldsa`, `nox-crypto-pq`, Nitrokey's
`ocaml-mldsa-native`), and for the C code each binding runs, called from C
by libjade's own `bench/bench.c` (`libjade-c`, `libcrux-c`,
`mldsa-native-c`). 5 interleaved passes of 10,000 iterations per operation.

## Why

There is no standard benchmark for OCaml post-quantum code: SUPERCOP, liboqs
and pqm4 time C behind a C interface. The questions were:

1. How fast is pqc-libjade compared with the other OCaml implementations?
2. How much does each OCaml binding add over its C, with the same code and
   compiler flags on both sides? (Asked for explicitly: "for the bindings,
   also measure against the native version, to measure the OCaml
   overhead".)
3. As a by-product, how do the three C libraries rank on pure speed, as the
   bindings build them?

This is the baseline: no earlier recorded run.

## Provenance

- Code: commit `5d1a027` (branch `bench`), "Benchmark against the other
  OCaml libraries and their own C". The run started before that commit and
  its metadata says `ad4c3a1-dirty`; the working tree was then identical to
  `5d1a027` (checked with `git diff 5d1a027` after the run: empty).
- Command, from the repository root:
  `opam exec --switch=pqc-bench -- scripts/bench.sh --human`
  (defaults: `REPS=5`, `BENCH_ITERS=10000`, all six schemes, `CPU` chosen
  by the script). Run by Claude at the user's request.
- Start 2026-12-18T07:44:09Z, end 08:33:42Z (49 minutes), exit status 0.
- Machine: 12th Gen Intel Core i7-1260P (hybrid), process pinned to CPU 7
  (a P-core, maximum 4.7 GHz) with `taskset`; governor `powersave`, turbo
  on (neither changed: both need root). Linux 7.0.0-48-generic (Ubuntu).
- Toolchain: OCaml 5.5.2, stock (no flambda), drivers and libraries built
  in dune's release profile; gcc/g++ 15.2.0 (Ubuntu 15.2.0-16ubuntu1). The
  C shims are compiled by each binding's own dune rule (the stub file is
  replaced by a wrapper including the shim), so with the binding's flags:
  OCaml's `-O2 -fno-strict-aliasing -fwrapv -fPIC -pthread` plus, for
  ocaml-mldsa-native, `-O3 -fomit-frame-pointer -std=c99 -mavx2 -mbmi2
  -DNDEBUG`, and for nox-crypto-pq the flags its `config/cfg.exe` writes
  (ML-DSA AVX2 unit with `-DMC_MLDSA_AVX2 -mavx2`; ML-KEM portable).
  Libraries linked with `-fno-semantic-interposition -Wl,-Bsymbolic
  -Wl,-z,defs`; libjade's `bench.c` built `-O2`.
- Libraries and pins (switch `pqc-bench`, OCaml 5.5.2, repositories
  opam.ocaml.org and `https://tangled.org/gazagnaire.org/opam-overlay.git`):
  - libjade `202256f392c2fb2a9b3fbf97a019a49b4b901e7f` (vendored assembly;
    `bench.c` and the jasmin adapters fetched at the same commit);
  - mlkem 0.2.1, mldsa 0.2.1 (opam.ocaml.org);
  - mldsa-native `git+https://github.com/Nitrokey/ocaml-mldsa-native#92010b683a10eb1c5ed7eae57716bb41d049a0a3`
    (vendors mldsa-native `b05bb096459f056d35ac671e48cb3599f8b49626`);
  - nox-crypto, nox-crypto-rng, nox-crypto-pq
    `git+https://tangled.org/gazagnaire.org/ocaml-crypto#8d70c252bb8267ae8c11d6c82f39e89cb3328dd9`;
    secret `…/ocaml-secret#9e9dedc1b6729c9c737692d325deb81a5ab34cf5`;
    hash `…/ocaml-hash#42ad7a1dec096e37f79bdbd756bfe7ebe464ec96`, which
    pins bytesrw to `git+https://github.com/samoht/bytesrw.git#78a099ab812d4be0b564e27757ae0401fb525d0f`.
- Inputs: those of libjade's `bench.c` (LCG for the fixed 64-byte message
  and empty context; xorshift64 from `0x9e3779b97f4a7c15`, restarted per
  operation, for seeds and randomness). Checked the same day at 100
  iterations: the MD5 of the last outputs (ek‖ct‖ss, pk‖sig) is the same
  for the four OCaml backends on every scheme they have, and for the 14 C
  baselines through a copy of `bench.c`'s loops.

## Results

Ticks of the TSC (fixed rate, not core cycles). "median ticks" is the
median over the 5 passes of each pass's median over 10,000 iterations;
"range" is the lowest and highest pass median. "OCaml overhead" compares a
binding with its C baseline; "/ pqc-libjade" is the ratio to pqc-libjade.
### ML-KEM-512

| operation | backend | median ticks | range over passes | OCaml overhead over its C | / pqc-libjade |
| --- | --- | ---: | ---: | ---: | ---: |
| keypair | pqc-libjade | 11245 | 10983–12103 (5) | +250 (+2.3 %) | 1.00 |
| keypair | libjade-c | 10995 | 10830–11133 (5) |  | 0.98 |
| keypair | nox-crypto-pq | 54734 | 54428–55914 (5) | +829 (+1.5 %) | 4.87 |
| keypair | libcrux-c | 53905 | 53081–54064 (5) |  | 4.79 |
| keypair | ocaml-pq | 829140 | 820734–843054 (5) |  | 73.73 |
| encaps | pqc-libjade | 12462 | 12338–13390 (5) | +177 (+1.4 %) | 1.00 |
| encaps | libjade-c | 12285 | 12044–12346 (5) |  | 0.99 |
| encaps | nox-crypto-pq | 58252 | 57527–59256 (5) | -1162 (-2.0 %) | 4.67 |
| encaps | libcrux-c | 59414 | 58284–59865 (5) |  | 4.77 |
| encaps | ocaml-pq | 321837 | 320108–326424 (5) |  | 25.83 |
| decaps | pqc-libjade | 16315 | 16210–17544 (5) | +167 (+1.0 %) | 1.00 |
| decaps | libjade-c | 16148 | 16138–16468 (5) |  | 0.99 |
| decaps | nox-crypto-pq | 74011 | 72845–74445 (5) | -296 (-0.4 %) | 4.54 |
| decaps | libcrux-c | 74307 | 73243–75904 (5) |  | 4.55 |
| decaps | ocaml-pq | 504664 | 499823–507757 (5) |  | 30.93 |

### ML-KEM-768

| operation | backend | median ticks | range over passes | OCaml overhead over its C | / pqc-libjade |
| --- | --- | ---: | ---: | ---: | ---: |
| keypair | pqc-libjade | 19120 | 18692–19644 (5) | +179 (+0.9 %) | 1.00 |
| keypair | libjade-c | 18941 | 18566–18986 (5) |  | 0.99 |
| keypair | nox-crypto-pq | 91288 | 90070–99473 (5) | +2041 (+2.3 %) | 4.77 |
| keypair | libcrux-c | 89247 | 87379–98652 (5) |  | 4.67 |
| keypair | ocaml-pq | 1426446 | 1414349–1452941 (5) |  | 74.60 |
| encaps | pqc-libjade | 19894 | 19843–21011 (5) | +65 (+0.3 %) | 1.00 |
| encaps | libjade-c | 19829 | 19374–19939 (5) |  | 1.00 |
| encaps | nox-crypto-pq | 93267 | 92386–100013 (5) | -1214 (-1.3 %) | 4.69 |
| encaps | libcrux-c | 94481 | 93100–104585 (5) |  | 4.75 |
| encaps | ocaml-pq | 427706 | 424006–436156 (5) |  | 21.50 |
| decaps | pqc-libjade | 25612 | 25561–26272 (5) | +32 (+0.1 %) | 1.00 |
| decaps | libjade-c | 25580 | 25482–26195 (5) |  | 1.00 |
| decaps | nox-crypto-pq | 113411 | 111883–125149 (5) | -1816 (-1.6 %) | 4.43 |
| decaps | libcrux-c | 115227 | 113275–117280 (5) |  | 4.50 |
| decaps | ocaml-pq | 688859 | 683130–695486 (5) |  | 26.90 |

### ML-KEM-1024

| operation | backend | median ticks | range over passes | OCaml overhead over its C | / pqc-libjade |
| --- | --- | ---: | ---: | ---: | ---: |
| keypair | pqc-libjade | 27223 | 26632–29705 (5) | +293 (+1.1 %) | 1.00 |
| keypair | libjade-c | 26930 | 26319–27172 (5) |  | 0.99 |
| keypair | nox-crypto-pq | 141780 | 139976–144057 (5) | +1792 (+1.3 %) | 5.21 |
| keypair | libcrux-c | 139988 | 138562–142033 (5) |  | 5.14 |
| keypair | ocaml-pq | 2343376 | 2306651–2353309 (5) |  | 86.08 |
| encaps | pqc-libjade | 28776 | 28233–32726 (5) | +60 (+0.2 %) | 1.00 |
| encaps | libjade-c | 28716 | 28070–28797 (5) |  | 1.00 |
| encaps | nox-crypto-pq | 138670 | 136214–139242 (5) | -6284 (-4.3 %) | 4.82 |
| encaps | libcrux-c | 144954 | 143207–146916 (5) |  | 5.04 |
| encaps | ocaml-pq | 607561 | 601695–611887 (5) |  | 21.11 |
| decaps | pqc-libjade | 36426 | 36022–41482 (5) | +114 (+0.3 %) | 1.00 |
| decaps | libjade-c | 36312 | 35545–36430 (5) |  | 1.00 |
| decaps | nox-crypto-pq | 164661 | 162127–165014 (5) | -7770 (-4.5 %) | 4.52 |
| decaps | libcrux-c | 172431 | 170048–173101 (5) |  | 4.73 |
| decaps | ocaml-pq | 950605 | 938074–958488 (5) |  | 26.10 |

### ML-DSA-44

| operation | backend | median ticks | range over passes | OCaml overhead over its C | / pqc-libjade |
| --- | --- | ---: | ---: | ---: | ---: |
| keygen | pqc-libjade | 41041 | 40465–41372 (5) | +780 (+1.9 %) | 1.00 |
| keygen | libjade-c | 40261 | 40170–40956 (5) |  | 0.98 |
| keygen | ocaml-mldsa-native | 46768 | 46747–46930 (5) | -154 (-0.3 %) | 1.14 |
| keygen | mldsa-native-c | 46922 | 45901–47202 (5) |  | 1.14 |
| keygen | ocaml-pq | 2743148 | 2723722–2798748 (5) |  | 66.84 |
| sign | pqc-libjade | 94847 | 94232–95603 (5) | +717 (+0.8 %) | 1.00 |
| sign | libjade-c | 94130 | 93106–94591 (5) |  | 0.99 |
| sign | ocaml-mldsa-native | 115484 | 114562–116315 (5) | +15 (+0.0 %) | 1.22 |
| sign | mldsa-native-c | 115469 | 114240–115995 (5) |  | 1.22 |
| sign | ocaml-pq | 7475505 | 7412186–7504447 (5) |  | 78.82 |
| verify | pqc-libjade | 45567 | 45512–45783 (5) | +167 (+0.4 %) | 1.00 |
| verify | libjade-c | 45400 | 44673–45825 (5) |  | 1.00 |
| verify | ocaml-mldsa-native | 49006 | 48874–49124 (5) | -495 (-1.0 %) | 1.08 |
| verify | mldsa-native-c | 49501 | 49171–50117 (5) |  | 1.09 |
| verify | ocaml-pq | 2746809 | 2720685–2766633 (5) |  | 60.28 |

### ML-DSA-65

| operation | backend | median ticks | range over passes | OCaml overhead over its C | / pqc-libjade |
| --- | --- | ---: | ---: | ---: | ---: |
| keygen | pqc-libjade | 74693 | 72911–76860 (5) | +1560 (+2.1 %) | 1.00 |
| keygen | libjade-c | 73133 | 72650–74713 (5) |  | 0.98 |
| keygen | ocaml-mldsa-native | 82040 | 81388–84064 (5) | +627 (+0.8 %) | 1.10 |
| keygen | mldsa-native-c | 81413 | 80702–86665 (5) |  | 1.09 |
| keygen | nox-crypto-pq | 124255 | 122334–125854 (5) | +3576 (+3.0 %) | 1.66 |
| keygen | libcrux-c | 120679 | 120437–121956 (5) |  | 1.62 |
| keygen | ocaml-pq | 4729843 | 4664989–4850640 (5) |  | 63.32 |
| sign | pqc-libjade | 165754 | 163077–169867 (5) | +1635 (+1.0 %) | 1.00 |
| sign | libjade-c | 164119 | 161954–164953 (5) |  | 0.99 |
| sign | ocaml-mldsa-native | 194453 | 191629–196952 (5) | +861 (+0.4 %) | 1.17 |
| sign | mldsa-native-c | 193592 | 192165–216125 (5) |  | 1.17 |
| sign | nox-crypto-pq | 262661 | 260636–268696 (5) | +1190 (+0.5 %) | 1.58 |
| sign | libcrux-c | 261471 | 255110–262643 (5) |  | 1.58 |
| sign | ocaml-pq | 13021212 | 12942709–14159204 (5) |  | 78.56 |
| verify | pqc-libjade | 75894 | 74358–77992 (5) | +76 (+0.1 %) | 1.00 |
| verify | libjade-c | 75818 | 74061–75948 (5) |  | 1.00 |
| verify | ocaml-mldsa-native | 81268 | 80657–82850 (5) | -1534 (-1.9 %) | 1.07 |
| verify | mldsa-native-c | 82802 | 82476–87324 (5) |  | 1.09 |
| verify | nox-crypto-pq | 119070 | 118477–122139 (5) | -183 (-0.2 %) | 1.57 |
| verify | libcrux-c | 119253 | 116616–120679 (5) |  | 1.57 |
| verify | ocaml-pq | 4627264 | 4570975–4729032 (5) |  | 60.97 |

### ML-DSA-87

| operation | backend | median ticks | range over passes | OCaml overhead over its C | / pqc-libjade |
| --- | --- | ---: | ---: | ---: | ---: |
| keygen | pqc-libjade | 118004 | 115434–118272 (5) | +541 (+0.5 %) | 1.00 |
| keygen | libjade-c | 117463 | 114877–123959 (5) |  | 1.00 |
| keygen | ocaml-mldsa-native | 129703 | 129307–129949 (5) | -147 (-0.1 %) | 1.10 |
| keygen | mldsa-native-c | 129850 | 127300–130279 (5) |  | 1.10 |
| keygen | nox-crypto-pq | 193938 | 192386–194180 (5) | +2669 (+1.4 %) | 1.64 |
| keygen | libcrux-c | 191269 | 189733–193377 (5) |  | 1.62 |
| keygen | ocaml-pq | 7997968 | 7913616–8101324 (5) |  | 67.78 |
| sign | pqc-libjade | 212141 | 210267–213155 (5) | +2079 (+1.0 %) | 1.00 |
| sign | libjade-c | 210062 | 208193–216684 (5) |  | 0.99 |
| sign | ocaml-mldsa-native | 243809 | 239303–245803 (5) | +3022 (+1.3 %) | 1.15 |
| sign | mldsa-native-c | 240787 | 237957–242767 (5) |  | 1.14 |
| sign | nox-crypto-pq | 351295 | 347177–353401 (5) | +1326 (+0.4 %) | 1.66 |
| sign | libcrux-c | 349969 | 343639–352580 (5) |  | 1.65 |
| sign | ocaml-pq | 16487171 | 16265493–17795925 (5) |  | 77.72 |
| verify | pqc-libjade | 120553 | 120094–123670 (5) | +315 (+0.3 %) | 1.00 |
| verify | libjade-c | 120238 | 119634–123057 (5) |  | 1.00 |
| verify | ocaml-mldsa-native | 127967 | 127644–128180 (5) | -304 (-0.2 %) | 1.06 |
| verify | mldsa-native-c | 128271 | 127012–128802 (5) |  | 1.06 |
| verify | nox-crypto-pq | 192841 | 187724–193255 (5) | -595 (-0.3 %) | 1.60 |
| verify | libcrux-c | 193436 | 188653–194228 (5) |  | 1.60 |
| verify | ocaml-pq | 7896863 | 7790428–8008240 (5) |  | 65.51 |

### Raw data

The CSV of the run (`_bench/results.csv`): pass, scheme, backend,
operation, median ticks over 10,000 iterations.

<details>
<summary>510 rows</summary>

```
rep,scheme,backend,operation,median_cycles
1,ML-KEM-512,libcrux-c,keypair,54064
1,ML-KEM-512,libcrux-c,encaps,59475
1,ML-KEM-512,libcrux-c,decaps,74918
1,ML-KEM-512,libjade-c,keypair,11123
1,ML-KEM-512,libjade-c,encaps,12346
1,ML-KEM-512,libjade-c,decaps,16468
1,ML-KEM-512,pqc-libjade,keypair,11245
1,ML-KEM-512,pqc-libjade,encaps,12462
1,ML-KEM-512,pqc-libjade,decaps,16315
1,ML-KEM-512,nox-crypto-pq,keypair,55914
1,ML-KEM-512,nox-crypto-pq,encaps,58949
1,ML-KEM-512,nox-crypto-pq,decaps,74377
1,ML-KEM-512,ocaml-pq,keypair,843054
1,ML-KEM-512,ocaml-pq,encaps,326424
1,ML-KEM-512,ocaml-pq,decaps,507757
1,ML-KEM-768,libcrux-c,keypair,98652
1,ML-KEM-768,libcrux-c,encaps,104585
1,ML-KEM-768,libcrux-c,decaps,117280
1,ML-KEM-768,libjade-c,keypair,18986
1,ML-KEM-768,libjade-c,encaps,19829
1,ML-KEM-768,libjade-c,decaps,25580
1,ML-KEM-768,pqc-libjade,keypair,19187
1,ML-KEM-768,pqc-libjade,encaps,21011
1,ML-KEM-768,pqc-libjade,decaps,26250
1,ML-KEM-768,nox-crypto-pq,keypair,99473
1,ML-KEM-768,nox-crypto-pq,encaps,100013
1,ML-KEM-768,nox-crypto-pq,decaps,125149
1,ML-KEM-768,ocaml-pq,keypair,1452941
1,ML-KEM-768,ocaml-pq,encaps,436156
1,ML-KEM-768,ocaml-pq,decaps,695267
1,ML-KEM-1024,libcrux-c,keypair,142033
1,ML-KEM-1024,libcrux-c,encaps,146839
1,ML-KEM-1024,libcrux-c,decaps,172431
1,ML-KEM-1024,libjade-c,keypair,26955
1,ML-KEM-1024,libjade-c,encaps,28699
1,ML-KEM-1024,libjade-c,decaps,36312
1,ML-KEM-1024,pqc-libjade,keypair,27223
1,ML-KEM-1024,pqc-libjade,encaps,28771
1,ML-KEM-1024,pqc-libjade,decaps,36360
1,ML-KEM-1024,nox-crypto-pq,keypair,141780
1,ML-KEM-1024,nox-crypto-pq,encaps,139110
1,ML-KEM-1024,nox-crypto-pq,decaps,164822
1,ML-KEM-1024,ocaml-pq,keypair,2333933
1,ML-KEM-1024,ocaml-pq,encaps,605776
1,ML-KEM-1024,ocaml-pq,decaps,942327
1,ML-DSA-44,libjade-c,keygen,40195
1,ML-DSA-44,libjade-c,sign,93159
1,ML-DSA-44,libjade-c,verify,44673
1,ML-DSA-44,mldsa-native-c,keygen,45995
1,ML-DSA-44,mldsa-native-c,sign,114398
1,ML-DSA-44,mldsa-native-c,verify,49373
1,ML-DSA-44,pqc-libjade,keygen,40465
1,ML-DSA-44,pqc-libjade,sign,94744
1,ML-DSA-44,pqc-libjade,verify,45783
1,ML-DSA-44,ocaml-mldsa-native,keygen,46747
1,ML-DSA-44,ocaml-mldsa-native,sign,114562
1,ML-DSA-44,ocaml-mldsa-native,verify,49006
1,ML-DSA-44,ocaml-pq,keygen,2728294
1,ML-DSA-44,ocaml-pq,sign,7412186
1,ML-DSA-44,ocaml-pq,verify,2746809
1,ML-DSA-65,libcrux-c,keygen,121956
1,ML-DSA-65,libcrux-c,sign,262643
1,ML-DSA-65,libcrux-c,verify,119547
1,ML-DSA-65,libjade-c,keygen,74461
1,ML-DSA-65,libjade-c,sign,164953
1,ML-DSA-65,libjade-c,verify,75823
1,ML-DSA-65,mldsa-native-c,keygen,83202
1,ML-DSA-65,mldsa-native-c,sign,193592
1,ML-DSA-65,mldsa-native-c,verify,82767
1,ML-DSA-65,pqc-libjade,keygen,74687
1,ML-DSA-65,pqc-libjade,sign,165870
1,ML-DSA-65,pqc-libjade,verify,75894
1,ML-DSA-65,ocaml-mldsa-native,keygen,81865
1,ML-DSA-65,ocaml-mldsa-native,sign,193690
1,ML-DSA-65,ocaml-mldsa-native,verify,81268
1,ML-DSA-65,nox-crypto-pq,keygen,124255
1,ML-DSA-65,nox-crypto-pq,sign,262277
1,ML-DSA-65,nox-crypto-pq,verify,118477
1,ML-DSA-65,ocaml-pq,keygen,4729843
1,ML-DSA-65,ocaml-pq,sign,13021212
1,ML-DSA-65,ocaml-pq,verify,4627264
1,ML-DSA-87,libcrux-c,keygen,190007
1,ML-DSA-87,libcrux-c,sign,349684
1,ML-DSA-87,libcrux-c,verify,194029
1,ML-DSA-87,libjade-c,keygen,117923
1,ML-DSA-87,libjade-c,sign,211152
1,ML-DSA-87,libjade-c,verify,120260
1,ML-DSA-87,mldsa-native-c,keygen,130057
1,ML-DSA-87,mldsa-native-c,sign,241134
1,ML-DSA-87,mldsa-native-c,verify,128271
1,ML-DSA-87,pqc-libjade,keygen,118138
1,ML-DSA-87,pqc-libjade,sign,212141
1,ML-DSA-87,pqc-libjade,verify,120617
1,ML-DSA-87,ocaml-mldsa-native,keygen,129949
1,ML-DSA-87,ocaml-mldsa-native,sign,243882
1,ML-DSA-87,ocaml-mldsa-native,verify,127942
1,ML-DSA-87,nox-crypto-pq,keygen,193938
1,ML-DSA-87,nox-crypto-pq,sign,351295
1,ML-DSA-87,nox-crypto-pq,verify,192841
1,ML-DSA-87,ocaml-pq,keygen,7997968
1,ML-DSA-87,ocaml-pq,sign,16487171
1,ML-DSA-87,ocaml-pq,verify,7871603
2,ML-KEM-512,libcrux-c,keypair,53081
2,ML-KEM-512,libcrux-c,encaps,58284
2,ML-KEM-512,libcrux-c,decaps,73243
2,ML-KEM-512,libjade-c,keypair,10995
2,ML-KEM-512,libjade-c,encaps,12044
2,ML-KEM-512,libjade-c,decaps,16138
2,ML-KEM-512,pqc-libjade,keypair,11154
2,ML-KEM-512,pqc-libjade,encaps,12413
2,ML-KEM-512,pqc-libjade,decaps,16210
2,ML-KEM-512,nox-crypto-pq,keypair,54428
2,ML-KEM-512,nox-crypto-pq,encaps,57527
2,ML-KEM-512,nox-crypto-pq,decaps,72845
2,ML-KEM-512,ocaml-pq,keypair,820734
2,ML-KEM-512,ocaml-pq,encaps,320108
2,ML-KEM-512,ocaml-pq,decaps,499823
2,ML-KEM-768,libcrux-c,keypair,87379
2,ML-KEM-768,libcrux-c,encaps,93100
2,ML-KEM-768,libcrux-c,decaps,113275
2,ML-KEM-768,libjade-c,keypair,18566
2,ML-KEM-768,libjade-c,encaps,19374
2,ML-KEM-768,libjade-c,decaps,25482
2,ML-KEM-768,pqc-libjade,keypair,18692
2,ML-KEM-768,pqc-libjade,encaps,19845
2,ML-KEM-768,pqc-libjade,decaps,25561
2,ML-KEM-768,nox-crypto-pq,keypair,90413
2,ML-KEM-768,nox-crypto-pq,encaps,92386
2,ML-KEM-768,nox-crypto-pq,decaps,111883
2,ML-KEM-768,ocaml-pq,keypair,1414414
2,ML-KEM-768,ocaml-pq,encaps,424006
2,ML-KEM-768,ocaml-pq,decaps,683130
2,ML-KEM-1024,libcrux-c,keypair,138562
2,ML-KEM-1024,libcrux-c,encaps,143207
2,ML-KEM-1024,libcrux-c,decaps,170117
2,ML-KEM-1024,libjade-c,keypair,26319
2,ML-KEM-1024,libjade-c,encaps,28070
2,ML-KEM-1024,libjade-c,decaps,35545
2,ML-KEM-1024,pqc-libjade,keypair,26632
2,ML-KEM-1024,pqc-libjade,encaps,28233
2,ML-KEM-1024,pqc-libjade,decaps,36022
2,ML-KEM-1024,nox-crypto-pq,keypair,139976
2,ML-KEM-1024,nox-crypto-pq,encaps,136214
2,ML-KEM-1024,nox-crypto-pq,decaps,162127
2,ML-KEM-1024,ocaml-pq,keypair,2306651
2,ML-KEM-1024,ocaml-pq,encaps,601695
2,ML-KEM-1024,ocaml-pq,decaps,938074
2,ML-DSA-44,libjade-c,keygen,40170
2,ML-DSA-44,libjade-c,sign,93106
2,ML-DSA-44,libjade-c,verify,44860
2,ML-DSA-44,mldsa-native-c,keygen,45901
2,ML-DSA-44,mldsa-native-c,sign,114240
2,ML-DSA-44,mldsa-native-c,verify,49171
2,ML-DSA-44,pqc-libjade,keygen,40597
2,ML-DSA-44,pqc-libjade,sign,94232
2,ML-DSA-44,pqc-libjade,verify,45540
2,ML-DSA-44,ocaml-mldsa-native,keygen,46768
2,ML-DSA-44,ocaml-mldsa-native,sign,115484
2,ML-DSA-44,ocaml-mldsa-native,verify,48874
2,ML-DSA-44,ocaml-pq,keygen,2723722
2,ML-DSA-44,ocaml-pq,sign,7475505
2,ML-DSA-44,ocaml-pq,verify,2720685
2,ML-DSA-65,libcrux-c,keygen,120575
2,ML-DSA-65,libcrux-c,sign,255110
2,ML-DSA-65,libcrux-c,verify,116616
2,ML-DSA-65,libjade-c,keygen,72650
2,ML-DSA-65,libjade-c,sign,161954
2,ML-DSA-65,libjade-c,verify,74061
2,ML-DSA-65,mldsa-native-c,keygen,80702
2,ML-DSA-65,mldsa-native-c,sign,192165
2,ML-DSA-65,mldsa-native-c,verify,82476
2,ML-DSA-65,pqc-libjade,keygen,72911
2,ML-DSA-65,pqc-libjade,sign,163077
2,ML-DSA-65,pqc-libjade,verify,74358
2,ML-DSA-65,ocaml-mldsa-native,keygen,81388
2,ML-DSA-65,ocaml-mldsa-native,sign,191629
2,ML-DSA-65,ocaml-mldsa-native,verify,80657
2,ML-DSA-65,nox-crypto-pq,keygen,122525
2,ML-DSA-65,nox-crypto-pq,sign,260636
2,ML-DSA-65,nox-crypto-pq,verify,119070
2,ML-DSA-65,ocaml-pq,keygen,4664989
2,ML-DSA-65,ocaml-pq,sign,12942709
2,ML-DSA-65,ocaml-pq,verify,4570975
2,ML-DSA-87,libcrux-c,keygen,189733
2,ML-DSA-87,libcrux-c,sign,343639
2,ML-DSA-87,libcrux-c,verify,188653
2,ML-DSA-87,libjade-c,keygen,114877
2,ML-DSA-87,libjade-c,sign,208193
2,ML-DSA-87,libjade-c,verify,119634
2,ML-DSA-87,mldsa-native-c,keygen,127300
2,ML-DSA-87,mldsa-native-c,sign,237957
2,ML-DSA-87,mldsa-native-c,verify,127012
2,ML-DSA-87,pqc-libjade,keygen,115434
2,ML-DSA-87,pqc-libjade,sign,210267
2,ML-DSA-87,pqc-libjade,verify,120094
2,ML-DSA-87,ocaml-mldsa-native,keygen,129307
2,ML-DSA-87,ocaml-mldsa-native,sign,239303
2,ML-DSA-87,ocaml-mldsa-native,verify,127644
2,ML-DSA-87,nox-crypto-pq,keygen,192386
2,ML-DSA-87,nox-crypto-pq,sign,347177
2,ML-DSA-87,nox-crypto-pq,verify,187724
2,ML-DSA-87,ocaml-pq,keygen,7913616
2,ML-DSA-87,ocaml-pq,sign,16265493
2,ML-DSA-87,ocaml-pq,verify,7790428
3,ML-KEM-512,libcrux-c,keypair,53905
3,ML-KEM-512,libcrux-c,encaps,59865
3,ML-KEM-512,libcrux-c,decaps,73637
3,ML-KEM-512,libjade-c,keypair,10830
3,ML-KEM-512,libjade-c,encaps,12092
3,ML-KEM-512,libjade-c,decaps,16142
3,ML-KEM-512,pqc-libjade,keypair,12103
3,ML-KEM-512,pqc-libjade,encaps,13390
3,ML-KEM-512,pqc-libjade,decaps,17544
3,ML-KEM-512,nox-crypto-pq,keypair,54606
3,ML-KEM-512,nox-crypto-pq,encaps,57763
3,ML-KEM-512,nox-crypto-pq,decaps,72895
3,ML-KEM-512,ocaml-pq,keypair,827409
3,ML-KEM-512,ocaml-pq,encaps,321375
3,ML-KEM-512,ocaml-pq,decaps,504389
3,ML-KEM-768,libcrux-c,keypair,89349
3,ML-KEM-768,libcrux-c,encaps,93925
3,ML-KEM-768,libcrux-c,decaps,114081
3,ML-KEM-768,libjade-c,keypair,18941
3,ML-KEM-768,libjade-c,encaps,19390
3,ML-KEM-768,libjade-c,decaps,25524
3,ML-KEM-768,pqc-libjade,keypair,18732
3,ML-KEM-768,pqc-libjade,encaps,19843
3,ML-KEM-768,pqc-libjade,decaps,25594
3,ML-KEM-768,nox-crypto-pq,keypair,90070
3,ML-KEM-768,nox-crypto-pq,encaps,92981
3,ML-KEM-768,nox-crypto-pq,decaps,113053
3,ML-KEM-768,ocaml-pq,keypair,1414349
3,ML-KEM-768,ocaml-pq,encaps,426538
3,ML-KEM-768,ocaml-pq,decaps,685663
3,ML-KEM-1024,libcrux-c,keypair,138915
3,ML-KEM-1024,libcrux-c,encaps,144218
3,ML-KEM-1024,libcrux-c,decaps,173101
3,ML-KEM-1024,libjade-c,keypair,26930
3,ML-KEM-1024,libjade-c,encaps,28797
3,ML-KEM-1024,libjade-c,decaps,36325
3,ML-KEM-1024,pqc-libjade,keypair,29705
3,ML-KEM-1024,pqc-libjade,encaps,32726
3,ML-KEM-1024,pqc-libjade,decaps,41482
3,ML-KEM-1024,nox-crypto-pq,keypair,144057
3,ML-KEM-1024,nox-crypto-pq,encaps,138670
3,ML-KEM-1024,nox-crypto-pq,decaps,164661
3,ML-KEM-1024,ocaml-pq,keypair,2343376
3,ML-KEM-1024,ocaml-pq,encaps,607561
3,ML-KEM-1024,ocaml-pq,decaps,958488
3,ML-DSA-44,libjade-c,keygen,40261
3,ML-DSA-44,libjade-c,sign,94130
3,ML-DSA-44,libjade-c,verify,45400
3,ML-DSA-44,mldsa-native-c,keygen,47202
3,ML-DSA-44,mldsa-native-c,sign,115820
3,ML-DSA-44,mldsa-native-c,verify,49501
3,ML-DSA-44,pqc-libjade,keygen,41372
3,ML-DSA-44,pqc-libjade,sign,95357
3,ML-DSA-44,pqc-libjade,verify,45567
3,ML-DSA-44,ocaml-mldsa-native,keygen,46930
3,ML-DSA-44,ocaml-mldsa-native,sign,116177
3,ML-DSA-44,ocaml-mldsa-native,verify,49124
3,ML-DSA-44,ocaml-pq,keygen,2798748
3,ML-DSA-44,ocaml-pq,sign,7458874
3,ML-DSA-44,ocaml-pq,verify,2735888
3,ML-DSA-65,libcrux-c,keygen,120679
3,ML-DSA-65,libcrux-c,sign,261008
3,ML-DSA-65,libcrux-c,verify,120679
3,ML-DSA-65,libjade-c,keygen,72890
3,ML-DSA-65,libjade-c,sign,164048
3,ML-DSA-65,libjade-c,verify,75818
3,ML-DSA-65,mldsa-native-c,keygen,81285
3,ML-DSA-65,mldsa-native-c,sign,193215
3,ML-DSA-65,mldsa-native-c,verify,82834
3,ML-DSA-65,pqc-libjade,keygen,75024
3,ML-DSA-65,pqc-libjade,sign,165754
3,ML-DSA-65,pqc-libjade,verify,75873
3,ML-DSA-65,ocaml-mldsa-native,keygen,82040
3,ML-DSA-65,ocaml-mldsa-native,sign,195276
3,ML-DSA-65,ocaml-mldsa-native,verify,82471
3,ML-DSA-65,nox-crypto-pq,keygen,125854
3,ML-DSA-65,nox-crypto-pq,sign,262661
3,ML-DSA-65,nox-crypto-pq,verify,120061
3,ML-DSA-65,ocaml-pq,keygen,4850640
3,ML-DSA-65,ocaml-pq,sign,14159204
3,ML-DSA-65,ocaml-pq,verify,4729032
3,ML-DSA-87,libcrux-c,keygen,191269
3,ML-DSA-87,libcrux-c,sign,352580
3,ML-DSA-87,libcrux-c,verify,193436
3,ML-DSA-87,libjade-c,keygen,123959
3,ML-DSA-87,libjade-c,sign,216684
3,ML-DSA-87,libjade-c,verify,123057
3,ML-DSA-87,mldsa-native-c,keygen,130279
3,ML-DSA-87,mldsa-native-c,sign,242767
3,ML-DSA-87,mldsa-native-c,verify,128802
3,ML-DSA-87,pqc-libjade,keygen,118272
3,ML-DSA-87,pqc-libjade,sign,212172
3,ML-DSA-87,pqc-libjade,verify,120416
3,ML-DSA-87,ocaml-mldsa-native,keygen,129768
3,ML-DSA-87,ocaml-mldsa-native,sign,245803
3,ML-DSA-87,ocaml-mldsa-native,verify,128180
3,ML-DSA-87,nox-crypto-pq,keygen,194180
3,ML-DSA-87,nox-crypto-pq,sign,351226
3,ML-DSA-87,nox-crypto-pq,verify,193255
3,ML-DSA-87,ocaml-pq,keygen,8101324
3,ML-DSA-87,ocaml-pq,sign,17795925
3,ML-DSA-87,ocaml-pq,verify,8008240
4,ML-KEM-512,libcrux-c,keypair,53920
4,ML-KEM-512,libcrux-c,encaps,59414
4,ML-KEM-512,libcrux-c,decaps,75904
4,ML-KEM-512,libjade-c,keypair,11133
4,ML-KEM-512,libjade-c,encaps,12329
4,ML-KEM-512,libjade-c,decaps,16236
4,ML-KEM-512,pqc-libjade,keypair,11271
4,ML-KEM-512,pqc-libjade,encaps,12702
4,ML-KEM-512,pqc-libjade,decaps,16664
4,ML-KEM-512,nox-crypto-pq,keypair,55605
4,ML-KEM-512,nox-crypto-pq,encaps,59256
4,ML-KEM-512,nox-crypto-pq,decaps,74445
4,ML-KEM-512,ocaml-pq,keypair,839274
4,ML-KEM-512,ocaml-pq,encaps,321837
4,ML-KEM-512,ocaml-pq,decaps,506762
4,ML-KEM-768,libcrux-c,keypair,89247
4,ML-KEM-768,libcrux-c,encaps,95911
4,ML-KEM-768,libcrux-c,decaps,116870
4,ML-KEM-768,libjade-c,keypair,18951
4,ML-KEM-768,libjade-c,encaps,19939
4,ML-KEM-768,libjade-c,decaps,26195
4,ML-KEM-768,pqc-libjade,keypair,19644
4,ML-KEM-768,pqc-libjade,encaps,20520
4,ML-KEM-768,pqc-libjade,decaps,26272
4,ML-KEM-768,nox-crypto-pq,keypair,92521
4,ML-KEM-768,nox-crypto-pq,encaps,94796
4,ML-KEM-768,nox-crypto-pq,decaps,114398
4,ML-KEM-768,ocaml-pq,keypair,1446703
4,ML-KEM-768,ocaml-pq,encaps,432051
4,ML-KEM-768,ocaml-pq,decaps,695486
4,ML-KEM-1024,libcrux-c,keypair,140554
4,ML-KEM-1024,libcrux-c,encaps,146916
4,ML-KEM-1024,libcrux-c,decaps,172463
4,ML-KEM-1024,libjade-c,keypair,26919
4,ML-KEM-1024,libjade-c,encaps,28716
4,ML-KEM-1024,libjade-c,decaps,36430
4,ML-KEM-1024,pqc-libjade,keypair,27231
4,ML-KEM-1024,pqc-libjade,encaps,28801
4,ML-KEM-1024,pqc-libjade,decaps,36426
4,ML-KEM-1024,nox-crypto-pq,keypair,143213
4,ML-KEM-1024,nox-crypto-pq,encaps,139242
4,ML-KEM-1024,nox-crypto-pq,decaps,165014
4,ML-KEM-1024,ocaml-pq,keypair,2353309
4,ML-KEM-1024,ocaml-pq,encaps,611887
4,ML-KEM-1024,ocaml-pq,decaps,955112
4,ML-DSA-44,libjade-c,keygen,40393
4,ML-DSA-44,libjade-c,sign,94588
4,ML-DSA-44,libjade-c,verify,45821
4,ML-DSA-44,mldsa-native-c,keygen,47024
4,ML-DSA-44,mldsa-native-c,sign,115469
4,ML-DSA-44,mldsa-native-c,verify,50117
4,ML-DSA-44,pqc-libjade,keygen,41308
4,ML-DSA-44,pqc-libjade,sign,95603
4,ML-DSA-44,pqc-libjade,verify,45599
4,ML-DSA-44,ocaml-mldsa-native,keygen,46830
4,ML-DSA-44,ocaml-mldsa-native,sign,116315
4,ML-DSA-44,ocaml-mldsa-native,verify,49010
4,ML-DSA-44,ocaml-pq,keygen,2743148
4,ML-DSA-44,ocaml-pq,sign,7497610
4,ML-DSA-44,ocaml-pq,verify,2764960
4,ML-DSA-65,libcrux-c,keygen,121307
4,ML-DSA-65,libcrux-c,sign,261785
4,ML-DSA-65,libcrux-c,verify,119160
4,ML-DSA-65,libjade-c,keygen,73133
4,ML-DSA-65,libjade-c,sign,164119
4,ML-DSA-65,libjade-c,verify,75794
4,ML-DSA-65,mldsa-native-c,keygen,86665
4,ML-DSA-65,mldsa-native-c,sign,216125
4,ML-DSA-65,mldsa-native-c,verify,87324
4,ML-DSA-65,pqc-libjade,keygen,76860
4,ML-DSA-65,pqc-libjade,sign,169867
4,ML-DSA-65,pqc-libjade,verify,77992
4,ML-DSA-65,ocaml-mldsa-native,keygen,84064
4,ML-DSA-65,ocaml-mldsa-native,sign,196952
4,ML-DSA-65,ocaml-mldsa-native,verify,82850
4,ML-DSA-65,nox-crypto-pq,keygen,125678
4,ML-DSA-65,nox-crypto-pq,sign,268696
4,ML-DSA-65,nox-crypto-pq,verify,122139
4,ML-DSA-65,ocaml-pq,keygen,4778321
4,ML-DSA-65,ocaml-pq,sign,13179934
4,ML-DSA-65,ocaml-pq,verify,4597367
4,ML-DSA-87,libcrux-c,keygen,191466
4,ML-DSA-87,libcrux-c,sign,350332
4,ML-DSA-87,libcrux-c,verify,192969
4,ML-DSA-87,libjade-c,keygen,115375
4,ML-DSA-87,libjade-c,sign,209696
4,ML-DSA-87,libjade-c,verify,120076
4,ML-DSA-87,mldsa-native-c,keygen,127725
4,ML-DSA-87,mldsa-native-c,sign,239465
4,ML-DSA-87,mldsa-native-c,verify,127688
4,ML-DSA-87,pqc-libjade,keygen,117966
4,ML-DSA-87,pqc-libjade,sign,212032
4,ML-DSA-87,pqc-libjade,verify,123670
4,ML-DSA-87,ocaml-mldsa-native,keygen,129555
4,ML-DSA-87,ocaml-mldsa-native,sign,241136
4,ML-DSA-87,ocaml-mldsa-native,verify,128076
4,ML-DSA-87,nox-crypto-pq,keygen,194108
4,ML-DSA-87,nox-crypto-pq,sign,351873
4,ML-DSA-87,nox-crypto-pq,verify,192975
4,ML-DSA-87,ocaml-pq,keygen,7974051
4,ML-DSA-87,ocaml-pq,sign,16441876
4,ML-DSA-87,ocaml-pq,verify,7896863
5,ML-KEM-512,libcrux-c,keypair,53458
5,ML-KEM-512,libcrux-c,encaps,58955
5,ML-KEM-512,libcrux-c,decaps,74307
5,ML-KEM-512,libjade-c,keypair,10888
5,ML-KEM-512,libjade-c,encaps,12285
5,ML-KEM-512,libjade-c,decaps,16148
5,ML-KEM-512,pqc-libjade,keypair,10983
5,ML-KEM-512,pqc-libjade,encaps,12338
5,ML-KEM-512,pqc-libjade,decaps,16234
5,ML-KEM-512,nox-crypto-pq,keypair,54734
5,ML-KEM-512,nox-crypto-pq,encaps,58252
5,ML-KEM-512,nox-crypto-pq,decaps,74011
5,ML-KEM-512,ocaml-pq,keypair,829140
5,ML-KEM-512,ocaml-pq,encaps,323617
5,ML-KEM-512,ocaml-pq,decaps,504664
5,ML-KEM-768,libcrux-c,keypair,89139
5,ML-KEM-768,libcrux-c,encaps,94481
5,ML-KEM-768,libcrux-c,decaps,115227
5,ML-KEM-768,libjade-c,keypair,18939
5,ML-KEM-768,libjade-c,encaps,19911
5,ML-KEM-768,libjade-c,decaps,26124
5,ML-KEM-768,pqc-libjade,keypair,19120
5,ML-KEM-768,pqc-libjade,encaps,19894
5,ML-KEM-768,pqc-libjade,decaps,25612
5,ML-KEM-768,nox-crypto-pq,keypair,91288
5,ML-KEM-768,nox-crypto-pq,encaps,93267
5,ML-KEM-768,nox-crypto-pq,decaps,113411
5,ML-KEM-768,ocaml-pq,keypair,1426446
5,ML-KEM-768,ocaml-pq,encaps,427706
5,ML-KEM-768,ocaml-pq,decaps,688859
5,ML-KEM-1024,libcrux-c,keypair,139988
5,ML-KEM-1024,libcrux-c,encaps,144954
5,ML-KEM-1024,libcrux-c,decaps,170048
5,ML-KEM-1024,libjade-c,keypair,27172
5,ML-KEM-1024,libjade-c,encaps,28781
5,ML-KEM-1024,libjade-c,decaps,36276
5,ML-KEM-1024,pqc-libjade,keypair,27223
5,ML-KEM-1024,pqc-libjade,encaps,28776
5,ML-KEM-1024,pqc-libjade,decaps,36569
5,ML-KEM-1024,nox-crypto-pq,keypair,140435
5,ML-KEM-1024,nox-crypto-pq,encaps,137487
5,ML-KEM-1024,nox-crypto-pq,decaps,164328
5,ML-KEM-1024,ocaml-pq,keypair,2348405
5,ML-KEM-1024,ocaml-pq,encaps,608156
5,ML-KEM-1024,ocaml-pq,decaps,950605
5,ML-DSA-44,libjade-c,keygen,40956
5,ML-DSA-44,libjade-c,sign,94591
5,ML-DSA-44,libjade-c,verify,45825
5,ML-DSA-44,mldsa-native-c,keygen,46922
5,ML-DSA-44,mldsa-native-c,sign,115995
5,ML-DSA-44,mldsa-native-c,verify,49989
5,ML-DSA-44,pqc-libjade,keygen,41041
5,ML-DSA-44,pqc-libjade,sign,94847
5,ML-DSA-44,pqc-libjade,verify,45512
5,ML-DSA-44,ocaml-mldsa-native,keygen,46766
5,ML-DSA-44,ocaml-mldsa-native,sign,114859
5,ML-DSA-44,ocaml-mldsa-native,verify,48984
5,ML-DSA-44,ocaml-pq,keygen,2748947
5,ML-DSA-44,ocaml-pq,sign,7504447
5,ML-DSA-44,ocaml-pq,verify,2766633
5,ML-DSA-65,libcrux-c,keygen,120437
5,ML-DSA-65,libcrux-c,sign,261471
5,ML-DSA-65,libcrux-c,verify,119253
5,ML-DSA-65,libjade-c,keygen,74713
5,ML-DSA-65,libjade-c,sign,164617
5,ML-DSA-65,libjade-c,verify,75948
5,ML-DSA-65,mldsa-native-c,keygen,81413
5,ML-DSA-65,mldsa-native-c,sign,195140
5,ML-DSA-65,mldsa-native-c,verify,82802
5,ML-DSA-65,pqc-libjade,keygen,74693
5,ML-DSA-65,pqc-libjade,sign,165291
5,ML-DSA-65,pqc-libjade,verify,75902
5,ML-DSA-65,ocaml-mldsa-native,keygen,83167
5,ML-DSA-65,ocaml-mldsa-native,sign,194453
5,ML-DSA-65,ocaml-mldsa-native,verify,81138
5,ML-DSA-65,nox-crypto-pq,keygen,122334
5,ML-DSA-65,nox-crypto-pq,sign,262984
5,ML-DSA-65,nox-crypto-pq,verify,118684
5,ML-DSA-65,ocaml-pq,keygen,4711506
5,ML-DSA-65,ocaml-pq,sign,13004194
5,ML-DSA-65,ocaml-pq,verify,4640242
5,ML-DSA-87,libcrux-c,keygen,193377
5,ML-DSA-87,libcrux-c,sign,349969
5,ML-DSA-87,libcrux-c,verify,194228
5,ML-DSA-87,libjade-c,keygen,117463
5,ML-DSA-87,libjade-c,sign,210062
5,ML-DSA-87,libjade-c,verify,120238
5,ML-DSA-87,mldsa-native-c,keygen,129850
5,ML-DSA-87,mldsa-native-c,sign,240787
5,ML-DSA-87,mldsa-native-c,verify,128570
5,ML-DSA-87,pqc-libjade,keygen,118004
5,ML-DSA-87,pqc-libjade,sign,213155
5,ML-DSA-87,pqc-libjade,verify,120553
5,ML-DSA-87,ocaml-mldsa-native,keygen,129703
5,ML-DSA-87,ocaml-mldsa-native,sign,243809
5,ML-DSA-87,ocaml-mldsa-native,verify,127967
5,ML-DSA-87,nox-crypto-pq,keygen,193712
5,ML-DSA-87,nox-crypto-pq,sign,353401
5,ML-DSA-87,nox-crypto-pq,verify,192152
5,ML-DSA-87,ocaml-pq,keygen,8056063
5,ML-DSA-87,ocaml-pq,sign,16610346
5,ML-DSA-87,ocaml-pq,verify,7902058
```

</details>

## Analysis

**Ranking of the OCaml libraries.** pqc-libjade is the fastest on every
operation. ocaml-mldsa-native is 1.06–1.22× its time (ML-DSA only);
nox-crypto-pq 4.4–5.2× on ML-KEM (portable C) and 1.57–1.66× on ML-DSA
(AVX2); ocaml-pq, pure OCaml, 21–86× on ML-KEM and 60–79× on ML-DSA.

**OCaml overhead.** Within a few percent for every binding, and mostly
inside the spread of the passes:

- pqc-libjade: +0.1 % to +2.3 %; the largest absolute costs are in key
  generation (up to +1,560 ticks, ML-DSA-65), consistent with allocating
  the keys (over 2 KB, so directly in the major heap). A 200-iteration
  trial had shown +17 % on ML-KEM-768 keypair: noise.
- ocaml-mldsa-native: −1.9 % to +1.3 %. A one-pass, 100-iteration trial had
  shown +12–13 % on ML-DSA-87 sign and verify: noise.
- nox-crypto-pq: +0.4 % to +3.0 % on key generation and ML-DSA signing,
  −0.2 % and −0.3 % on ML-DSA verification, and −0.4 % to −4.5 % on ML-KEM
  encapsulation and decapsulation, the most at 1024.

**C ranking (pure speed, as the bindings build their code).** libjade-c
first everywhere; mldsa-native-c 1.07–1.23× on ML-DSA (signing the
furthest behind, verification the closest); libcrux-c 1.57–1.67× on ML-DSA
and 4.5–5.2× on ML-KEM. The ML-KEM figure is libcrux's portable build,
the only one nox-crypto-pq uses: libcrux's AVX2 ML-KEM was not measured.
mldsa-native is measured with Nitrokey's flags (`-mavx2 -mbmi2`), not the
`-march=x86-64-v3` of libjade's own benchmark, and at the commit Nitrokey
vendors.

## Open questions

- **nox-crypto-pq faster than its C on ML-KEM-1024.** Encapsulation
  136,214–139,242 ticks through OCaml against 143,207–146,916 for
  libcrux-c: the pass ranges do not overlap, so it is not pass-to-pass
  noise. Same source, same compile command; the difference left is the
  link (a `dlopen`ed shared library with `-Bsymbolic` against the static
  link of the OCaml program) and the buffers (`bench.c`'s 32-byte-aligned
  heap buffers against OCaml strings). Unverified. To settle it: link the
  libcrux-c objects statically into a copy of `bench.c` and compare, and/or
  `perf stat` both (instructions, cycles, cache and branch misses).
- **Frequency.** The governor was `powersave` with turbo on, so ticks
  mix work and clock speed; differences of a few percent are not
  conclusive. A rerun with the `performance` governor and turbo off (root
  needed) would give firmer overhead figures.
- Not covered: SLH-DSA (no libjade counterpart yet), mlkem-native and
  pq-crystals (no OCaml binding here; libjade's own `make report` measures
  them), libcrux's AVX2 ML-KEM.
