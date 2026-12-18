/* Stubs between OCaml and libjade's ML-KEM and ML-DSA assembly.

   Every stub is called through a [@@noalloc] external: it neither allocates
   nor raises nor calls back into OCaml, so the GC cannot run, move a value or
   see a half-written one during the call. The OCaml side (raw*.ml,
   raw_dsa*.ml, and the functors in kem.ml, derand.ml, dsa.ml and
   dsa_derand.ml) checks every length before calling, passes inputs as
   immutable strings and outputs as bytes it has just allocated, so the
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
#include "mldsa44.h"
#include "mldsa65.h"
#include "mldsa87.h"

/* libjade's ML-KEM and ML-DSA use AVX2 and, outside AVX2, ANDN and TZCNT
   (BMI1), PEXT, RORX and SHRX (BMI2) and POPCNT. AVX state must also be
   enabled by the operating system (OSXSAVE and XCR0 bits 1 and 2), or the
   first VEX instruction faults. */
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

/* libjade lowers %rsp by a whole frame at once (up to 170 KB) and writes
   anywhere in it: on a thread whose stack is too small, it would write past
   the guard page into whatever is mapped below before faulting. Before each
   call, the stubs touch, one page at a time from the top, the stack that
   the call may use, so that such a thread faults on its guard page instead.
   The probe moves %rsp page by page (so that it also works on stacks that
   the kernel grows on demand), restores it, allocates nothing and does not
   raise; [or] with 0 leaves the memory as it was.

   PQC_LIBJADE_STACK_<set>: the largest stack use of the set's exported
   functions (decapsulation for ML-KEM, signing for ML-DSA), summed from the
   frames of the vendored .s files along their deepest calls, plus a 4 KiB
   margin. Measured high-water marks are lower (REGISTER.md, "Stack use").
   A re-pin must check them. */
#define PQC_LIBJADE_STACK_512 (13600 + 4096)
#define PQC_LIBJADE_STACK_768 (19072 + 4096)
#define PQC_LIBJADE_STACK_1024 (25440 + 4096)
#define PQC_LIBJADE_STACK_44 (81088 + 4096)
#define PQC_LIBJADE_STACK_65 (118048 + 4096)
#define PQC_LIBJADE_STACK_87 (170592 + 4096)

static inline void pqc_libjade_probe_stack(uintptr_t bytes) {
  __asm__ volatile("movq %%rsp, %%r11\n\t"
                   "1:\n\t"
                   "subq $4096, %%rsp\n\t"
                   "orq $0, (%%rsp)\n\t"
                   "subq $4096, %0\n\t"
                   "ja 1b\n\t"
                   "movq %%r11, %%rsp"
                   : "+r"(bytes)
                   :
                   : "r11", "memory", "cc");
}

#define PROBE(N) pqc_libjade_probe_stack(PQC_LIBJADE_STACK_##N)

#define U8(v) ((uint8_t *)Bytes_val(v))
#define CU8(v) ((const uint8_t *)String_val(v))

#define PQC_LIBJADE_MLKEM(N)                                                  \
  value pqc_libjade_mlkem##N##_keypair(value pk, value sk, value coins) {     \
    PROBE(N);                                                                 \
    return Val_int(jade_kem_mlkem_mlkem##N##_amd64_avx2_keypair_derand(       \
        U8(pk), U8(sk), CU8(coins)));                                         \
  }                                                                           \
  value pqc_libjade_mlkem##N##_enc(value ct, value ss, value pk,              \
                                   value coins) {                             \
    PROBE(N);                                                                 \
    return Val_int(jade_kem_mlkem_mlkem##N##_amd64_avx2_enc_derand(           \
        U8(ct), U8(ss), CU8(pk), CU8(coins)));                                \
  }                                                                           \
  value pqc_libjade_mlkem##N##_dec(value ss, value ct, value sk) {            \
    PROBE(N);                                                                 \
    return Val_int(jade_kem_mlkem_mlkem##N##_amd64_avx2_dec(U8(ss), CU8(ct),  \
                                                            CU8(sk)));        \
  }                                                                           \
  value pqc_libjade_mlkem##N##_check_pk(value pk) {                           \
    PROBE(N);                                                                 \
    return Val_int(jade_kem_mlkem_mlkem##N##_amd64_avx2_check_pk(CU8(pk)));   \
  }                                                                           \
  value pqc_libjade_mlkem##N##_check_sk(value sk) {                           \
    PROBE(N);                                                                 \
    return Val_int(jade_kem_mlkem_mlkem##N##_amd64_avx2_check_sk(CU8(sk)));   \
  }

PQC_LIBJADE_MLKEM(512)
PQC_LIBJADE_MLKEM(768)
PQC_LIBJADE_MLKEM(1024)

/* ML-DSA passes the context as a (pointer, length) pair and the message as a
   pointer and a length, both as 64-bit integers. The strings do not move
   during a noalloc call, so their addresses stay valid. */
#define PTR64(v) ((uint64_t)(uintptr_t)String_val(v))
#define LEN64(v) ((uint64_t)caml_string_length(v))

#define PQC_LIBJADE_MLDSA(N)                                                  \
  value pqc_libjade_mldsa##N##_keygen(value pk, value sk, value xi) {         \
    PROBE(N);                                                                 \
    ml_dsa_##N##_keygen(U8(pk), U8(sk), CU8(xi));                             \
    return Val_int(0);                                                        \
  }                                                                           \
  value pqc_libjade_mldsa##N##_sign(value sig, value sk, value ctx,           \
                                    value msg, value rnd) {                   \
    const uint64_t context[2] = {PTR64(ctx), LEN64(ctx)};                     \
    PROBE(N);                                                                 \
    return Val_int(ml_dsa_##N##_sign(U8(sig), CU8(sk), context, PTR64(msg),   \
                                     LEN64(msg), CU8(rnd)));                  \
  }                                                                           \
  value pqc_libjade_mldsa##N##_verify(value pk, value ctx, value msg,         \
                                      value sig) {                            \
    const uint64_t context[2] = {PTR64(ctx), LEN64(ctx)};                     \
    PROBE(N);                                                                 \
    return Val_int(ml_dsa_##N##_verify(CU8(pk), context, PTR64(msg),          \
                                       LEN64(msg), CU8(sig)));                \
  }

PQC_LIBJADE_MLDSA(44)
PQC_LIBJADE_MLDSA(65)
PQC_LIBJADE_MLDSA(87)
