#!/bin/bash
# End-to-end tests of the standard library: build each program with `xlc` against this repository's stdlib and run it.
#   test/e2e/run.sh [path/to/xlc]        (default: $XLC, else `xlc` on PATH)
#
# Runs natively; when Docker is available, also on Linux aarch64 and x86_64 (cross-built), and on Linux
# armv7 and i686 when the compiler has those targets; when
# `cxrun` (CrossOver/Wine: `cxrun <exe>` runs a Windows executable and returns its exit status) is on
# PATH, also as Windows x86_64 executables.
#
# Environment:
#   XLANG_E2E_FILTER=<regex>   run only the tests whose name matches (a POSIX extended regular expression,
#                              for example `math_` or `^(big|try)$`). Matches the test name, not the leg.
#   XLANG_E2E_JOBS=<n>         concurrent legs (default: the CPU count). Each leg builds in its own process.
#
# A Docker registry failure is a SKIP, not a FAIL: alpine:3 is pulled once up front (3 attempts), and a
# container that never starts (exit 125) is retried once. Only a wrong result or a build error fails.
#
# The legs (one per test and target) run in a pool of XLANG_E2E_JOBS workers: see lib.sh.
set -u
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../src" && pwd)    # the stdlib: this repository's src/ (index.xl at its root, xlang.toml `root`)
xlc=${1:-${XLC:-xlc}}                  # the compiler under test
# `xlc` takes the stdlib as a module root and loads it with `--import`; this function keeps the `"$xlang" build <src> <flags>` calls below
# short. `xlang` holds the function's name, so "$xlang" runs it.
xlbuild() {
  shift                                # the word `build`
  local src=$1; shift
  "$xlc" "$src" -M "std=$root" --import std -DfeatureDefaultAllocator=true "$@"
}
xlang=xlbuild
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
pass=0; fail=0; skip=0
. "$here/lib.sh"
poolInit "$work/count"
echo "e2e: $XLANG_E2E_JOBS concurrent legs${XLANG_E2E_FILTER:+, filter '$XLANG_E2E_FILTER'}"

# name | expected exit code | expected stdout (a `grep -F` substring) | uses OS threads | runs on Windows
tests=(
  "proc_list|0|pid|0|1"
  "process|0|process ok|0|1"
  "env|0|env ok|1|1"
  "pipe|0|pipe ok|0|1"
  "stdlib|0|499500|0|1"
  "fsjson|0||0|1"
  "files|0|files ok|0|1"
  "filemeta|0|filemeta ok|0|1"
  "argv|0|argv ok|0|1"
  "panics|134|before|0|1"
  "panichook|134|outer|0|1"
  "vecpanic|134|before|0|1"
  "assertfail|134|assertfail.xl:7|0|1"
  "trace|134|at middle (|0|1"
  "threads|0|40000|1|1"
  "threadlocal|0|threadlocal ok|1|1"
  "ipv6|0|ipv6 |1|1"
  "poller|0|poller ok|1|1"
  "clock|0|clock ok|1|1"
  "netsockets|0|netsockets ok|1|1"
  "try|0|try ok|0|1"
  "random|0|random ok|0|0"
  "stat|0|stat ok|0|0"
  "print|0|print ok|0|1"
  "printalloc|0|printalloc ok|0|1"
  "printpanic|134|format: 2 placeholders, got 1 arguments|0|1"
  "entry_order|3|initA initB entry finiB finiA|0|1"
)

win_triple=x86_64-pc-windows-msvc

host_os=$(uname -s)

run_one() {   # target-label  binary  expected-exit  expected-text  runner...
  local label=$1 bin=$2 want=$3 text=$4; shift 4
  local out code
  out=$("$@" "$bin" 2>&1); code=$?
  if [ "$code" != "$want" ]; then
    failLine "$label" "exit $code (want $want)" "$out"; return
  fi
  if [ -n "$text" ] && ! grep -qF "$text" <<<"$out"; then
    failLine "$label" "output lacks '$text'" "$out"; return
  fi
  okLine "$label"
  noteSkips "$label" "$out"
}

# The 32-bit Linux legs (armv7 and i686) run when the compiler under test has those targets: a compiler
# release without them reports an unsupported target, and the legs are skipped, not failed.
legs32=0
if "$xlc" "$root/index.xl" --check -DfeatureDefaultAllocator=true --target armv7-unknown-linux-gnueabihf >/dev/null 2>&1 &&
   "$xlc" "$root/index.xl" --check -DfeatureDefaultAllocator=true --target i686-unknown-linux-gnu >/dev/null 2>&1; then
  legs32=1
fi
platforms=(arm64 amd64)
[ "$legs32" = 1 ] && platforms+=(arm/v7 386)

# Pulls alpine:3 for every platform before any test: up to 3 attempts each, waiting 5 and then 15
# seconds between attempts. Returns 1 when a pull still fails.
pull_images() {
  local plat try delay=(5 15 30)
  for plat in "${platforms[@]}"; do
    for try in 1 2 3; do
      docker pull -q --platform "linux/$plat" alpine:3 >/dev/null 2>&1 && break
      [ "$try" = 3 ] && return 1
      sleep "${delay[$((try - 1))]}"
    done
  done
}

# Docker tests per run: one Linux leg per test and platform. They are counted as skipped when the registry is unavailable.
docker_legs=$(( ${#platforms[@]} * ${#tests[@]} ))
docker_ok=0
if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
  if pull_images; then
    docker_ok=1
  else
    echo "docker: alpine:3 unavailable, $docker_legs tests skipped"
    skip=$((skip + docker_legs))
  fi
fi

## Runs a Linux binary in a container; prints its output, returns its exit code (125 when the container
## never started, 124 on timeout). Each call uses its own container id, so parallel legs do not collide.
docker_run() {  # platform binary error-file
  local plat=$1 bin=$2 err=$3 cid
  cid=$(docker run -d --platform "linux/$plat" -v "$(dirname "$bin")":/w alpine:3 "/w/$(basename "$bin")" 2>"$err") || return 125
  for _ in $(seq 1 120); do
    [ "$(docker inspect -f '{{.State.Running}}' "$cid")" = "false" ] && break
    sleep 0.5
  done
  if [ "$(docker inspect -f '{{.State.Running}}' "$cid")" = "true" ]; then
    docker kill "$cid" >/dev/null; docker rm -f "$cid" >/dev/null; echo "timeout"; return 124
  fi
  docker logs "$cid" 2>&1
  local code; code=$(docker inspect -f '{{.State.ExitCode}}' "$cid")
  docker rm -f "$cid" >/dev/null
  return "$code"
}

## One Linux leg of a test: cross-build, then run it in the platform's container.
linuxLeg() {  # name src plat triple want text
  local name=$1 src=$2 plat=$3 triple=$4 want=$5 text=$6
  local tag=${plat//\//}                 # arm/v7 -> armv7: a file name and a label
  local out code err bin="$work/$name.$tag"
  if ! "$xlang" build "$src" --target "$triple" -o "$bin" 2>"$work/$name.$tag.err"; then
    failLine "linux-$tag/$name" "build" "$(cat "$work/$name.$tag.err")"; return
  fi
  err=$work/docker.$name.$tag.err
  out=$(docker_run "$plat" "$bin" "$err"); code=$?
  # 125: the container never started (registry or daemon error); retry once, then SKIP
  [ "$code" = 125 ] && { out=$(docker_run "$plat" "$bin" "$err"); code=$?; }
  if [ "$code" = 125 ]; then
    skipLine "linux-$tag/$name" "docker: $(head -1 "$err" 2>/dev/null)"; return
  fi
  if [ "$code" != "$want" ] || { [ -n "$text" ] && ! grep -qF "$text" <<<"$out"; }; then
    failLine "linux-$tag/$name" "exit $code (want $want)" "$out"; return
  fi
  okLine "linux-$tag/$name"
  noteSkips "linux-$tag/$name" "$out"
}

## One Windows leg of a test: cross-build, then run it under CrossOver/Wine.
windowsLeg() {  # name src want text
  local name=$1 src=$2 want=$3 text=$4 out code bin=$work/$name.exe
  if ! "$xlang" build "$src" --target "$win_triple" -o "$bin" 2>"$work/$name.exe.err"; then
    failLine "windows/$name" "build" "$(cat "$work/$name.exe.err")"; return
  fi
  out=$(cxrun "$bin" 2>&1 | grep -v dosdevices; exit "${PIPESTATUS[0]}"); code=$?
  if [ "$code" != "$want" ] || { [ -n "$text" ] && ! grep -qF "$text" <<<"$out"; }; then
    failLine "windows/$name" "exit $code (want $want)" "$out"; return
  fi
  okLine "windows/$name"
  noteSkips "windows/$name" "$out"
}

## Every leg of one test: native, then the two Linux containers, then Windows when available.
testLegs() {  # name want text win
  local name=$1 want=$2 text=$3 win=$4 src=$here/$1.xl
  if "$xlang" build "$src" -o "$work/$name" 2>"$work/$name.err"; then
    run_one "$host_os/$name" "$work/$name" "$want" "$text" env
  else
    failLine "$host_os/$name" "build" "$(cat "$work/$name.err")"
  fi
  if [ "$docker_ok" = 1 ]; then
    poolRun linuxLeg "$name" "$src" arm64 aarch64-unknown-linux-gnu "$want" "$text"
    poolRun linuxLeg "$name" "$src" amd64 x86_64-unknown-linux-gnu "$want" "$text"
    if [ "$legs32" = 1 ]; then
      poolRun linuxLeg "$name" "$src" arm/v7 armv7-unknown-linux-gnueabihf "$want" "$text"
      poolRun linuxLeg "$name" "$src" 386 i686-unknown-linux-gnu "$want" "$text"
    fi
  fi
  if [ "$win" = 1 ] && command -v cxrun >/dev/null 2>&1; then
    poolRun windowsLeg "$name" "$src" "$want" "$text"
  fi
}

# Threads in a process with a C library: `pthread_create` starts them (src/sys/linux.xl).
if [ "$host_os" = Linux ]; then
  for name in threads threadlocal env; do
    wantName "$name" || continue
    if "$xlang" build "$here/$name.xl" --crt=dynamic -o "$work/$name.crt" 2>"$work/$name.crt.err"; then
      run_one "$host_os/$name (C library)" "$work/$name.crt" 0 "" env
    else
      failLine "$host_os/$name (C library)" "build" "$(cat "$work/$name.crt.err")"
    fi
  done
fi

# The inline test runner, native only: built with `--test` when the compiler has it (xlc docs/tests.md),
# run with `--format=json`; two tests fail, so the exit is 1, and every result line is checked. `--exact`
# takes whole names: `add` is only a part of two.
if wantName inline && "$xlc" --help 2>/dev/null | grep -q -- '--test '; then
  if "$xlang" build "$here/inline.xl" --test -o "$work/inline" 2>"$work/inline.err"; then
    out=$("$work/inline" --format=json 2>&1); code=$?
    exact=$("$work/inline" --format=json --exact add addWorks 2>&1)
    if [ "$code" = 1 ] && grep -qF '"event":"pass","index":0,"name":"addWorks"' <<<"$out" &&
      grep -qF '"message":"assertion failed"' <<<"$out" && grep -qF '"name":"outOfBounds"' <<<"$out" &&
      grep -qF '"event":"done","passed":2,"failed":2' <<<"$out" && ! grep -qF 'main is not' <<<"$out" &&
      grep -qF '"event":"start","count":1}' <<<"$exact"; then
      okLine "$host_os/inline"
    else
      failLine "$host_os/inline" "exit $code (want 1)" "$out$exact"
    fi
  else
    failLine "$host_os/inline" "build" "$(cat "$work/inline.err")"
  fi
fi

# The stdlib without an OS: a kernel that QEMU boots, x86-64 only. Built everywhere, run where QEMU is installed.
bareLeg() {  # optimization level
  local kernel=$work/bare$1 out code
  if ! "$xlc" "$here/bare/x86_64.xl" -M "std=$root" --import std/runtime --import std/mem -DfeatureDefaultAllocator=true \
       --target x86_64-unknown-none "$1" -o "$kernel" 2>"$kernel.err"; then
    failLine "bare/x86_64$1" "build" "$(cat "$kernel.err")"; return
  fi
  command -v qemu-system-x86_64 >/dev/null 2>&1 || { skipLine "bare/x86_64$1" "no qemu-system-x86_64: built, not booted"; return; }
  out=$(timeout 120 qemu-system-x86_64 -cpu max -m 256 -kernel "$kernel" -display none -serial stdio -no-reboot \
        -device isa-debug-exit,iobase=0xf4,iosize=4 2>&1); code=$?
  if [ "$code" = 33 ]; then okLine "bare/x86_64$1"; else failLine "bare/x86_64$1" "exit $code (want 33)" "$out"; fi
}
if wantName bare; then
  for level in -O0 -O2; do poolRun bareLeg "$level"; done
fi

# WebAssembly with WASI preview 1, in Node (wasi/host.mjs): what `std/sys/wasi` gives, and the programs that need no more than that.
# A compiler without the target skips them.
wasi_triple=wasm32-wasip1
wasi=("wasi/wasi|0|wasi ok" "stdlib|0|499500" "fsjson|0|" "files|0|files ok" "panics|134|before" "vecpanic|134|before"
      "try|0|try ok" "panichook|134|outer" "clock|0|clock ok" "random|0|random ok" "stat|0|stat ok" "print|0|print ok" "printalloc|0|printalloc ok"
      "entry_order|3|initA initB entry finiB finiA")
wasiLeg() {  # name want text level
  local name=$1 want=$2 text=$3 level=$4 out code
  local label="wasi/${1##*/}$4" module="$work/wasi.${1##*/}$4.wasm"
  if ! "$xlang" build "$here/$name.xl" --target "$wasi_triple" "$level" -o "$module" 2>"$module.err"; then
    failLine "$label" "build" "$(cat "$module.err")"; return
  fi
  command -v node >/dev/null 2>&1 || { skipLine "$label" "no node: built, not run"; return; }
  out=$(node --no-warnings "$here/wasi/host.mjs" "$module" "$module.root" a "" "c d" 2>&1); code=$?
  if [ "$code" != "$want" ] || { [ -n "$text" ] && ! grep -qF "$text" <<<"$out"; }; then
    failLine "$label" "exit $code (want $want)" "$out"; return
  fi
  okLine "$label"
}
if "$xlc" "$root/index.xl" --check -DfeatureDefaultAllocator=true --target "$wasi_triple" 2>"$work/wasi.err"; then
  for t in "${wasi[@]}"; do
    IFS='|' read -r name want text <<<"$t"
    wantName "wasi/${name##*/}" || continue
    for level in -O0 -O3; do poolRun wasiLeg "$name" "$want" "$text" "$level"; done
  done
elif grep -qi "target" "$work/wasi.err" && ! grep -qE 'E07[0-9][0-9]' "$work/wasi.err"; then
  wantName wasi && skipLine wasi "the compiler has no target $wasi_triple"
else
  wantName wasi && failLine wasi "the stdlib does not type-check" "$(cat "$work/wasi.err")"
fi

# WebAssembly without WASI, for a page, which page/page.mjs plays in Node. A compiler without the target skips it.
page_triple=wasm32-unknown-unknown
pageLeg() {  # level
  local label="page/page$1" module="$work/page$1.wasm" out
  if ! "$xlang" build "$here/page/page.xl" --target "$page_triple" "$1" -o "$module" 2>"$module.err"; then
    failLine "$label" "build" "$(cat "$module.err")"; return
  fi
  command -v node >/dev/null 2>&1 || { skipLine "$label" "no node: built, not run"; return; }
  if out=$(node "$here/page/page.mjs" "$module" 2>&1); then okLine "$label"; else failLine "$label" "a check failed" "$out"; fi
}
if wantName page; then
  if "$xlc" "$root/index.xl" --check -DfeatureDefaultAllocator=true --target "$page_triple" 2>"$work/page.err"; then
    for level in -O0 -O3; do poolRun pageLeg "$level"; done
  elif grep -qi "target" "$work/page.err" && ! grep -qE 'E07[0-9][0-9]' "$work/page.err"; then
    skipLine page "the compiler has no target $page_triple"
  else
    failLine page "the stdlib does not type-check" "$(cat "$work/page.err")"
  fi
fi

for t in "${tests[@]}"; do
  IFS='|' read -r name want text threads win <<<"$t"
  wantName "$name" || continue
  testLegs "$name" "$want" "$text" "$win"
done
poolWait

# Panics and C++ exceptions (wincxx.xl): needs a clang that makes the C++ object for Windows.
if wantName wincxx && command -v cxrun >/dev/null 2>&1 && command -v clang >/dev/null 2>&1; then
  if clang --target="$win_triple" -O2 -fms-extensions -Xclang -fexceptions -Xclang -fcxx-exceptions -c "$here/wincxx.cpp" -o "$work/wincxx.obj" 2>"$work/wincxx.err" &&
    "$xlang" build "$here/wincxx.xl" "$work/wincxx.obj" --allow W0301 --target "$win_triple" -o "$work/wincxx.exe" 2>>"$work/wincxx.err"; then
    run_one "windows/wincxx" "$work/wincxx.exe" 0 "wincxx ok" cxrun
  else
    failLine "windows/wincxx" "build" "$(cat "$work/wincxx.err")"
  fi
fi

# Entry-model rules, checked at compile time: name | build flags | expected (a diagnostic code that the
# build output must contain, or `ok`: the build must succeed). Native only; no run, no Docker.
diags=(
  "diag_noentry||E0739"
  "diag_twoentry||E0753"
  "diag_badsig||E0752"
  "diag_init_args||E0729"
  "diag_static_entry|--emit=static|E0754"
  "diag_shared_args|--emit=shared|E0755"
  "diag_slice_readonly||E0716"
  "diag_iface_stack||E0760"
  "diag_assert_messages||E0709"
  "diag_derive_pointer||a raw pointer that a copy would share"
  "diag_derive_class_clone||has the base class \`Base\`, whose fields"
  "diag_derive_class_default||has an \`init\`, which a literal of its fields would skip"
  "diag_derive_class_drop||has a \`drop\`, so its fields"
  "diag_derive_base_equality||derive(equality): the base class \`Base\` needs"
  "diag_derive_base_display||derive(display): the base class \`Middle\` needs"
  "diag_derive_base_hashkey||derive(hashKey): the base class \`Middle\` needs"
  "diag_derive_fn||which has no default"
  "diag_derive_noclone||self.names.clone()"
  "diag_derive_nodefault||Color.defaultValue()"
  "entry_order||ok"
  "trace|--backtrace=off|ok"
  "shared_hook|--emit=static|ok"
)
for d in "${diags[@]}"; do
  IFS='|' read -r name flags want <<<"$d"
  wantName "diag/${name}" || continue
  out=$("$xlang" build "$here/$name.xl" $flags -o "$work/$name.out" 2>&1); code=$?
  if { [ "$want" = ok ] && [ "$code" = 0 ]; } || { [ "$want" != ok ] && [ "$code" != 0 ] && grep -qF "$want" <<<"$out"; }; then
    okLine "diag/$name"
  else
    failLine "diag/$name" "want $want" "$out"
  fi
done

# Shared-library load hook: the @init of a library runs when it is loaded before the host's @entry.
# Exercised on macOS only (DYLD_INSERT_LIBRARIES); Linux and Windows are open in xlang-docs/known-limitations.md.
if [ "$host_os" = Darwin ] && wantName shared_hook; then
  if "$xlang" build "$here/shared_hook.xl" --emit=shared -o "$work/libshared_hook.dylib" 2>"$work/hook.err" &&
     "$xlang" build "$here/shared_host.xl" -o "$work/shared_host" 2>>"$work/hook.err"; then
    out=$(DYLD_INSERT_LIBRARIES="$work/libshared_hook.dylib" "$work/shared_host" 2>&1); code=$?
    if [ "$code" = 0 ] && [ "$(head -1 <<<"$out")" = "lib up" ] && grep -qF "host" <<<"$out"; then
      okLine "$host_os/shared_hook load"
    else
      failLine "$host_os/shared_hook load" "exit $code" "$out"
    fi
  else
    failLine "$host_os/shared_hook load" "build" "$(cat "$work/hook.err")"
  fi
fi

# Package system (local git repositories, no network): see packages.sh. The package manager is a command of the `xlang` CLI, not of
# the compiler, so these cases run only where that CLI is installed.
if command -v xlang >/dev/null 2>&1; then
  compiler_call=$xlang; xlang=$(command -v xlang)
  . "$here/packages.sh"
  xlang=$compiler_call
else
  wantName packages && skipLine packages "the xlang CLI is not installed"
fi

countLoad
echo "e2e: $pass passed, $fail failed, $skip skipped"
[ "$fail" = 0 ]
