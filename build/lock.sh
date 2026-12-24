#!/bin/sh
# GitHub keeps Blood's releases and their tags immutable, so its version pins its own packages and package.lock stays out of Git.
set -eu
cd "$(dirname "$0")/.."
version=$(blood --version | cut -d' ' -f2)
blood pkg lock
if grep '^ *url: ' package.lock | grep -qv '"https://github.com/anomalyco/blood.git"' ||
  grep '^ *ref: ' package.lock | grep -Fqv "\"refs/tags/v$version\""; then
  echo "a package comes from outside Blood $version: commit package.lock and stop making it here" >&2
  exit 1
fi
blood pkg fetch
