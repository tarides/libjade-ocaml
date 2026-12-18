/* The time-stamp counter, read as libjade's bench/bench.c reads it. */

#define CAML_NAME_SPACE
#include <caml/mlvalues.h>
#include <x86intrin.h>

intnat bench_rdtscp(value unit) {
  (void)unit;
  unsigned aux;
  return (intnat)__rdtscp(&aux);
}

value bench_rdtscp_byte(value unit) { return Val_long(bench_rdtscp(unit)); }
