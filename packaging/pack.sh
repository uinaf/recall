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
mkdir -p "$out/$name/docs"
cp docs/reference.md "$out/$name/docs/"
cp "$bin" "$out/$name/recall"
cp README.md LICENSE packaging/NOTICE "$out/$name/"
packaging/archive.sh "$out/$name"
