#!/bin/sh
# Copy libjade's ML-KEM and ML-DSA assembly, headers and licences, unmodified,
# from one upstream commit into src/libjade/vendor/, and record their
# provenance in src/libjade/VENDOR.md.
#
# Usage: scripts/vendor-libjade.sh <commit>
#
# scripts/check-provenance.sh compares the vendored files with the same commit.

set -eu

REPO=https://github.com/formosa-crypto/formosa-libjade.git
. "$(dirname "$0")/libjade-files.sh"

[ $# -eq 1 ] || { echo "usage: $0 <commit>" >&2; exit 2; }
commit=$1
root=$(cd "$(dirname "$0")/.." && pwd)
vendor=$root/src/libjade/vendor

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
git -C "$work" init -q
git -C "$work" fetch -q --depth 1 "$REPO" "$commit"
git -C "$work" -c advice.detachedHead=false checkout -q FETCH_HEAD
full=$(git -C "$work" rev-parse HEAD)
date=$(git -C "$work" log -1 --format=%cs)

rm -rf "$vendor"
for f in $LIBJADE_FILES; do
  mkdir -p "$vendor/$(dirname "$f")"
  cp "$work/$f" "$vendor/$f"
done

{
  echo "# Vendored libjade"
  echo
  echo "The files under \`vendor/\` are copied unmodified from"
  echo "[formosa-libjade](https://github.com/formosa-crypto/formosa-libjade),"
  echo "commit \`$full\` ($date), by \`scripts/vendor-libjade.sh\`."
  echo "\`scripts/check-provenance.sh\` checks that they still match that commit."
  echo
  echo "They are licensed under CC0-1.0 OR Apache-2.0 (\`vendor/LICENSE\`)."
  echo
  echo "| File | SHA-256 |"
  echo "| --- | --- |"
  for f in $LIBJADE_FILES; do
    echo "| \`$f\` | \`$(sha256sum "$vendor/$f" | cut -d' ' -f1)\` |"
  done
} > "$root/src/libjade/VENDOR.md"

echo "$full" > "$root/src/libjade/VENDOR.commit"
echo "vendored libjade $full ($date)"
