/* Valgrind client requests for the constant-time test: secret bytes are
   marked undefined, so memcheck reports any branch or memory address that
   depends on them, and results are marked defined again before the test
   compares them. Without the Valgrind header, or outside Valgrind, the
   requests do nothing. */

#define CAML_NAME_SPACE
#include <caml/mlvalues.h>

#if defined(__has_include) && __has_include(<valgrind/memcheck.h>)
#include <valgrind/memcheck.h>
#else
#define VALGRIND_MAKE_MEM_UNDEFINED(addr, len) ((void)(addr), (void)(len))
#define VALGRIND_MAKE_MEM_DEFINED(addr, len) ((void)(addr), (void)(len))
#endif

value libjade_ct_secret(value s, value off, value len) {
  VALGRIND_MAKE_MEM_UNDEFINED(Bytes_val(s) + Long_val(off), Long_val(len));
  return Val_unit;
}

value libjade_ct_public(value s) {
  VALGRIND_MAKE_MEM_DEFINED(Bytes_val(s), caml_string_length(s));
  return Val_unit;
}
