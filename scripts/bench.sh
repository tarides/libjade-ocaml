#!/bin/sh
# Benchmark the OCaml ML-KEM and ML-DSA libraries and, for each binding, the
# same C code called from C. See bench/README.md.
#
# Usage: scripts/bench.sh [--human]
#
# Run it in the switch to measure, e.g.
#   opam exec --switch=pqc-bench -- scripts/bench.sh --human
# Libraries missing from that switch are skipped.
#
# Environment, as in libjade's bench/Makefile:
#   REPS         passes over every (scheme, backend), interleaved (default 5)
#   BENCH_ITERS  iterations per operation (default 10000)
#   SCHEMES      schemes to run (default: all six)
#   CPU          core to pin to (default: the highest maximum frequency;
#                empty: no pinning)
#
# Output: the CSV rep,scheme,backend,operation,median_cycles on standard
# output (with --human, a Markdown report instead), also kept in
# _bench/results.csv; the run's provenance on standard error and in
# _bench/meta.txt.
#
# The C baselines are run by libjade's own bench/bench.c, fetched at the
# commit in src/libjade/VENDOR.commit. Each is a <backend>_<scheme>.so
# exposing libjade's bench interface (bench/adapters/common_abi.h) over the
# binding's code, built in a copy of the binding's sources with the binding's
# own dune rules: the binding's stub file is replaced by a wrapper that
# includes the shim, so that the shim is compiled by exactly the command
# that compiles the stubs, and the binding's other objects (assembly) are
# linked in unchanged.

set -eu

human=false
case "${1:-}" in
  --human) human=true ;;
  "") ;;
  *) echo "usage: $0 [--human]" >&2; exit 2 ;;
esac

root=$(cd "$(dirname "$0")/.." && pwd)
work=$root/_bench
shims=$work/shims
libs=$work/lib
trees=$work/trees
REPS=${REPS:-5}
SCHEMES=${SCHEMES:-ML-KEM-512 ML-KEM-768 ML-KEM-1024 ML-DSA-44 ML-DSA-65 ML-DSA-87}
CC=${CC:-cc}
CXX=${CXX:-c++}
# As libjade's bench/Makefile: references inside a library bound at link
# time, as in the static link of an OCaml program. And -z defs, so that a
# missing object fails the link rather than the dlopen.
LINKFLAGS="-fno-semantic-interposition -Wl,-Bsymbolic -Wl,-z,defs"

: "${OPAM_SWITCH_PREFIX:?run under opam exec}"
mkdir -p "$work" "$shims" "$libs" "$trees" "$work/bin"
log() { echo "$*" >&2; }

# ---- libjade's bench driver and adapters, at the vendored commit ---------
commit=$(cat "$root/src/libjade/VENDOR.commit")
if [ "$(cat "$work/libjade.commit" 2>/dev/null)" != "$commit" ]; then
  log "fetching libjade's bench/ at $commit"
  rm -rf "$work/libjade"
  git -C "$work" init -q libjade
  git -C "$work/libjade" fetch -q --depth 1 \
    https://github.com/formosa-crypto/formosa-libjade.git "$commit"
  git -C "$work/libjade" -c advice.detachedHead=false checkout -q FETCH_HEAD
  echo "$commit" > "$work/libjade.commit"
fi
for f in bench.c adapters/common_abi.h adapters/jasmin/kem_shim.c \
         adapters/jasmin/sig_shim.c; do
  cp "$work/libjade/bench/$f" "$shims/"
done
cp "$root/bench/native/"* "$shims/"
# As libjade's bench/Makefile builds it.
"$CC" -O2 -o "$work/bin/bench" "$shims/bench.c" -ldl

# ---- the OCaml drivers ---------------------------------------------------
# The release profile, as opam builds the installed libraries.
dune build --root "$root" --profile release --build-dir "$work/_build" \
  ./bench >&2
exes=$work/_build/default/bench

# ---- C baselines ---------------------------------------------------------
# copy_tree NAME SRC: a fresh copy of SRC, the sources of a binding
copy_tree() {
  rm -rf "${trees:?}/$1"
  mkdir -p "$trees/$1"
  (cd "$2" && tar cf - --exclude=_build --exclude=_opam --exclude=.git .) |
    (cd "$trees/$1" && tar xf -)
}

# stub_obj NAME STUB WRAPPER... : in tree NAME, replace the stub file STUB
# (a path in the tree) by the lines WRAPPER, have dune compile it, and print
# the object's path. Call it, and obj, as x=$(...), never inside another
# command's arguments: there, under set -e, a failure would go unnoticed.
stub_obj() {
  name=$1 stub=$2
  shift 2
  printf '%s\n' "$@" > "$trees/$name/$stub"
  obj=_build/default/${stub%.*}.o
  rm -f "$trees/$name/$obj"
  dune build --root "$trees/$name" --profile release "./$obj" >&2
  echo "$trees/$name/$obj"
}

# obj NAME TARGET: have dune build TARGET (a path under _build/default) in
# tree NAME and print its path
obj() {
  dune build --root "$trees/$1" --profile release "./_build/default/$2" >&2
  echo "$trees/$1/_build/default/$2"
}

# so LINKER NAME OBJ...: link the library NAME.so from objects copied first
# (dune rebuilds the stub object for the next parameter set)
so() {
  linker=$1 out=$libs/$2.so
  shift 2
  "$linker" -shared -fPIC $LINKFLAGS -o "$out" "$@"
}

# A comment that changes when a shim does, so that dune recompiles.
stamp() { echo "/* $(cat "$shims/$1" | sha256sum | cut -c1-16) */"; }

rm -f "$libs"/*.so
pins=""

# pqc-libjade: this repository's stubs, libjade's own adapters.
log "building libjade-c"
rm -rf "$trees/pqc-libjade"
mkdir -p "$trees/pqc-libjade"
(cd "$root" && tar cf - --exclude=_build dune-project src) |
  (cd "$trees/pqc-libjade" && tar xf -)
stub=src/libjade/pqc_libjade_stubs.c
for n in 512 768 1024; do
  o=$(stub_obj pqc-libjade $stub "$(stamp kem_shim.c)" \
        "#define JASMIN_KEM_NS jade_kem_mlkem_mlkem${n}_amd64_avx2" \
        "#include \"$shims/kem_shim.c\"")
  cp -f "$o" "$work/shim.o"
  asm=$(obj pqc-libjade src/libjade/jade_mlkem$n.o)
  so "$CC" "libjade-c_mlkem$n" "$work/shim.o" "$asm"
done
for n in 44 65 87; do
  o=$(stub_obj pqc-libjade $stub "$(stamp sig_shim.c)" \
        "#define JASMIN_SIG_NS ml_dsa_$n" \
        "#include \"$shims/sig_shim.c\"")
  cp -f "$o" "$work/shim.o"
  asm=$(obj pqc-libjade src/libjade/jade_mldsa$n.o)
  so "$CC" "libjade-c_mldsa$n" "$work/shim.o" "$asm"
done

# The sources of a package pinned in this switch, and where they come from.
sources() {
  d=$OPAM_SWITCH_PREFIX/.opam-switch/sources/$1
  [ -d "$d" ] || return 1
  echo "$d"
}
# The url of the pin: the first string after "src:", on the same line or the
# next, as opam writes it in the overlay.
pin_of() {
  awk '/^ *src:/ {f=1} f && match($0, /"[^"]*"/) {
         print substr($0, RSTART+1, RLENGTH-2); exit }' \
    "$OPAM_SWITCH_PREFIX/.opam-switch/overlay/$1/opam" 2>/dev/null
}

if [ -x "$exes/bench_mldsa_native.exe" ] &&
   [ -n "$("$exes/bench_mldsa_native.exe" --schemes 2>/dev/null)" ]; then
  if src=$(sources mldsa-native); then
    log "building mldsa-native-c"
    pins="$pins mldsa-native=$(pin_of mldsa-native)"
    copy_tree mldsa-native "$src"
    asm=$(obj mldsa-native src/mldsa_native_asm.o)
    for n in 44 65 87; do
      o=$(stub_obj mldsa-native src/mldsa_stubs.c "$(stamp mldsa_native_shim.c)" \
            "#define SHIM_LEVEL $n" \
            "#include \"$shims/mldsa_native_shim.c\"")
      cp -f "$o" "$work/shim.o"
      so "$CC" "mldsa-native-c_mldsa$n" "$work/shim.o" "$asm"
    done
  else
    log "mldsa-native is not pinned in this switch: no mldsa-native-c (bench/README.md)"
  fi
fi

if [ -x "$exes/bench_nox.exe" ] &&
   [ -n "$("$exes/bench_nox.exe" --schemes 2>/dev/null)" ]; then
  if src=$(sources nox-crypto-pq); then
    log "building libcrux-c"
    pins="$pins nox-crypto-pq=$(pin_of nox-crypto-pq)"
    copy_tree nox-crypto-pq "$src"
    for n in 512 768 1024; do
      o=$(stub_obj nox-crypto-pq lib/pq/mlkem_stubs.cpp "$(stamp libcrux_shim.cpp)" \
            "#define SHIM_KEM $n" \
            "#include \"$shims/libcrux_shim.cpp\"")
      cp -f "$o" "$work/shim.o"
      so "$CXX" "libcrux-c_mlkem$n" "$work/shim.o"
    done
    avx2=$(obj nox-crypto-pq lib/pq/mldsa_avx2.o)
    for n in 65 87; do
      o=$(stub_obj nox-crypto-pq lib/pq/mldsa_stubs.cpp "$(stamp libcrux_shim.cpp)" \
            "#define SHIM_SIG $n" \
            "#include \"$shims/libcrux_shim.cpp\"")
      cp -f "$o" "$work/shim.o"
      so "$CXX" "libcrux-c_mldsa$n" "$work/shim.o" "$avx2"
    done
  else
    log "nox-crypto-pq is not pinned in this switch: no libcrux-c (bench/README.md)"
  fi
fi
rm -f "$work/shim.o"

# ---- provenance ----------------------------------------------------------
sys=/sys/devices/system/cpu
if [ -z "${CPU+set}" ]; then
  CPU=$(lscpu -e=CPU,MAXMHZ 2>/dev/null |
        awk 'NR>1 && $2+0>=m {m=$2+0; c=$1} END{print c}')
fi
pin=""
if [ -n "$CPU" ] && command -v taskset >/dev/null; then pin="taskset -c $CPU"; fi
if [ -r $sys/intel_pstate/no_turbo ]; then
  [ "$(cat $sys/intel_pstate/no_turbo)" = 1 ] && turbo=off || turbo=on
elif [ -r $sys/cpufreq/boost ]; then
  [ "$(cat $sys/cpufreq/boost)" = 0 ] && turbo=off || turbo=on
else turbo=unknown; fi
{
  echo "date=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "cpu=$(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2- | sed 's/^ *//')"
  echo "pinned core=${CPU:-none}"
  echo "governor=$(cat $sys/cpu${CPU:-0}/cpufreq/scaling_governor 2>/dev/null || echo unknown)"
  echo "turbo=$turbo"
  echo "kernel=$(uname -sr)"
  echo "cc=$("$CC" --version | head -1)"
  echo "c++=$("$CXX" --version | head -1)"
  echo "ocaml=$(ocamlopt -version)"
  echo "switch=$(basename "$OPAM_SWITCH_PREFIX")"
  echo "pqc-libjade=$(git -C "$root" describe --always --dirty)"
  echo "libjade=$commit"
  for p in $pins; do echo "$p"; done
  for p in mlkem mldsa; do
    m=$OPAM_SWITCH_PREFIX/lib/$p/META
    if [ -r "$m" ]; then
      echo "$p=$(sed -n 's/^version = "\(.*\)"/\1/p' "$m" | head -1)"
    fi
  done
  echo "reps=$REPS iters=${BENCH_ITERS:-10000}"
} > "$work/meta.txt"
cat "$work/meta.txt" >&2

# ---- the passes ----------------------------------------------------------
export BENCH_FORMAT=csv
{
  echo "rep,scheme,backend,operation,median_cycles"
  r=1
  while [ "$r" -le "$REPS" ]; do
    for s in $SCHEMES; do
      sb=$(echo "$s" | tr -d '-' | tr 'A-Z' 'a-z')
      for lib in "$libs"/*_"$sb".so; do
        [ -e "$lib" ] || continue
        $pin "$work/bin/bench" "$s" "$lib" | sed "s/^/$r,/"
      done
      for exe in "$exes"/bench_*.exe; do
        case $exe in */bench_report.exe) continue ;; esac
        "$exe" --schemes 2>/dev/null | grep -qx "$s" || continue
        $pin "$exe" "$s" | sed "s/^/$r,/"
      done
    done
    log "pass $r of $REPS done"
    r=$((r + 1))
  done
} > "$work/results.csv"

if $human; then
  echo "## Median TSC ticks per operation"
  echo
  sed 's/^/    /' "$work/meta.txt"
  "$exes/bench_report.exe" < "$work/results.csv"
else
  cat "$work/results.csv"
fi
