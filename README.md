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

The same code is offered in three shapes: modules that follow the opam
packages [`mlkem` and `mldsa`](https://github.com/thevilledev/ocaml-pq) with
FIPS's names, and two views that follow a standard to the letter, FIPS 203
and FIPS 204 on one side, the C interface native implementations share on
the other. [The API and the standards](#the-api-and-the-standards) explains
the shapes, what the standards require, and where this package stands on
each requirement.

The design and the plan are in the document "Verified post-quantum bindings
for OCaml". [`REGISTER.md`](REGISTER.md) lists what the binding trusts and the
evidence for each entry.

## Status

ML-KEM and ML-DSA are bound, with their test evidence and the trusted base
register. Nothing in this repository is proved yet. Still to come:

- SLH-DSA (FIPS 205), once libjade merges it;
- a Rocq specification of FIPS 203 (`Spec.v`) and proofs of the stubs against it;
- secrets kept out of the OCaml heap, so that they can be destroyed as FIPS
  requires (see [Requirements](#fips-203-and-fips-204-requirement-by-requirement)).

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

The same through the FIPS view, applied once to a random generator:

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

## The API and the standards

### Three shapes, one code

| | Main modules | `Libjade.Fips (R)` | `Libjade.Native (R)` |
| --- | --- | --- | --- |
| Follows | `mlkem`/`mldsa`, with FIPS's data names and orders | FIPS 203 and FIPS 204 | the C interface of NIST's `api.h` |
| ML-KEM | `generate`, `encapsulate`, `decapsulate` | `keygen`, `encaps`, `decaps` | `keypair`, `enc`, `dec` |
| ML-DSA | `generate`, `sign`, `sign_deterministic`, `verify` | `keygen`, `sign`, `sign_deterministic`, `verify` | `keypair`, `signature`, `verify` |
| Randomness | `~random` on every call | the generator `R`, applied once | the generator `R`, applied once |
| Generator failure | exception | `Error Rng_failure` | `Error Rng_failure` |

All three show the same keys: a key made through one serves in the others
(`test/test_views.ml`). The deterministic entry points, which take their
randomness as bytes, are in `Libjade_for_testing`, for known-answer tests only,
in the same three shapes: `DERAND` (`keygen ~d ~z`, `encapsulate`,
`decapsulate`; `keygen ~xi`, `sign`, `verify`), `Fips` (`keygen_internal`,
`encaps_internal`, `decaps_internal`; `keygen_internal ~xi`, `sign ~rnd`) and
`Native` (`keypair_derand ~coins`, `enc_derand ~coins`, `dec`;
`keypair_internal ~seed`, `signature ~rnd`).

### Which standards

An interface that several OCaml libraries could share should be a standard,
not one library's choices. Two qualify. FIPS 203 and FIPS 204 are the
standard de jure. The C interface that NIST's call for proposals defined
(`api.h`), which the C implementations kept (libjade's ML-KEM and mldsa-native
among them), is the standard de facto in native code. The names of ocaml-pq's
`mlkem` and `mldsa`, the first OCaml interface, are neither; nor are
libjade's own, which mix both:

| | FIPS 203 / 204 | `api.h` | libjade's C | `mlkem` / `mldsa` | Main modules |
| --- | --- | --- | --- | --- | --- |
| ML-KEM keys | encapsulation key, decapsulation key | public key, secret key | `public_key`, `secret_key` | `encapsulation_key`, `decapsulation_key` | `encapsulation_key`, `decapsulation_key` |
| ML-KEM shared key | shared secret key | shared secret | `shared_secret` | `shared_secret` | `shared_secret_key` |
| ML-KEM key generation | `(ek, dk)` | `(pk, sk)` | `(pk, sk)` | `(dk, ek)` | `(ek, dk)` |
| ML-KEM encapsulation | `(K, c)` | `(ct, ss)` | `(ct, ss)` | `(c, K)` | `(K, c)` |
| ML-DSA keys | public key, private key | public key, secret key | `verification_key`, `signing_key` | `verification_key`, `signing_key` | `public_key`, `private_key` |
| ML-DSA key generation | `(pk, sk)` | `(pk, sk)` | `(vk, sk)` | `(sk, vk)` | `(pk, sk)` |
| Randomness | drawn by the module | `randombytes`, linked once | passed as bytes | `~random` on every call | `~random` on every call |

The main modules keep `mlkem` and `mldsa`'s shape, so that existing code
needs little change; the two views follow a standard exactly.

### Names, operation names and orders

Each view takes from its standard the names of the data, the names of the
operations, and the order of their inputs and outputs: FIPS's
`decaps dk c` and `verify pk ~message sigma`, `api.h`'s `dec ct sk` and
`verify sig ~message pk`. With shared OCaml verbs and only the orders
differing, code moved from one view to the other could keep a wrong order
and still read naturally; with each standard's own verbs, the move rewrites
every call, and every type (key, ciphertext, shared secret, signature) is
abstract, so a swapped argument does not compile.

Where a standard is ambiguous, its algorithms decide: FIPS 203's overview
(Section 3) writes `(c, K) ← ML-KEM.Encaps(ek)`, but Algorithms 17 and 20
return `(K, c)`, which the FIPS view follows.

FIPS names each algorithm after its scheme: K-PKE.Encrypt, ML-KEM.Encaps,
ML-DSA.Sign, HashML-DSA.Sign. In OCaml the scheme is the module
(`Mlkem768.encaps`). K-PKE is not exposed: FIPS 203 (Section 5) approves it
only as a part of ML-KEM. HashML-DSA, which libjade does not provide, would
need modules of its own, since its operations share ML-DSA's names.

### Randomness

FIPS 203 (Section 3.3) and FIPS 204 (Sections 3.6.1 and 6) keep randomness
out of the application's hands: the cryptographic module generates it, with
an approved random bit generator (SP 800-90A, -90B and -90C) of a strength set
by the parameter set, fresh for every call, and returns an error (⊥) when
generation fails. The internal functions that take the randomness as input
"should not be made available to applications other than for testing
purposes". `api.h` does the same in its own way: `crypto_kem_keypair(pk, sk)`
and `crypto_kem_enc(ct, ss, pk)` take no randomness and call a `randombytes`
that the application links in once. Validated modules wrap an implementation
with their own approved generator: AWS-LC, for one, has ML-KEM in a FIPS
140-3 validation
([certificate 5314](https://csrc.nist.gov/projects/cryptographic-module-validation-program/certificate/5314)).

So both views are functors over a random generator, applied once:

```ocaml
module type RNG = sig
  val generate : int -> string option
end
```

Key generation, encapsulation and signing draw from it and take no randomness
argument; `None`, or bytes of the wrong length, give `Error Rng_failure`.
Signing checks the context before drawing, as FIPS 204's Algorithm 2 does.
The deterministic functions stay in `Libjade_for_testing`. The generator is
the application's choice: FIPS requires at least 128, 192 and 256 bits of
security strength for ML-KEM-512, -768 and -1024, and 192 and 256 for
ML-DSA-65 and -87 (128 for ML-DSA-44, which drops to category 1 below 192).
The package checks only the length of what the generator returns.

### Errors

FIPS has a single error value, ⊥: key generation, encapsulation and signing
return it when random bit generation fails, signing and verification also
when the context is longer than 255 bytes; decapsulation never fails (a bad
ciphertext gets the implicit-rejection key), and verification otherwise
returns a Boolean. Input checking
(FIPS 203, Sections 7.2 and 7.3) happens before the algorithms run. `api.h`
returns a nonzero integer; libjade returns −1, and mldsa-native has nine
distinct codes. Neither standard forbids detail, so all three shapes share
one error type per scheme: `Invalid_length`, `Invalid_encoding` (a failed
FIPS 203 input check), `Context_too_long`, `Signing_failed` (libjade's bound on
the signing loop) and `Rng_failure`, which only the views return.

### FIPS 203 and FIPS 204, requirement by requirement

| Requirement | Where | This package |
| --- | --- | --- |
| Names, algorithm names, inputs and outputs | the algorithms | the FIPS view follows them; the main modules keep FIPS's data names and orders with `mlkem`'s verbs |
| Input checking before Encaps and Decaps | FIPS 203, Section 3.3, 7.2, 7.3 | met by the types: an encapsulation key comes only from key generation or from `encapsulation_key_of_octets`, which runs the modulus check; a decapsulation key only from its seed, so its hash check cannot fail; a ciphertext only from `ciphertext_of_octets`, which checks its length |
| Signature and public key lengths | FIPS 204, Section 3.6.2 | met: `signature_of_octets` and `public_key_of_octets` check them |
| Randomness generated by the module | FIPS 203, Section 3.3; FIPS 204, Section 6 | met by the views (the generator is applied once); the main modules take it on every call |
| An approved RBG of the required strength | FIPS 203, Section 3.3; FIPS 204, Section 3.6.1 | the application's choice; not checked |
| An error indication when random bit generation fails | Algorithms 19 and 20; FIPS 204, Algorithms 1 and 2 | the views return `Error Rng_failure`; the main modules raise |
| Internal functions for testing only | FIPS 203, Sections 3.3 and 6; FIPS 204, Section 6 | met: they are in `Libjade_for_testing` |
| K-PKE not used on its own | FIPS 203, Section 5 | met: not exposed |
| Context of at most 255 bytes | FIPS 204, Algorithms 2 and 3 | met for signing (`Error (Context_too_long n)`); **not quite for verification**, which returns `false` where FIPS 204's Algorithm 3 returns ⊥, so a caller cannot tell a bad context from a bad signature |
| Deterministic signing only where side channels are not a concern | FIPS 204, Section 3.4 | documented on `sign_deterministic`; `api.h` and the native view have none |
| Storing the seed instead of the key | FIPS 203, Section 3.3; FIPS 204, Section 3.6.3 | used: ML-DSA private keys come only from their seed |
| Destroying intermediate values and secrets | FIPS 203, Section 3.3; FIPS 204, Section 3.6.3 | **not met on the OCaml side**: libjade's headers state that each function zeroes the stack it used, but keys, seeds and shared secrets are OCaml strings, which the garbage collector may copy and nothing erases. Closing this means keeping secrets out of the OCaml heap, with an explicit `destroy` |

### Validation

Validation (FIPS 140-3, by the CMVP) is a process on a product or a
deployment: a module, its boundary, its approved generator, its self-tests and
its operating environment, as a whole. A library is not validated; it can be an
enabler of a validated module. This package aims to be a good one: the
standard's interface in the FIPS view, the randomness at the module's
boundary, and everything it relies on without proof listed in
[`REGISTER.md`](REGISTER.md).

### Common ground with the other OCaml libraries

Four OCaml libraries implement ML-KEM or ML-DSA: ocaml-pq's `mlkem` and
`mldsa` (pure OCaml), nox-crypto-pq (libcrux), Nitrokey's ocaml-mldsa-native
(mldsa-native) and this one. Each names things its own way (`bench/README.md`
compares their speed). The views are this package's proposal for a common
ground: each library keeps its interface and adds the two views; code written
against a view then runs on any of them. Nothing is removed for it.

For code written against `mlkem`'s interface, such as `hpke`'s ML-KEM
functor, which uses `shared_secret` and `encapsulate`, a functor renames the
shared secret key and swaps the result of `encapsulate` (`test/test_api.ml`
applies it to `hpke`'s module type). `generate` keeps FIPS 203's order, and
`error` is a distinct type with one more constructor, `Rng_failure`:

```ocaml
module Mlkem_names (K : Libjade.Ml_kem.S) = struct
  include K
  type shared_secret = K.shared_secret_key
  let shared_secret_to_octets = K.shared_secret_key_to_octets
  let encapsulate ~random ek = let k, c = K.encapsulate ~random ek in (c, k)
end
```

## Other design decisions

**ML-DSA private keys come only from their seed.** A private key is made by
key generation or from its 32-byte seed ξ, which FIPS 204 (Section 3.6.3)
allows storing instead of the expanded key; it can be exported in expanded
form, not imported. libjade cannot derive the public key of an expanded
private key, and its signing assumes, without checking, that the key's s1 and
s2 are in range; keys made by its own key generation always are.

**Pure ML-DSA only.** libjade provides ML-DSA.Sign and ML-DSA.Verify with a
context string, hedged or deterministic; not HashML-DSA nor external mu.

## Platform and runtime

The package needs x86-64 with AVX2, BMI1, BMI2 and POPCNT, and an operating
system that enables AVX state; `available ()` says whether it can run. It does
not run on MirageOS/Solo5, which does not enable AVX for its guests.

libjade needs large stacks: up to 165 KiB to sign with ML-DSA-87, 96 KiB to
verify, 24 KiB for ML-KEM (the table is in `Libjade`'s documentation). Call it
on a thread whose stack is larger than that (glibc's default is 8 MB, musl's
only 128 KiB): on a smaller one, the process crashes on the stack's guard
page.

Each call into libjade holds the OCaml runtime until it returns, and ML-DSA
hashes the whole message in that call: bound the size of untrusted messages.
Keys and shared secrets are OCaml strings, which nothing erases.

## Build and test

```
opam exec -- dune build
opam exec -- dune runtest            # known answers, API, views, comparison with
                                     # mlkem and mldsa, OCaml 5 runtime, bytecode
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
