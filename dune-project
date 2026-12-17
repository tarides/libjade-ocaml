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
  "Bindings to libjade's ML-KEM-512, -768 and -1024 (FIPS 203) and ML-DSA-44, -65 and -87 (FIPS 204) for x86-64 with AVX2, whose functional correctness and memory safety are proved in EasyCrypt and whose constant-time behaviour is checked by jasmin-ct. The assembly is vendored unmodified from a pinned upstream commit. The ML-KEM modules have the interface of the opam package mlkem; the ML-DSA modules follow the opam package mldsa, with the key names of FIPS 204.")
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
