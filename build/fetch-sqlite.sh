#!/bin/sh
set -eu

archive=sqlite-amalgamation-3550000
url=https://sqlite.org/2026/$archive.zip
sha256=c3408626159420e3096ff78825648787eb92e3e1250ecbae1ea096cfeb1fd782

root=$(cd "$(dirname "$0")/.." && pwd)
vendor=$root/native/vendor
[ "$(cat "$vendor/.sha256" 2>/dev/null || true)" = "$sha256" ] && exit 0

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
curl -fsSL --retry 3 --max-time 120 "$url" -o "$tmp/sqlite.zip"
actual=$(openssl dgst -sha256 -r "$tmp/sqlite.zip" | cut -d' ' -f1)
if [ "$actual" != "$sha256" ]; then
  echo "checksum mismatch for $url: expected $sha256, got $actual" >&2
  exit 1
fi
unzip -q "$tmp/sqlite.zip" -d "$tmp"
rm -rf "$vendor"
mkdir -p "$vendor"
cp "$tmp/$archive/sqlite3.c" "$tmp/$archive/sqlite3.h" "$vendor/"
echo "$sha256" > "$vendor/.sha256"
