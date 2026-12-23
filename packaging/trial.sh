#!/bin/sh
set -eu

archive=$1
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT

want=$(cut -d' ' -f1 "$archive.sha256")
[ "$(openssl dgst -sha256 -r "$archive" | cut -d' ' -f1)" = "$want" ] || { echo "$archive does not match its checksum" >&2; exit 1; }
tar -xzf "$archive" -C "$dir"
bin=$dir/$(basename "$archive" .tar.gz)/recall

case "$(uname -s)" in
  Darwin)
    if [ -n "${TEAM_ID:-}" ]; then
      codesign --verify --strict --check-notarization -R "=anchor apple generic and certificate leaf[subject.OU] = \"$TEAM_ID\" and notarized" "$bin"
    fi
    offline() { sandbox-exec -p '(version 1)(allow default)(deny network*)' "$@"; }
    ;;
  *) offline() { sudo unshare --net -- setpriv --reuid "$(id -u)" --regid "$(id -g)" --clear-groups "$@"; } ;;
esac
if offline curl -s --max-time 5 https://github.com >/dev/null 2>&1; then
  echo "the network is still reachable" >&2
  exit 1
fi
offline /bin/sh build/smoke.sh "$bin"
"$bin" --version
