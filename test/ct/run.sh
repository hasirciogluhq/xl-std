#!/bin/bash
# Checks with valgrind that the crypto does not branch on a secret and does not take an address from one (secrets.xl). Linux, with
# valgrind (and its headers) and a C compiler. Needs xlc on PATH or in XLC.
#
#   test/ct/run.sh
#
# A few branches do depend on a secret and are meant to: whether a scalar is in range, whether a signature came out. Their line in
# the source ends in `// ct: public`, and the check passes over them.
set -u

here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
xlc=${XLC:-xlc}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

cc -c -O2 -fno-stack-protector "$here/secret.c" -o "$work/secret.o" || exit 1
for level in -O0 -O2; do
    "$xlc" "$here/secrets.xl" "$work/secret.o" -M "std=$root/src" --import std -DfeatureDefaultAllocator=true -g1 $level \
        -o "$work/secrets$level" || exit 1
done

# The places of the reports in a log, as file:line of the innermost frame, without the ones marked as public. For the final comparison
# in `bnIsZero`, which the compiler puts into its caller, that is the frame of the caller.
leaks() {
    awk '/depends on uninitialised|Use of uninitialised|uninitialised byte/ { want = 1; next }
         want && / (at|by) 0x/ { if (/ at 0x/ && /::bnIsZero /) next; print; want = 0 }' "$1" | sort | uniq -c |
        while IFS= read -r report; do
            place=$(printf '%s' "$report" | sed -nE 's/.*\(([^()]+\.xl):([0-9]+)\)$/\1 \2/p')
            if [ -n "$place" ]; then
                file=${place% *}
                line=${place#* }
                if find "$root/src" -name "$file" -exec sed -n "${line}p" {} \; | grep -q '// ct: public$'; then continue; fi
            fi
            printf '%s\n' "$report"
        done
}

check() {
    local what=$1 level=$2 log=$work/$1$2.log
    if ! valgrind --error-limit=no --num-callers=6 "$work/secrets$level" "$what" >"$log" 2>&1 || ! grep -q "^done $what" "$log"; then
        echo "FAIL $what $level: did not run"
        tail -20 "$log"
        return 1
    fi
    leaks "$log" >"$log.leaks"
    if [ "$what" = leak ]; then
        [ -s "$log.leaks" ] && { echo "ok   $what $level: reported, as it should be"; return 0; }
        echo "FAIL $what $level: a branch on a secret was not reported"
        return 1
    fi
    if [ -s "$log.leaks" ]; then
        echo "FAIL $what $level: depends on a secret"
        cat "$log.leaks"
        return 1
    fi
    echo "ok   $what $level"
}

failed=0
jobs=()
for level in -O0 -O2; do
    for what in leak numbers aes p256 p384 secp256k1 p521 rsa exchange edwards; do
        check "$what" "$level" >"$work/$what$level.out" &
        jobs+=("$!:$what$level")
        while [ "$(jobs -rp | wc -l)" -ge "$(nproc)" ]; do sleep 0.1; done
    done
done
for job in "${jobs[@]}"; do
    wait "${job%%:*}" || failed=1
    cat "$work/${job#*:}.out"
done
exit $failed
