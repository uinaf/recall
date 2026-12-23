#!/bin/sh
set -eu

version=$1
echo "$version" | grep -Eqx '(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)' || { echo "$version is not a release version" >&2; exit 1; }
for file in cli/main.blood cli/package.blood build/smoke.sh; do
  grep -q '0\.0\.0' "$file" || { echo "$file has no version to replace" >&2; exit 1; }
  sed "s/0\.0\.0/$version/g" "$file" >"$file.new"
  cat "$file.new" >"$file"
  rm "$file.new"
done
