/* libjade's bench interface (bench/adapters/common_abi.h) over the C of
   Nitrokey's ocaml-mldsa-native: the calls its src/mldsa_stubs.c makes,
   without the OCaml values and their length checks.

   scripts/bench.sh compiles this file with the command dune uses for
   src/mldsa_stubs.c, in a copy of the installed package's sources, so that
   it sees the same configuration (mldsa_ocaml_config.h), the same single
   translation unit (mldsa_native_all.c) and the same flags; SHIM_LEVEL
   (44, 65 or 87) selects the parameter set. The assembly is the package's
   own mldsa_native_asm.o. */

#include <stddef.h>
#include <stdint.h>

/* As in mldsa_stubs.c. */
#define MLD_CONFIG_FILE "mldsa_ocaml_config.h"
#include "mldsa_native_all.c"

#define MLD_CONFIG_CONSTANTS_ONLY
#define MLD_CONFIG_PARAMETER_SET 44
#include "mldsa_native/mldsa_native.h"
#undef MLD_CONFIG_PARAMETER_SET
#undef MLD_H
#define MLD_CONFIG_PARAMETER_SET 65
#include "mldsa_native/mldsa_native.h"
#undef MLD_CONFIG_PARAMETER_SET
#undef MLD_H
#define MLD_CONFIG_PARAMETER_SET 87
#include "mldsa_native/mldsa_native.h"
#undef MLD_CONFIG_PARAMETER_SET
#undef MLD_H
#undef MLD_CONFIG_CONSTANTS_ONLY

#include "common_abi.h"

#define PASTE_(a, b, c) a##b##c
#define PASTE(a, b, c) PASTE_(a, b, c)
#define F(suf) PASTE(ocaml_mldsa, SHIM_LEVEL, suf)

/* keypair_internal cannot fail in this configuration (ocaml-mldsa-native's
   Mldsa.generate turns a failure into an exception); the interface has no
   result. */
void sig_keygen(uint8_t *vk, uint8_t *sk, const uint8_t *seed) {
  int rc = F(_keypair_internal)(vk, sk, seed);
  (void)rc;
}

int sig_sign(uint8_t *sig, const uint8_t *sk, const uint8_t *ctx,
             size_t ctx_len, const uint8_t *msg, size_t msg_len,
             const uint8_t *rnd) {
  uint8_t pre[MLD_DOMAIN_SEPARATION_MAX_BYTES];
  size_t prelen = F(_prepare_domain_separation_prefix)(
      pre, NULL, 0, ctx, ctx_len, MLD_PREHASH_NONE);
  if (prelen == 0) return MLD_ERR_INVALID_ARG;
  return F(_signature_internal)(sig, msg, msg_len, pre, prelen, rnd, sk, 0);
}

int sig_verify(const uint8_t *vk, const uint8_t *ctx, size_t ctx_len,
               const uint8_t *msg, size_t msg_len, const uint8_t *sig) {
  return F(_verify)(sig, msg, msg_len, ctx, ctx_len, vk);
}
