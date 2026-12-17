#!/bin/sh
# Check that the vendored libjade files are byte-identical to the upstream
# commit recorded in src/libjade/VENDOR.commit.
#
# Usage: scripts/check-provenance.sh [--rebuild]
#
# With --rebuild, also compile the upstream Jasmin sources of that commit with
# the jasminc found on PATH (libjade pins jasmin 2026.09.0) and check that the
# result is the vendored assembly.

set -eu

REPO=https://github.com/formosa-crypto/formosa-libjade.git
. "$(dirname "$0")/libjade-files.sh"

rebuild=false
case ${1:-} in
  --rebuild) rebuild=true ;;
  "") ;;
  *) echo "usage: $0 [--rebuild]" >&2; exit 2 ;;
esac

root=$(cd "$(dirname "$0")/.." && pwd)
vendor=$root/src/libjade/vendor
commit=$(cat "$root/src/libjade/VENDOR.commit")

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
git -C "$work" init -q
git -C "$work" fetch -q --depth 1 "$REPO" "$commit"
git -C "$work" -c advice.detachedHead=false checkout -q FETCH_HEAD

status=0
for f in $LIBJADE_FILES; do
  if ! cmp -s "$work/$f" "$vendor/$f"; then
    echo "DIFFERS from upstream $commit: $f" >&2
    status=1
  fi
done
extra=$(cd "$vendor" && find . -type f | sed 's|^\./||' | sort)
expected=$(for f in $LIBJADE_FILES; do echo "$f"; done | sort)
if [ "$extra" != "$expected" ]; then
  echo "vendor/ does not hold exactly the listed files" >&2
  status=1
fi

if $rebuild; then
  jasminc -version
  for n in 512 768 1024; do
    rm -f "$work/asm/mlkem/avx2/mlkem${n}_avx2_sct.s"
  done
  make -s -C "$work/src" extract-asm >/dev/null
  for n in 512 768 1024; do
    f=asm/mlkem/avx2/mlkem${n}_avx2_sct.s
    if ! cmp -s "$work/$f" "$vendor/$f"; then
      echo "jasminc output DIFFERS from vendored $f" >&2
      status=1
    fi
  done
fi

[ $status -eq 0 ] && echo "provenance OK: libjade $commit"
exit $status
