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
#   XLANG_E2E_NET=1            adds the tests that need the Internet.
#   XLANG_E2E_S3=1             adds s3.xl, which needs an S3-compatible server on 127.0.0.1:18333 with the
#                              access key testkey / testsecret, for example SeaweedFS:
#   docker run -d -p 18333:8333 -v "$PWD/test/e2e/seaweedfs.json:/etc/seaweedfs/s3.json" chrislusf/seaweedfs server -s3 -s3.config=/etc/seaweedfs/s3.json
#
# A Docker registry failure is a SKIP, not a FAIL: alpine:3 is pulled once up front (3 attempts), and a
# container that never starts (exit 125) is retried once. Only a wrong result or a build error fails.
#
# The independent legs (one per test and target) run in a pool of XLANG_E2E_JOBS workers: see lib.sh. The
# server/client pairs keep their own sequential loop, because each one needs a free port and a running peer.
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
trap 'rm -rf "$work"; [ -n "${spid:-}" ] && kill "$spid" 2>/dev/null' EXIT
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
  "archive|0|archive ok|0|0"
  "argv|0|argv ok|0|1"
  "panics|134|before|0|1"
  "panichook|134|outer|0|1"
  "vecpanic|134|before|0|1"
  "threads|0|40000|1|1"
  "threadlocal|0|threadlocal ok|1|1"
  "ipv6|0|ipv6 |1|1"
  "poller|0|poller ok|1|1"
  "netsockets|0|netsockets ok|1|1"
  "tlsover|0|tlsover ok|1|1"
  "httpconcurrent|0|httpconcurrent ok|1|1"
  "try|0|try ok|0|1"
  "random|0|random ok|0|0"
  "stat|0|stat ok|0|0"
  "print|0|print ok|0|1"
  "printalloc|0|printalloc ok|0|1"
  "printpanic|134|format: 2 placeholders, got 1 arguments|0|1"
  "entry_order|3|initA initB entry finiB finiA|0|1"
)
[ "${XLANG_E2E_NET:-}" = 1 ] && tests+=("https|0|https ok|0|1")

# server program | client program | text the client prints on success. The server runs in the background
# (it serves until the client asks it to quit); the client's exit status and output are the result.
# Each pair runs with an RSA and an ECDSA certificate (`-D tlsEc=1`), unoptimized and at -O2 (the release
# builds of `xl` are -O2, so a bug that only shows under optimization must fail here), each on its own port.
# The TLS pair also runs with the server limited to TLS 1.2 (`-D tls12=1`).
pairs=(
  "tlsserver|tlsclient|tlsclient ok"
  "httpsserver|httpsclient|httpsclient ok"
)
port=15000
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

# Docker tests per run: one Linux leg per test and platform, and four legs per server/client pair (2
# certificates x the 2 64-bit architectures). They are counted as skipped when the registry is unavailable.
docker_legs=$(( ${#platforms[@]} * ${#tests[@]} + 4 * ${#pairs[@]} ))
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

# S3 runs natively only: the server listens on the host's loopback, which a Docker container does not reach.
if [ "${XLANG_E2E_S3:-}" = 1 ] && wantName s3; then
  if "$xlang" build "$here/s3.xl" -o "$work/s3" 2>"$work/s3.err"; then
    run_one "$host_os/s3" "$work/s3" 0 "s3 ok" env
  else
    failLine "$host_os/s3" "build" "$(cat "$work/s3.err")"
  fi
fi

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

# Server/client pairs (TLS 1.3 server, HTTPS server): see `pairs` above. These stay sequential: each needs
# its own port and a live peer, so overlapping them would only make a failure harder to attribute.
run_pair() {   # label server-bin client-bin text mode(native|docker:PLAT|windows) port retry(1: also try a TLS 1.3 HelloRetryRequest)
  local label=$1 srv=$2 cli=$3 text=$4 mode=$5 port=$6 retry=$7 out code
  case "$mode" in
    native)
      "$srv" >"$work/srv.log" 2>&1 & spid=$!
      # wait until the server accepts on its port (up to 10 s), instead of a fixed sleep that races a loaded machine
      for _ in $(seq 100); do (exec 3<>"/dev/tcp/127.0.0.1/$port") 2>/dev/null && break; sleep 0.1; done
      # A client whose only key share is for a group the server lacks (P-521 here, X25519MLKEM768 in OpenSSL 3.5)
      # must get a HelloRetryRequest. Before the client below, which ends the server.
      if [ "$retry" = 1 ] && command -v openssl >/dev/null 2>&1; then
        out=$(printf 'GET /\r\n\r\n' | openssl s_client -connect "127.0.0.1:$port" -tls1_3 -groups P-521:X25519 -quiet 2>&1)
        if ! grep -qF "hello tls13" <<<"$out"; then
          kill "$spid" 2>/dev/null; wait "$spid" 2>/dev/null; spid=
          failLine "$label" "HelloRetryRequest" "$out"; return
        fi
      fi
      out=$("$cli" 2>&1); code=$?
      ;;
    docker:*)
      local plat=${mode#docker:} try
      for try in 1 2; do   # 125: the container never started; retried once, then SKIP
        out=$(docker run --rm --platform "linux/$plat" -v "$(dirname "$srv")":/w alpine:3 sh -c \
          "/w/$(basename "$srv") >/dev/null 2>&1 & sleep 1; /w/$(basename "$cli")" 2>&1); code=$?
        [ "$code" != 125 ] && break
      done
      if [ "$code" = 125 ]; then
        skipLine "$label" "docker: $(head -1 <<<"$out")"; return
      fi
      ;;
    windows)
      cxrun "$srv" >"$work/srv.log" 2>&1 & spid=$!
      sleep 6
      out=$(cxrun "$cli" 2>&1 | grep -v dosdevices; exit "${PIPESTATUS[0]}"); code=$?
      ;;
  esac
  if [ -n "${spid:-}" ]; then
    # the server ends itself after `/quit`; give it a moment, then make sure it is gone
    for _ in 1 2 3 4 5 6; do kill -0 "$spid" 2>/dev/null || break; sleep 0.5; done
    kill "$spid" 2>/dev/null; wait "$spid" 2>/dev/null; spid=
  fi
  if [ "$code" != 0 ] || ! grep -qF "$text" <<<"$out"; then
    failLine "$label" "exit $code" "$out"
  else
    okLine "$label"
  fi
}

for p in "${pairs[@]}"; do
  IFS='|' read -r srvname cliname text <<<"$p"
  wantName "$srvname" || wantName "$cliname" || continue
  variants="rsa ec rsa-O2 ec-O2"
  [ "$srvname" = tlsserver ] && variants="$variants rsa-12 ec-12"   # the server limited to TLS 1.2
  for variant in $variants; do
    cert=${variant%%-*}
    extra=(); [ "$cert" = ec ] && extra=(-D tlsEc=1)
    case "$variant" in
      *-O2) extra+=(-O2) ;;
      *-12) extra+=(-D tls12=1) ;;
    esac
    cert=$variant
    port=$((port + 1))
    retry=0; [ "$srvname" = tlsserver ] && [[ $variant != *-12 ]] && retry=1
    legs=("native:$host_os")
    [ "$docker_ok" = 1 ] && legs+=("docker:arm64" "docker:amd64")
    command -v cxrun >/dev/null 2>&1 && legs+=("windows:windows")
    for leg in "${legs[@]}"; do
      mode=${leg%%:*}; arg=${leg#*:}
      target=(); suffix=$arg; runmode=native
      case "$mode" in
        docker)
          if [ "$arg" = arm64 ]; then target=(--target aarch64-unknown-linux-gnu); else target=(--target x86_64-unknown-linux-gnu); fi
          runmode=docker:$arg ;;
        windows) target=(--target "$win_triple"); runmode=windows; suffix=windows ;;
      esac
      ext=""; [ "$mode" = windows ] && ext=.exe
      s=$work/$srvname.$cert.$suffix$ext; c=$work/$cliname.$cert.$suffix$ext
      # (`${a[@]+"${a[@]}"}`: an empty array is not an unbound variable under `set -u` in bash 3.2)
      if "$xlang" build "$here/$srvname.xl" ${target[@]+"${target[@]}"} -D "tlsPort=$port" ${extra[@]+"${extra[@]}"} -o "$s" 2>"$work/pair.err" &&
         "$xlang" build "$here/$cliname.xl" ${target[@]+"${target[@]}"} -D "tlsPort=$port" ${extra[@]+"${extra[@]}"} -o "$c" 2>>"$work/pair.err"; then
        run_pair "$suffix/$srvname+$cliname/$cert" "$s" "$c" "$text" "$runmode" "$port" "$retry"
      else
        failLine "$suffix/$srvname+$cliname/$cert" "build" "$(cat "$work/pair.err")"
      fi
    done
  done
done

# The TLS 1.3 client against an openssl server that answers its first ClientHello with a HelloRetryRequest: for another group, for a
# cookie, for both. Native only.
if wantName tlsretry && command -v openssl >/dev/null 2>&1; then
  for args in "-groups P-256" "-groups P-384" "-stateless" "-stateless -groups P-256"; do
    port=$((port + 1))
    label="$host_os/tlsretry ($args)"
    if ! "$xlang" build "$here/tlsretry.xl" -D "tlsPort=$port" -o "$work/tlsretry" 2>"$work/tlsretry.err"; then
      failLine "$label" "build" "$(cat "$work/tlsretry.err")"; break
    fi
    # shellcheck disable=SC2086
    openssl s_server -accept "127.0.0.1:$port" -cert "$here/tls/ec.crt" -key "$here/tls/ec.key" -tls1_3 $args -www >"$work/srv.log" 2>&1 & spid=$!
    for _ in $(seq 100); do grep -q ACCEPT "$work/srv.log" && break; sleep 0.1; done
    run_one "$label" "$work/tlsretry" 0 "tlsretry ok" env
    kill "$spid" 2>/dev/null; wait "$spid" 2>/dev/null; spid=
  done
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
  "entry_order||ok"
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
