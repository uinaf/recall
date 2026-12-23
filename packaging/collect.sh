#!/bin/sh
set -eu

version=$1
cd "$2"
for target in linux-arm64 linux-x64 macos-arm64; do
  [ -f "recall-$version-$target.tar.gz" ] || { echo "no $target archive for $version" >&2; exit 1; }
done
[ "$(ls ./*.tar.gz | wc -l)" -eq 3 ] || { echo "unexpected archives" >&2; exit 1; }
cat ./*.sha256 >SHA256SUMS
openssl dgst -sha256 -r ./*.tar.gz | sed 's/ \*\.\//  /' | cmp - SHA256SUMS
