#!/bin/sh
# src/tls is the source of https://github.com/hasirciogluhq/xl-xls, the TLS library, at the version
# below. std cannot depend on a package that depends on std, and its HTTP client and server need TLS,
# so it carries a copy. Nobody edits the copy: a change goes to xl-xls, is released there, and comes
# here with a new version number.
#
#   scripts/tls.sh sync [checkout]     writes src/tls again
#   scripts/tls.sh check [checkout]    fails when src/tls is not what `sync` would write
#
# `checkout` is a local copy of xl-xls to read instead of the released version, for work on both.
#
# What changes on the way: an import of the stdlib becomes a relative one ("std/net/dns" is
# "../net/dns"), and each file says where it comes from.

set -eu

version=v0.1.1

root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
command=${1:-}
case "$command" in sync | check) ;; *) echo "usage: scripts/tls.sh sync|check [checkout]" >&2; exit 2 ;; esac

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

if [ -n "${2:-}" ]; then
    source=$2/src
else
    curl -fsSL --retry 3 -o "$work/xl-xls.tar.gz" "https://github.com/hasirciogluhq/xl-xls/archive/refs/tags/$version.tar.gz"
    mkdir "$work/release"
    tar -xzf "$work/xl-xls.tar.gz" -C "$work/release" --strip-components=1
    source=$work/release/src
fi

(cd "$source" && find . -name '*.xl' | sed 's|^\./||' | sort) > "$work/files"
mkdir "$work/tls"
while IFS= read -r file; do
    up=../
    case "$file" in */*) up=../../; mkdir -p "$work/tls/${file%/*}" ;; esac
    {
        echo "// Copied from xl-xls by scripts/tls.sh: change it there, not here."
        sed -e "s|\"std/|\"$up|" -e '1s|xl-xls|std/tls|' "$source/$file"
    } > "$work/tls/$file"
done < "$work/files"

if grep -rn '"std"' "$work/tls"; then
    echo "tls: import a file of the stdlib, not all of it" >&2
    exit 1
fi

if [ "$command" = check ]; then
    diff -r "$work/tls" "$root/src/tls" || { echo "tls: src/tls differs from xl-xls $version: scripts/tls.sh sync" >&2; exit 1; }
    echo "tls ok: src/tls is xl-xls $version"
else
    rm -rf "$root/src/tls"
    cp -R "$work/tls" "$root/src/tls"
    echo "tls sync: src/tls is xl-xls ${2:-$version}"
fi
