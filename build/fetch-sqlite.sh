#!/bin/sh
set -eu

archive=sqlite-amalgamation-3550000
url=https://sqlite.org/2026/$archive.zip
sha256=c3408626159420e3096ff78825648787eb92e3e1250ecbae1ea096cfeb1fd782

root=$(cd "$(dirname "$0")/.." && pwd)
vendor=$root/native/vendor
if [ -f "$vendor/sqlite3.c" ] && [ -f "$vendor/sqlite3.h" ] &&
  [ "$(cat "$vendor/.sha256" 2>/dev/null || true)" = "$sha256" ]; then
  exit 0
fi

mkdir -p "$vendor"
tmp=$(mktemp -d "$vendor/.fetch.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
curl -fsSL --retry 3 --retry-all-errors --max-time 120 "$url" -o "$tmp/sqlite.zip"
actual=$(openssl dgst -sha256 -r "$tmp/sqlite.zip" | cut -d' ' -f1)
if [ "$actual" != "$sha256" ]; then
  echo "checksum mismatch for $url: expected $sha256, got $actual" >&2
  exit 1
fi
unzip -q "$tmp/sqlite.zip" -d "$tmp"
echo "$sha256" > "$tmp/.sha256"
mv -f "$tmp/$archive/sqlite3.c" "$tmp/$archive/sqlite3.h" "$tmp/.sha256" "$vendor/"
