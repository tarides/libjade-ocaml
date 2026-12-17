#!/bin/sh
# Download the external ML-KEM and ML-DSA test vectors into test/vectors/,
# from pinned revisions, and record their SHA-256 in test/vectors/SHA256SUMS.
#
# Usage: scripts/fetch-vectors.sh          fetch and record
#        scripts/fetch-vectors.sh --check  check test/vectors against SHA256SUMS
#
# Every oracle comes from outside this project and outside libjade:
#   NIST ACVP-Server   public domain    gen-val JSON, internalProjection
#   C2SP CCTV          CC0-1.0          modulus, strcmp
#   C2SP Wycheproof    Apache-2.0       testvectors_v1/mlkem_*, mldsa_*
#
# CCTV's unluckysample vectors are left out: their generator (2023-12) derives
# (rho, sigma) as G(d), as the FIPS 203 draft did, not G(d || k) as the final
# standard does, so a conforming implementation computes other keys.

set -eu

ACVP_REV=v1.1.0.44
CCTV_REV=b88c4b206254ac543df240097e0f1fcc6a664821
WYCHEPROOF_REV=cb2308fa39a7451e03405ef4796d62dc9924d82d

root=$(cd "$(dirname "$0")/.." && pwd)
out=$root/test/vectors

if [ "${1:-}" = "--check" ]; then
  cd "$out" && sha256sum --quiet -c SHA256SUMS && echo "vectors OK"
  exit
fi

get() { # url dest
  mkdir -p "$(dirname "$out/$2")"
  curl -fsSL --retry 3 -o "$out/$2" "$1"
}

acvp=https://raw.githubusercontent.com/usnistgov/ACVP-Server/$ACVP_REV/gen-val/json-files
for t in keyGen encapDecap; do
  get "$acvp/ML-KEM-$t-FIPS203/internalProjection.json" "acvp/ML-KEM-$t-FIPS203.json"
done
for t in keyGen sigGen sigVer; do
  get "$acvp/ML-DSA-$t-FIPS204/internalProjection.json" "acvp/ML-DSA-$t-FIPS204.json"
done

cctv=https://raw.githubusercontent.com/C2SP/CCTV/$CCTV_REV/ML-KEM
for n in 512 768 1024; do
  get "$cctv/modulus/ML-KEM-$n.txt.gz" "cctv/modulus/ML-KEM-$n.txt.gz"
  get "$cctv/strcmp/ML-KEM-$n.txt" "cctv/strcmp/ML-KEM-$n.txt"
done

wp=https://raw.githubusercontent.com/C2SP/wycheproof/$WYCHEPROOF_REV/testvectors_v1
for n in 512 768 1024; do
  for t in keygen_seed_test encaps_test semi_expanded_decaps_test test; do
    get "$wp/mlkem_${n}_${t}.json" "wycheproof/mlkem_${n}_${t}.json"
  done
done
for n in 44 65 87; do
  for t in sign_seed_test sign_noseed_test verify_test; do
    get "$wp/mldsa_${n}_${t}.json" "wycheproof/mldsa_${n}_${t}.json"
  done
done
get "https://raw.githubusercontent.com/C2SP/wycheproof/$WYCHEPROOF_REV/LICENSE" wycheproof/LICENSE

{
  echo "ACVP-Server $ACVP_REV"
  echo "CCTV $CCTV_REV"
  echo "Wycheproof $WYCHEPROOF_REV"
} > "$out/REVISIONS"
(cd "$out" && find . -type f ! -name SHA256SUMS | sed 's|^\./||' | sort | xargs sha256sum > SHA256SUMS)
echo "vectors fetched into $out"
