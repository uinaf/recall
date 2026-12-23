#!/bin/sh
set -eu

name=$(basename "$1")
cd "$(dirname "$1")"
COPYFILE_DISABLE=1 tar -czf "$name.tar.gz" "$name"
rm -r "$name"
openssl dgst -sha256 -r "$name.tar.gz" | sed 's/ \*/  /' >"$name.tar.gz.sha256"
echo "$PWD/$name.tar.gz"
