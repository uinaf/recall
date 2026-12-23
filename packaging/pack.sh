#!/bin/sh
set -eu

bin=$1 out=$2
version=$("$bin" --version | cut -d' ' -f2)
case "$(uname -sm)" in
  "Darwin arm64") target=macos-arm64 ;;
  "Linux x86_64") target=linux-x64 ;;
  "Linux aarch64") target=linux-arm64 ;;
  *) echo "no release for $(uname -sm)" >&2; exit 1 ;;
esac

name=recall-$version-$target
mkdir -p "$out/$name"
cp "$bin" "$out/$name/recall"
cp README.md LICENSE packaging/NOTICE "$out/$name/"
(cd "$out" && COPYFILE_DISABLE=1 tar -czf "$name.tar.gz" "$name" && rm -r "$name" && openssl dgst -sha256 -r "$name.tar.gz" | sed 's/ \*/  /' >"$name.tar.gz.sha256")
echo "$out/$name.tar.gz"
