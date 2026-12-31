#!/bin/sh
set -eu

bin=${1:?usage: import-crash.sh BINARY}
case $bin in /*) ;; *) bin=$PWD/$bin ;; esac
scratch=$(mktemp -d)
scratch=$(cd "$scratch" && pwd -P)
writer=
cleanup() {
  if [ -n "$writer" ]; then
    kill -KILL "$writer" 2>/dev/null || :
    wait "$writer" 2>/dev/null || :
  fi
  rm -rf "$scratch"
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM
cd "$scratch"
mkdir source destination workspace

fail() { echo "import crash: $*" >&2; exit 1; }
run() { env -i HOME="$home" "$bin" "$@" 2>errors; }
search() { echo "$1" | run search --workspace "$scratch/workspace"; }
sqlite() { env -i HOME="$home" PATH="$PATH" sqlite3 -batch -init /dev/null "$db" "$@"; }

# Put searchable markers on either side of 8 MiB of ordinary message bodies.
seed() {
  id=00000000-0000-4000-8000-00000000000$1
  mkdir -p "$home/.codex/sessions"
  awk -v id="$id" -v folder="$scratch/workspace" -v rows="$2" '
    function prompt(n, text) {
      printf "{\"type\":\"event_msg\",\"payload\":{\"type\":\"item_completed\",\"completed_at_ms\":1767348000000,\"item\":{\"type\":\"UserMessage\",\"id\":\"i%d\",\"content\":[{\"type\":\"text\",\"text\":\"%s\"}]}}}\n", n, text
    }
    BEGIN {
      printf "{\"type\":\"session_meta\",\"payload\":{\"id\":\"%s\",\"cwd\":\"%s\",\"source\":\"cli\"}}\n", id, folder
      if (!rows) { prompt(1, "localmarker"); exit }
      prompt(1, "firstmarker")
      body = "synthetic notes "
      for (i = 0; i < 10; i++) body = body body
      for (i = 1; i <= rows; i++) prompt(i + 1, body i)
      prompt(rows + 2, "lastmarker")
    }
  ' >"$home/.codex/sessions/rollout-$id.jsonl"
  run index >indexed
  grep -q '"index":"current"' indexed || fail 'fixture index incomplete'
}

home=$scratch/source
seed 1 512
archive=$scratch/archive/recall-000001.jsonl
run export "$scratch/archive" >receipt
run verify "$archive" >verified
grep -q '"message":514}' verified || fail 'incomplete archive'

home=$scratch/destination
seed 2 0
db=$home/.local/share/recall/index.db
wal=$db-wal
search localmarker >before
grep -q '"excerpt":"localmarker"' before || fail 'missing local prompt'
run doctor >baseline
[ "$(sqlite 'PRAGMA wal_checkpoint(TRUNCATE)')" = '0|0|0' ] || fail 'checkpoint failed'
[ ! -s "$wal" ] || fail 'nonempty baseline WAL'

# Launch directly so $! names the import, not a shell running a function.
env -i HOME="$home" "$bin" import "$archive" >result 2>errors &
writer=$!
tries=0
while :; do
  kill -0 "$writer" 2>/dev/null || fail 'import exited before spill was observed'
  if [ -s "$wal" ] && [ "$(wc -c <"$wal")" -gt 65536 ]; then break; fi
  tries=$((tries + 1))
  [ "$tries" -le 3000 ] || fail 'timed out waiting for WAL spill'
  sleep 0.01
done
kill -KILL "$writer" || fail 'missed import interruption'
status=0
wait "$writer" 2>/dev/null || status=$?
writer=
[ "$status" -eq 137 ] && [ ! -s result ] || fail 'import did not die mid-write'

# Let Recall be the first reader after the crash. Check the entire committed
# message count too: neither marker alone would catch a partial batch.
search localmarker >after
cmp -s before after || fail 'local citation changed after crash'
run doctor >after
cmp -s baseline after || fail 'source state changed after crash'
for word in firstmarker lastmarker; do
  [ "$(search "$word")" = '{"v":1,"results":[]}' ] || fail 'partial import visible'
done
[ "$(sqlite 'SELECT count(*) FROM messages')" = 1 ] || fail 'partial batch committed'

run import "$archive" >result
search localmarker >after
cmp -s before after || fail 'local citation changed after retry'
for word in firstmarker lastmarker; do
  search "$word" >after
  grep -q "\"excerpt\":\"$word\"" after || fail "$word missing after retry"
done
[ "$(sqlite 'SELECT count(*) FROM messages')" = 515 ] || fail 'wrong message count after retry'
