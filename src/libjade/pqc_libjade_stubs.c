/* Stubs between OCaml and libjade's ML-KEM assembly.

   Every stub is called through a [@@noalloc] external: it neither allocates
   nor raises nor calls back into OCaml, so the GC cannot run, move a value or
   see a half-written one during the call. The OCaml side
   (pqc_libjade__Jade_kem) checks every length before calling, passes inputs
   as immutable strings and outputs as bytes it has just allocated, so the
   libjade preconditions hold: regions of the sizes in the headers, no overlap,
   no concurrent writer. Each stub returns libjade's int result as an OCaml
   int. */

#define CAML_NAME_SPACE
#include <caml/mlvalues.h>
#include <cpuid.h>
#include <stdint.h>

#include "mlkem512.h"
#include "mlkem768.h"
#include "mlkem1024.h"

/* libjade's ML-KEM uses AVX2 and, outside AVX2, ANDN (BMI1), RORX (BMI2) and
   POPCNT. AVX state must also be enabled by the operating system (OSXSAVE and
   XCR0 bits 1 and 2), or the first VEX instruction faults. */
static int pqc_libjade_cpu_ok(void) {
  unsigned int a, b, c, d;
  if (!__get_cpuid(1, &a, &b, &c, &d)) return 0;
  if (!(c & bit_OSXSAVE) || !(c & bit_AVX) || !(c & bit_POPCNT)) return 0;
  unsigned int xcr0_lo, xcr0_hi;
  __asm__ volatile("xgetbv" : "=a"(xcr0_lo), "=d"(xcr0_hi) : "c"(0));
  if ((xcr0_lo & 0x6) != 0x6) return 0;
  if (__get_cpuid_max(0, NULL) < 7) return 0;
  __cpuid_count(7, 0, a, b, c, d);
  return (b & bit_AVX2) && (b & bit_BMI) && (b & bit_BMI2);
}

value pqc_libjade_available(value unit) {
  (void)unit;
  return Val_bool(pqc_libjade_cpu_ok());
}

#define U8(v) ((uint8_t *)Bytes_val(v))
#define CU8(v) ((const uint8_t *)String_val(v))

#define PQC_LIBJADE_MLKEM(N)                                                  \
  value pqc_libjade_mlkem##N##_keypair(value pk, value sk, value coins) {     \
    return Val_int(jade_kem_mlkem_mlkem##N##_amd64_avx2_keypair_derand(       \
        U8(pk), U8(sk), CU8(coins)));                                         \
  }                                                                           \
  value pqc_libjade_mlkem##N##_enc(value ct, value ss, value pk,              \
                                   value coins) {                             \
    return Val_int(jade_kem_mlkem_mlkem##N##_amd64_avx2_enc_derand(           \
        U8(ct), U8(ss), CU8(pk), CU8(coins)));                                \
  }                                                                           \
  value pqc_libjade_mlkem##N##_dec(value ss, value ct, value sk) {            \
    return Val_int(jade_kem_mlkem_mlkem##N##_amd64_avx2_dec(U8(ss), CU8(ct),  \
                                                            CU8(sk)));        \
  }                                                                           \
  value pqc_libjade_mlkem##N##_check_pk(value pk) {                           \
    return Val_int(jade_kem_mlkem_mlkem##N##_amd64_avx2_check_pk(CU8(pk)));   \
  }                                                                           \
  value pqc_libjade_mlkem##N##_check_sk(value sk) {                           \
    return Val_int(jade_kem_mlkem_mlkem##N##_amd64_avx2_check_sk(CU8(sk)));   \
  }

PQC_LIBJADE_MLKEM(512)
PQC_LIBJADE_MLKEM(768)
PQC_LIBJADE_MLKEM(1024)
