# libjade-ocaml

OCaml bindings to [libjade](https://github.com/formosa-crypto/formosa-libjade),
Formosa Crypto's verified post-quantum cryptography for x86-64, with every
unproved component written down.

The opam package `libjade` (module `Libjade`) provides ML-KEM-512, -768 and
-1024 (FIPS 203) and ML-DSA-44, -65 and -87 (FIPS 204) from libjade's
assembly. It is compiled from Jasmin code proved in EasyCrypt to be memory
safe and, for key generation, encapsulation, decapsulation, signing and
verification, functionally correct against the standards (the standalone
ML-KEM key checks and the exported ML-DSA functions are outside the
correctness proofs, and the compilation to assembly is covered by the Jasmin
compiler's Rocq proof only in part), and checked by `jasmin-ct` to be constant
time up to the declassifications libjade lists. The assembly is vendored
unmodified from a pinned commit (`src/libjade/VENDOR.md`).

Each ML-KEM module has type `Libjade.Ml_kem.S` and each ML-DSA module
`Libjade.Ml_dsa.S`. Both name things as FIPS 203 and FIPS 204 do (see
[Design decisions](#design-decisions)) and otherwise follow the opam packages
[`mlkem` and `mldsa`](https://github.com/thevilledev/ocaml-pq), plus
`backend` and `available`.

The design and the plan are in the document "Verified post-quantum bindings
for OCaml". [`REGISTER.md`](REGISTER.md) lists what the binding trusts and the
evidence for each entry.

This is not a FIPS 140 validated module.

## Status

ML-KEM and ML-DSA are bound, with their test evidence and the trusted base
register. Nothing in this repository is proved yet. Still to come:

- SLH-DSA (FIPS 205), once libjade merges it;
- a Rocq specification of FIPS 203 (`Spec.v`) and proofs of the stubs against it.

## Use

```ocaml
let () =
  Mirage_crypto_rng_unix.use_default ();
  (* random n must return n cryptographically secure random bytes *)
  let random n = Mirage_crypto_rng.generate n in
  let module K = Libjade.Mlkem768 in
  assert (K.available ());
  let ek, dk = K.generate ~random () in
  let k, c = K.encapsulate ~random ek in
  assert (
    K.shared_secret_key_to_octets k
    = K.shared_secret_key_to_octets (K.decapsulate dk c));
  let module S = Libjade.Mldsa65 in
  let pk, sk = S.generate ~random () in
  let message = "hello" and context = "example" in
  match S.sign ~context ~random sk ~message with
  | Ok signature -> assert (S.verify ~context pk ~message signature)
  | Error e -> failwith (Format.asprintf "%a" S.pp_error e)
```

(`test/readme_example.ml` is this example, compiled and run by `dune runtest`.)

The package needs x86-64 with AVX2, BMI1, BMI2 and POPCNT, and an operating
system that enables AVX state; `available ()` says whether it can run. It does
not run on MirageOS/Solo5, which does not enable AVX for its guests.

libjade needs large stacks: up to 165 KiB to sign with ML-DSA-87, 96 KiB to
verify, 24 KiB for ML-KEM (the table is in `Libjade`'s documentation).
Call it on a thread whose stack is larger than that (glibc's default is 8 MB,
musl's only 128 KiB): on a smaller one, the process crashes on the stack's
guard page.

Each call into libjade holds the OCaml runtime until it returns, and ML-DSA
hashes the whole message in that call: bound the size of untrusted messages.
Keys and shared secrets are OCaml strings, which nothing erases.

## Design decisions

**FIPS names and output orders, strictly.** The modules use the terms of FIPS
203 and FIPS 204, and return pairs in the order of their algorithms, even
where the opam packages `mlkem` and `mldsa` (ocaml-pq) do otherwise:

| | FIPS 203 / 204 | This binding | `mlkem` / `mldsa` |
| --- | --- | --- | --- |
| ML-KEM keys | encapsulation key, decapsulation key | `encapsulation_key`, `decapsulation_key` | same |
| ML-KEM shared key | shared secret key K | `shared_secret_key` | `shared_secret` |
| ML-KEM.KeyGen | returns (ek, dk) | `generate` returns `(ek, dk)` | `(dk, ek)` |
| ML-KEM.Encaps | returns (K, c) | `encapsulate` returns `(k, c)` | `(c, k)` |
| ML-DSA keys | public key, private key | `public_key`, `private_key` | `verification_key`, `signing_key` |
| ML-DSA.KeyGen | returns (pk, sk) | `generate` returns `(pk, sk)` | `(sk, pk)` |

The standards are the one reference that every implementation shares, and
code that reads like them is easier to check against them. FIPS 203 avoids
"public key" and "private key" for ML-KEM; FIPS 204 uses them for ML-DSA; each
module follows its own standard.

The price: these modules do not drop in where `mlkem`'s interface is
expected. `hpke`'s ML-KEM functor uses only `shared_secret` and `encapsulate`;
a functor gives it `mlkem`'s names and order (`test/test_api.ml` applies it to
`hpke`'s module type). `generate` keeps FIPS 203's order, and `error` is a
distinct type, with one more constructor, `Rng_failure`, that only the views
below return:

```ocaml
module Mlkem_names (K : Libjade.Ml_kem.S) = struct
  include K
  type shared_secret = K.shared_secret_key
  let shared_secret_to_octets = K.shared_secret_key_to_octets
  let encapsulate ~random ek = let k, c = K.encapsulate ~random ek in (c, k)
end
```

**Views under each standard's names.** Beside these modules, `Libjade.Fips`
and `Libjade.Native` show the same six parameter sets under the names of a
standard, operation names included, with arguments and results in its order.
Both are functors over a random generator, `Libjade.RNG`, applied once:

```ocaml
module Rng = struct
  let generate n =
    match Mirage_crypto_rng.generate n with
    | s -> Some s
    | exception _ -> None (* for instance, not seeded *)
end

module Fips = Libjade.Fips (Rng)

let () =
  Mirage_crypto_rng_unix.use_default ();
  match Fips.Mlkem768.keygen () with
  | Ok (ek, dk) -> ignore (ek, dk)
  | Error e -> Format.eprintf "%a@." Fips.Mlkem768.pp_error e
```

| | `Libjade.Fips` (FIPS 203 / 204) | `Libjade.Native` (NIST `api.h`, libjade, mlkem-native, mldsa-native, liboqs) |
| --- | --- | --- |
| ML-KEM keys | `encapsulation_key`, `decapsulation_key` | `public_key`, `secret_key` |
| ML-KEM operations | `keygen ()` → `(ek, dk)`, `encaps ek` → `(k, c)`, `decaps dk c` | `keypair ()` → `(pk, sk)`, `enc pk` → `(ct, ss)`, `dec ct sk` |
| ML-DSA keys | `public_key`, `private_key` | `public_key`, `secret_key` |
| ML-DSA operations | `keygen ()`, `sign sk ~message`, `verify pk ~message sigma`, `sign_deterministic` | `keypair ()`, `signature ~message sk`, `verify sig ~message pk` |
| Deterministic (`Libjade_for_testing`) | `keygen_internal ~d ~z`, `encaps_internal ~m`, `decaps_internal`; `keygen_internal ~xi`, `sign ~rnd` | `keypair_derand ~coins`, `enc_derand ~coins`, `dec`; `keypair_internal ~seed`, `signature ~rnd` |

A common interface between the OCaml ML-KEM and ML-DSA libraries should be
a standard, de jure or de facto, rather than one library's choices; these
views are this package's side of that. Each view shares its types with the
module it shows, so a key made through one serves in the others
(`test/test_views.ml`). Where the two standards disagree on the order of a
result, each view follows its own. FIPS 203's overview (Section 3) writes
`(c, K)` for ML-KEM.Encaps, but its Algorithms 17 and 20 return `(K, c)`, and
the FIPS view follows the algorithms. `api.h` has no deterministic signing,
so the native view has none.

Neither standard lets the caller pass randomness. FIPS 203 and FIPS 204 have
the cryptographic module generate it, with an approved RBG, and keep the
derandomized internal functions for testing; `api.h`'s functions call a
`randombytes` that the application links in once. So the views draw from the
generator they are applied to: key generation, encapsulation and signing
take no randomness argument and return a `result`, with `Error Rng_failure`
(FIPS's ⊥) when the generator fails or gives the wrong length; signing checks
the context before drawing, as FIPS 204's Algorithm 2 does. This puts the
generator in the view, not in each call. It does not make it an approved RBG:
choosing one, of the strength FIPS requires for the parameter set, is the
application's responsibility, and the package is not a validated module.

**ML-DSA private keys come only from their seed.** A private key is made by
`generate` or from its 32-byte seed ξ, which FIPS 204 (Section 3.6.3) allows
storing instead of the expanded key; it can be exported in expanded form, not
imported. libjade cannot derive the public key of an expanded private key,
and its signing assumes, without checking, that the key's s1 and s2 are in
range; keys made by its own key generation always are.

**Pure ML-DSA only.** libjade provides ML-DSA.Sign and ML-DSA.Verify with a
context string, hedged or deterministic; not HashML-DSA nor external mu.

## Build and test

```
opam exec -- dune build
opam exec -- dune runtest            # known answers, API, comparison with mlkem
                                     # and mldsa, OCaml 5 runtime, bytecode
opam exec -- dune build @memcheck    # the tests under Valgrind memcheck
opam exec -- dune build @ct          # ML-KEM constant-time check under Valgrind
opam exec -- scripts/check-ct-mldsa.sh
                                     # ML-DSA signing: constant time up to
                                     # libjade's declassifications
scripts/check-provenance.sh          # vendored files = the pinned libjade commit
opam exec -- scripts/check-provenance.sh --rebuild
                                     # also recompile them with jasminc 2026.09.0
scripts/fetch-vectors.sh --check     # test vectors = their recorded hashes
opam exec -- scripts/bench.sh --human
                                     # speed against the other OCaml libraries
                                     # and against the same code from C
                                     # (bench/README.md)
```

## Licence

ISC for this repository's own code (`LICENSE`): the licence of mirage-crypto,
awa-ssh and ocaml-pq, and compatible with the BSD-2-Clause of `tls` and `x509`.
The vendored libjade files are CC0-1.0 OR Apache-2.0
(`src/libjade/vendor/LICENSE`). The test vectors keep their own licences: NIST
ACVP, public domain; C2SP CCTV, CC0-1.0; Wycheproof, Apache-2.0
(`test/vectors/wycheproof/LICENSE`).
