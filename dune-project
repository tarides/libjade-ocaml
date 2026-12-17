(lang dune 3.17)

(name pqc)

(generate_opam_files true)

(source
 (github cuihtlauac/pqc-ocaml))

(authors "Cuihtlauac ALVARADO <cuihtlauac@tarides.com>")

(maintainers "Cuihtlauac ALVARADO <cuihtlauac@tarides.com>")

(license ISC)

(package
 (name pqc)
 (synopsis "Post-quantum cryptography for OCaml: the shared interface")
 (description
  "The module types that every pqc backend implements: ML-KEM (FIPS 203), with the interface of the opam package mlkem. Backends are separate packages, such as pqc-libjade.")
 (depends
  (ocaml
   (>= 4.14))))

(package
 (name pqc-libjade)
 (synopsis "ML-KEM (FIPS 203) for OCaml on x86-64, from libjade's verified assembly")
 (description
  "Bindings to libjade's ML-KEM-512, -768 and -1024 for x86-64 with AVX2, whose functional correctness and memory safety are proved in EasyCrypt and whose constant-time behaviour is checked by jasmin-ct. The assembly is vendored unmodified from a pinned upstream commit. Implements the pqc interface.")
 (license "ISC AND (CC0-1.0 OR Apache-2.0)")
 (depends
  (ocaml
   (>= 4.14))
  (pqc
   (= :version))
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
    (>= 0.2.1)))))
