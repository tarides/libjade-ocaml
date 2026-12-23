#!/bin/sh
# Constant-time check of ML-DSA signing under Valgrind, up to libjade's
# declared declassifications.
#
# Usage: opam exec -- scripts/check-ct-mldsa.sh
# Needs: jasminc 2026.09.0, Valgrind, binutils (as, objcopy, nm, addr2line).
#
# test/ct/test_ct.exe mldsa<n> signs with K, s1, s2, t0 and rnd marked secret,
# and memcheck reports every branch and address that depends on them.
# libjade's signing loop declassifies, by design, values derived from those
# secrets (the commitment hash c~, the XOF output that SampleInBall reads, from
# which the challenge c and its positions follow, the outcome of each
# rejection test, and the signature: see the comment above sign.jinc's
# rejection loop), so memcheck reports there too. This
# script tells the two apart: it compiles the pinned upstream Jasmin sources
# again with DWARF line information (jasminc -g), checks that the machine code
# is the vendored one, maps every report inside libjade to a Jasmin source
# line, and fails unless each one is in the list below, where each line is
# tied to its #declassify. A report in the OCaml or C code fails too, except
# the test's own branch on sign's return value, which libjade declassifies.

set -eu

REPO=https://github.com/formosa-crypto/formosa-libjade.git

# Jasmin source lines (under src/mldsa/avx2/sct/) where a report is expected,
# at commit 6446919, and the declassification each one depends on. t0 is no
# longer declassified (upstream PR #134), and no report depends on it.
ALLOWED="
common/sample/challenge.jinc:45 SampleInBall resampling test on the declassified XOF output (challenge.jinc:34, :50)
common/sample/challenge.jinc:67 SampleInBall load at a position from the declassified XOF output (challenge.jinc:34, :50)
common/arithmetic/sparse.jinc:60 positions of the +1 coefficients of c, built from the declassified XOF output (challenge.jinc:34, :50)
common/arithmetic/sparse.jinc:75 positions of the -1 coefficients of c, built from the declassified XOF output (challenge.jinc:34, :50)
common/arithmetic/sparse.jinc:196 load at a position of c, declassified (sparse.jinc:92)
common/arithmetic/sparse.jinc:211 load at a position of c, declassified (sparse.jinc:92)
common/arithmetic/sparse.jinc:271 load at a position of c, declassified (sparse.jinc:92)
common/arithmetic/sparse.jinc:286 load at a position of c, declassified (sparse.jinc:92)
common/sign.jinc:134 outcome of the test on z (sign.jinc:132)
common/sign.jinc:176 outcome of the test on w0 - c*s2 (sign.jinc:174)
common/sign.jinc:237 outcome of the test on w0 - c*s2, passed on to the test on c*t0 (sign.jinc:174)
common/sign.jinc:298 outcome of the test on the hint (sign.jinc:296)
common/sign.jinc:468 loop exit, from the declassified outcomes (sign.jinc:529)
common/sign.jinc:560 final outcome, declassified (sign.jinc:529)
common/encoding/signature.jinc:62 encoding of the hint, declassified (sign.jinc:561)
"

root=$(cd "$(dirname "$0")/.." && pwd)
commit=$(cat "$root/src/libjade/VENDOR.commit")
exe=$root/_build/default/test/ct/test_ct.exe

(cd "$root" && dune build ./test/ct/test_ct.exe)
jasminc -version

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
git -C "$work" init -q
git -C "$work" fetch -q --depth 1 "$REPO" "$commit"
git -C "$work" -c advice.detachedHead=false checkout -q FETCH_HEAD

echo "$ALLOWED" | awk 'NF {print $1}' | sort -u > "$work/allowed"
# The test's branch on sign's result, marked in test_ct.ml.
rc_line=$(grep -n 'ct: declassified' "$root/test/ct/test_ct.ml" | cut -d: -f1)
[ -n "$rc_line" ] || { echo "test_ct.ml: no 'ct: declassified' marker" >&2; exit 1; }
status=0
for n in 44 65 87; do
  src=$work/src
  (cd "$src" &&
    env JASMINPATH="Common=mldsa/avx2/sct/common:Keccak=fips202" \
      jasminc -arch=x86-64 -system linux -call-conv linux -g \
      -o "$work/g$n.s" "mldsa/avx2/sct/$n/mldsa.jazz")
  as -o "$work/g$n.o" "$work/g$n.s"
  as -o "$work/v$n.o" "$root/src/libjade/vendor/asm/mldsa/avx2/mldsa${n}_avx2_sct.s"
  objcopy -O binary -j .text "$work/g$n.o" "$work/g$n.text"
  objcopy -O binary -j .text "$work/v$n.o" "$work/v$n.text"
  if ! cmp -s "$work/g$n.text" "$work/v$n.text"; then
    echo "ML-DSA-$n: jasminc -g code DIFFERS from the vendored assembly" >&2
    status=1
    continue
  fi

  valgrind -q "$exe" "mldsa$n" > "$work/log$n" 2>&1 || true
  grep -q 'signing ran' "$work/log$n" || {
    echo "ML-DSA-$n: the test did not run" >&2
    cat "$work/log$n" >&2
    status=1
    continue
  }
  # The first frame of each report: inside libjade (???) or named.
  grep -A1 -E 'depends on uninitialised|Use of uninitialised' "$work/log$n" |
    grep -E '^==[0-9]+== +at ' > "$work/at$n" || true
  # The executable is linked without PIE: run-time addresses are link-time
  # ones. Offsets from ml_dsa_<n>_verify carry over to the -g object.
  base_exe=$(nm "$exe" | awk -v s="ml_dsa_${n}_verify" '$3 == s {print $1}')
  base_obj=$(nm "$work/g$n.o" | awk -v s="ml_dsa_${n}_verify" '$3 == s {print $1}')
  : > "$work/lines$n"
  grep -o 'at 0x[0-9A-F]*: ???' "$work/at$n" | grep -o '0x[0-9A-F]*' |
    while read -r a; do
      off=$((a - 0x$base_exe + 0x$base_obj))
      addr2line -e "$work/g$n.o" "$(printf '0x%x' "$off")" |
        sed "s|^$src/mldsa/avx2/sct/||" >> "$work/lines$n"
    done
  named=$(grep -v 'at 0x[0-9A-F]*: ???' "$work/at$n" |
    grep -v -c "Test_ct\\.run_dsa_[0-9]* (test_ct\\.ml:$rc_line)" || true)
  outside=$(sort -u "$work/lines$n" | comm -23 - "$work/allowed")
  count=$(wc -l < "$work/at$n")
  # No report at all would mean that the secrets were not marked.
  if [ "$count" -eq 0 ]; then
    echo "ML-DSA-$n: no report at all: the harness is broken" >&2
    status=1
  elif [ -n "$outside" ] || [ "$named" -ne 0 ]; then
    echo "ML-DSA-$n: reports outside the declassified points:" >&2
    [ -n "$outside" ] && echo "$outside" >&2
    grep -v 'at 0x[0-9A-F]*: ???' "$work/at$n" |
      grep -v "Test_ct\\.run_dsa_[0-9]* (test_ct\\.ml:$rc_line)" >&2 || true
    status=1
  else
    echo "ML-DSA-$n: $count reports, all at declassified points"
  fi
done

[ $status -eq 0 ] && echo "ML-DSA signing: constant time up to libjade's declassifications"
exit $status
