/* libjade's bench interface (bench/adapters/common_abi.h) over the libcrux
   code of nox-crypto-pq (lib/pq/ of tangled.org/gazagnaire.org/ocaml-crypto):
   what its stubs do, without the OCaml values.

   ML-KEM (SHIM_KEM = 512, 768 or 1024): the bodies of mlkem_stubs.cpp, the
   copies into and out of libcrux's arrays and the wipes included. Compiled
   by scripts/bench.sh with the command dune uses for mlkem_stubs.cpp, in a
   copy of the installed package's sources.

   ML-DSA (SHIM_SIG = 65 or 87): the AVX2 entry points of mldsa_avx2.cpp,
   which mldsa_stubs.cpp calls on a CPU with AVX2; linked with the package's
   own mldsa_avx2.o, and compiled with the command for mldsa_stubs.cpp. */

#include <stddef.h>
#include <stdint.h>
#include <string.h>

extern "C" {
#include "common_abi.h"
}

#if defined(SHIM_KEM)

/* As in mlkem_stubs.cpp. */
#define KRML_MUSTINLINE inline

#include "libcrux_mlkem1024_portable.h"
#include "libcrux_mlkem768_portable.h"
#include "libcrux_mlkem_common.h"
#include "secure_zero.h"

#if SHIM_KEM == 512

extern "C" int kem_keypair_derand(uint8_t *ek, uint8_t *dk,
                                  const uint8_t *seed) {
  Eurydice_arr_c7 randomness;
  memcpy(randomness.data, seed, 64);
  libcrux_ml_kem_types_MlKemKeyPair_0d kp =
      libcrux_ml_kem_ind_cca_instantiations_portable_generate_keypair_b8(
          &randomness);
  memcpy(dk, kp.sk.data, 1632);
  memcpy(ek, kp.pk.data, 800);
  mc_secure_bzero(&kp, sizeof kp);
  mc_secure_bzero(&randomness, sizeof randomness);
  return 0;
}

extern "C" int kem_enc_derand(uint8_t *ct, uint8_t *ss, const uint8_t *ek,
                              const uint8_t *m) {
  Eurydice_arr_03 pk;
  memcpy(pk.data, ek, 800);
  Eurydice_arr_ec randomness;
  memcpy(randomness.data, m, 32);
  tuple_ab r = libcrux_ml_kem_ind_cca_instantiations_portable_encapsulate_80(
      &pk, &randomness);
  memcpy(ct, r.fst.data, 768);
  memcpy(ss, r.snd.data, 32);
  mc_secure_bzero(&r, sizeof r);
  mc_secure_bzero(&randomness, sizeof randomness);
  return 0;
}

extern "C" int kem_dec(uint8_t *ss, const uint8_t *ct, const uint8_t *dk) {
  Eurydice_arr_ab0 sk;
  memcpy(sk.data, dk, 1632);
  Eurydice_arr_d2 c;
  memcpy(c.data, ct, 768);
  Eurydice_arr_ec r =
      libcrux_ml_kem_ind_cca_instantiations_portable_decapsulate_37(&sk, &c);
  memcpy(ss, r.data, 32);
  mc_secure_bzero(&r, sizeof r);
  mc_secure_bzero(&sk, sizeof sk);
  return 0;
}

#elif SHIM_KEM == 768

extern "C" int kem_keypair_derand(uint8_t *ek, uint8_t *dk,
                                  const uint8_t *seed) {
  Eurydice_arr_c7 randomness;
  memcpy(randomness.data, seed, 64);
  libcrux_ml_kem_mlkem768_MlKem768KeyPair kp =
      libcrux_ml_kem_ind_cca_instantiations_portable_generate_keypair_e9(
          &randomness);
  memcpy(dk, kp.sk.data, 2400);
  memcpy(ek, kp.pk.data, 1184);
  mc_secure_bzero(&kp, sizeof kp);
  mc_secure_bzero(&randomness, sizeof randomness);
  return 0;
}

extern "C" int kem_enc_derand(uint8_t *ct, uint8_t *ss, const uint8_t *ek,
                              const uint8_t *m) {
  Eurydice_arr_5f pk;
  memcpy(pk.data, ek, 1184);
  Eurydice_arr_ec randomness;
  memcpy(randomness.data, m, 32);
  tuple_f4 r = libcrux_ml_kem_mlkem768_portable_encapsulate(&pk, randomness);
  memcpy(ct, r.fst.data, 1088);
  memcpy(ss, r.snd.data, 32);
  mc_secure_bzero(&r, sizeof r);
  mc_secure_bzero(&randomness, sizeof randomness);
  return 0;
}

extern "C" int kem_dec(uint8_t *ss, const uint8_t *ct, const uint8_t *dk) {
  Eurydice_arr_7d sk;
  memcpy(sk.data, dk, 2400);
  Eurydice_arr_2b c;
  memcpy(c.data, ct, 1088);
  Eurydice_arr_ec r = libcrux_ml_kem_mlkem768_portable_decapsulate(&sk, &c);
  memcpy(ss, r.data, 32);
  mc_secure_bzero(&r, sizeof r);
  mc_secure_bzero(&sk, sizeof sk);
  return 0;
}

#elif SHIM_KEM == 1024

extern "C" int kem_keypair_derand(uint8_t *ek, uint8_t *dk,
                                  const uint8_t *seed) {
  Eurydice_arr_c7 randomness;
  memcpy(randomness.data, seed, 64);
  libcrux_ml_kem_mlkem1024_MlKem1024KeyPair kp =
      libcrux_ml_kem_ind_cca_instantiations_portable_generate_keypair_b3(
          &randomness);
  memcpy(dk, kp.sk.data, 3168);
  memcpy(ek, kp.pk.data, 1568);
  mc_secure_bzero(&kp, sizeof kp);
  mc_secure_bzero(&randomness, sizeof randomness);
  return 0;
}

extern "C" int kem_enc_derand(uint8_t *ct, uint8_t *ss, const uint8_t *ek,
                              const uint8_t *m) {
  Eurydice_arr_d1 pk;
  memcpy(pk.data, ek, 1568);
  Eurydice_arr_ec randomness;
  memcpy(randomness.data, m, 32);
  tuple_25 r = libcrux_ml_kem_mlkem1024_portable_encapsulate(&pk, randomness);
  memcpy(ct, r.fst.data, 1568);
  memcpy(ss, r.snd.data, 32);
  mc_secure_bzero(&r, sizeof r);
  mc_secure_bzero(&randomness, sizeof randomness);
  return 0;
}

extern "C" int kem_dec(uint8_t *ss, const uint8_t *ct, const uint8_t *dk) {
  Eurydice_arr_a8 sk;
  memcpy(sk.data, dk, 3168);
  Eurydice_arr_d1 c;
  memcpy(c.data, ct, 1568);
  Eurydice_arr_ec r = libcrux_ml_kem_mlkem1024_portable_decapsulate(&sk, &c);
  memcpy(ss, r.data, 32);
  mc_secure_bzero(&r, sizeof r);
  mc_secure_bzero(&sk, sizeof sk);
  return 0;
}

#else
#error "SHIM_KEM must be 512, 768 or 1024"
#endif

#elif defined(SHIM_SIG)

#define PASTE_(a, b, c) a##b##c
#define PASTE(a, b, c) PASTE_(a, b, c)
#define F(suf) PASTE(mc_mldsa, SHIM_SIG, suf)

/* From mldsa_avx2.cpp. */
extern "C" {
void F(_avx2_keypair)(const uint8_t *seed, uint8_t *sk, uint8_t *vk);
int F(_avx2_sign)(const uint8_t *sk, const uint8_t *msg, size_t msg_len,
                  const uint8_t *ctx, size_t ctx_len, const uint8_t *rnd,
                  uint8_t *sig);
int F(_avx2_verify)(const uint8_t *vk, const uint8_t *msg, size_t msg_len,
                    const uint8_t *ctx, size_t ctx_len, const uint8_t *sig);
}

extern "C" void sig_keygen(uint8_t *vk, uint8_t *sk, const uint8_t *seed) {
  F(_avx2_keypair)(seed, sk, vk);
}

extern "C" int sig_sign(uint8_t *sig, const uint8_t *sk, const uint8_t *ctx,
                        size_t ctx_len, const uint8_t *msg, size_t msg_len,
                        const uint8_t *rnd) {
  return F(_avx2_sign)(sk, msg, msg_len, ctx, ctx_len, rnd, sig) ? 0 : -1;
}

extern "C" int sig_verify(const uint8_t *vk, const uint8_t *ctx,
                          size_t ctx_len, const uint8_t *msg, size_t msg_len,
                          const uint8_t *sig) {
  return F(_avx2_verify)(vk, msg, msg_len, ctx, ctx_len, sig) ? 0 : -1;
}

#else
#error "define SHIM_KEM or SHIM_SIG"
#endif
