(lang dune 3.17)

(name pqc-libjade)

(generate_opam_files true)

(source
 (github tarides/libjade-ocaml))

(authors "Cuihtlauac ALVARADO <cuihtlauac@tarides.com>")

(maintainers "Cuihtlauac ALVARADO <cuihtlauac@tarides.com>")

(license ISC)

(package
 (name pqc-libjade)
 (synopsis "OCaml bindings to libjade: verified post-quantum cryptography on x86-64")
 (description
  "Bindings to libjade's ML-KEM-512, -768 and -1024 (FIPS 203) and ML-DSA-44, -65 and -87 (FIPS 204) for x86-64 with AVX2. The assembly is compiled from Jasmin code proved in EasyCrypt to be memory safe and, for key generation, encapsulation, decapsulation, signing and verification, functionally correct (the standalone ML-KEM key checks and the exported ML-DSA functions are outside the correctness proofs; the compilation is covered by the Jasmin compiler's Rocq proof only in part), and checked by jasmin-ct to be constant time up to libjade's declassifications. It is vendored unmodified from a pinned upstream commit. The modules use the names and output orders of FIPS 203 and FIPS 204, and otherwise follow the opam packages mlkem and mldsa.")
 (license "ISC AND (CC0-1.0 OR Apache-2.0)")
 (depends
  (ocaml
   (>= 4.14))
  (alcotest :with-test)
  (yojson
   (and
    :with-test
    (>= 2.0)))
  (ohex :with-test)
  (mirage-crypto-rng
   (and
    :with-test
    (>= 1.0)))
  (mlkem
   (and
    :with-test
    (>= 0.2.1)))
  (mldsa
   (and
    :with-test
    (>= 0.2.1)))))
