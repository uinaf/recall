#!/bin/sh
set -eu

bin=$1
actual=$(env -i "$bin" --version)
expected="recall 0.0.0 (sqlite 3.55.0)"
if [ "$actual" != "$expected" ]; then
  echo "expected '$expected', got '$actual'" >&2
  exit 1
fi
status=0
env -i "$bin" --unknown >/dev/null 2>&1 || status=$?
if [ "$status" -ne 2 ]; then
  echo "expected exit 2 for unknown arguments, got $status" >&2
  exit 1
fi
