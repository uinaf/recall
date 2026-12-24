#!/bin/sh
set -eu

archive=sqlite-amalgamation-3550000
url=https://sqlite.org/2026/$archive.zip
sha256=c3408626159420e3096ff78825648787eb92e3e1250ecbae1ea096cfeb1fd782
source_sha256=d16663a4682aed21b2e595c68d94758b94c1efba655636093cf18f12b4c1df5a
header_sha256=40f64c4288bb9ec835d5f8926bfcbb610e715af625d4041a4d82beaaa3945ed6

root=$(cd "$(dirname "$0")/.." && pwd)
vendor=$root/native/vendor

# check FILE SHA256
check() {
  actual=$(openssl dgst -sha256 -r "$1" | cut -d' ' -f1)
  [ "$actual" = "$2" ] || { echo "checksum mismatch for $1: expected $2, got $actual" >&2; return 1; }
}

if [ -f "$vendor/sqlite3.c" ] && [ -f "$vendor/sqlite3.h" ] &&
  check "$vendor/sqlite3.c" "$source_sha256" && check "$vendor/sqlite3.h" "$header_sha256"; then
  exit 0
fi

mkdir -p "$vendor"
tmp=$(mktemp -d "$vendor/.fetch.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
curl -fsSL --retry 3 --retry-all-errors --max-time 120 "$url" -o "$tmp/sqlite.zip"
check "$tmp/sqlite.zip" "$sha256"
unzip -q "$tmp/sqlite.zip" -d "$tmp"
check "$tmp/$archive/sqlite3.c" "$source_sha256"
check "$tmp/$archive/sqlite3.h" "$header_sha256"
mv -f "$tmp/$archive/sqlite3.c" "$tmp/$archive/sqlite3.h" "$vendor/"
