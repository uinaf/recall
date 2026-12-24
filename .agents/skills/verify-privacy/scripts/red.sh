#!/bin/sh
# Shows that each check of drive.sh can fail: on the release before the fixes, and on two builds with a planted bug.
# red.sh --write records the lists of failed checks again.
set -eu

here=$(cd "$(dirname "$0")/.." && pwd)
root=$(cd "$here/../../.." && pwd)
cd "$root"
blood=$(mise which blood)
tree=$(mktemp -d)
trap 'rm -rf "$tree"' EXIT

# try VARIANT BIN
try() {
  status=0
  sh "$here/scripts/drive.sh" "$2" "$root/dist/verify-privacy/$1" >"$tree/log" 2>&1 || status=$?
  [ "$status" -eq 1 ] || { cat "$tree/log" >&2; echo "$1: exit $status, not 1" >&2; exit 2; }
  sed -n 's/^FAIL //p' "$root/dist/verify-privacy/$1/result.txt" >"$tree/$1.txt"
  if [ "$mode" = --write ]; then cp "$tree/$1.txt" "$here/red/$1.txt"; fi
  diff "$here/red/$1.txt" "$tree/$1.txt" || { echo "$1: other checks fail than recorded" >&2; exit 1; }
  echo "$1: $(wc -l <"$tree/$1.txt" | tr -d ' ') checks fail, as recorded"
}
mode=${1:-}

mise run privacy >"$tree/log" 2>&1 || { cat "$tree/log" >&2; echo "the current code does not pass" >&2; exit 2; }
sed 's/^ok //' dist/verify-privacy/run/result.txt | sort >"$tree/all"

try v0.7.0 "$(mise x github:uinaf/recall@0.7.0 -- sh -c 'command -v recall')"
for name in open closed; do
  mkdir "$tree/$name"
  git ls-files -z | xargs -0 tar -cf - native/vendor package.lock | tar -xf - -C "$tree/$name"
  (
    cd "$tree/$name"
    git init -q
    git apply "$here/red/$name.patch"
    "$blood" pkg fetch
    "$blood" build --dev recall.main -o recall
  ) >"$tree/log" 2>&1 || { cat "$tree/log" >&2; echo "$name: the patch or the build is broken" >&2; exit 2; }
  try "$name" "$tree/$name/recall"
done

cat "$here"/red/*.txt | sort -u | comm -23 "$tree/all" - >"$tree/never"
[ ! -s "$tree/never" ] || { cat "$tree/never"; echo "these checks were never seen to fail" >&2; exit 1; }
echo "each of the $(wc -l <"$tree/all" | tr -d ' ') checks fails on at least one variant"
