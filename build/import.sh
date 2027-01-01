#!/bin/sh
set -eu

bin=${1:?usage: import.sh BINARY}
fixtures=$PWD/fixtures/common
case $bin in /*) ;; *) bin=$PWD/$bin ;; esac
scratch=$(mktemp -d)
scratch=$(cd "$scratch" && pwd -P)
trap 'rm -rf "$scratch"' EXIT
cd "$scratch"
mkdir local away twin restored
home=$scratch/local

fail() { echo "import: $*" >&2; exit 1; }

# Keep diagnostics and temporary workspace paths out of the test log.
call() {
  expected=$1
  shift
  status=0
  env -i HOME="$home" "$bin" "$@" >reply 2>errors || status=$?
  [ "$status" = "$expected" ] || fail "$1 exited $status, expected $expected"
}
run() { call 0 "$@"; }

# Inspect only the CLI's JSON, never the index. Ignore the user's sqlite startup file.
sql() {
  env -i HOME="$home" PATH="$PATH" sqlite3 -batch -init /dev/null :memory: \
    "WITH reply(doc) AS (SELECT CAST(readfile('reply') AS TEXT)) SELECT $1 FROM reply;"
}
field() { sql "json_extract(doc, '$.$1')"; }
check() { [ "$(field "$1")" = "$2" ] || fail "$1: expected $2"; }

repo() {
  env -i HOME="$home" PATH="$PATH" GIT_CONFIG_NOSYSTEM=1 git init -q "$1"
  env -i HOME="$home" PATH="$PATH" GIT_CONFIG_NOSYSTEM=1 git -C "$1" remote add origin "$2"
}
repo here git@git.example:demo/app.git
repo there https://git.example/demo/app
repo fork https://git.example/fork/app

# Each pair of lines is a prompt and answer. Appending a pair preserves earlier item IDs.
thread() {
  session=00000000-0000-4000-8000-00000000000$1
  mkdir -p "$home/.codex/sessions"
  {
    printf '{"type":"session_meta","payload":{"id":"%s","cwd":"%s","source":"cli"}}\n' "$session" "$scratch/$2"
    n=0
    while IFS= read -r text; do
      n=$((n + 1))
      kind=UserMessage
      if [ $((n % 2)) = 0 ]; then kind=AgentMessage; fi
      printf '{"type":"event_msg","payload":{"type":"item_completed","completed_at_ms":1767348000000,"item":{"type":"%s","id":"i%s","content":[{"type":"text","text":"%s"}]}}}\n' "$kind" "$n" "$text"
    done
  } >"$home/.codex/sessions/rollout-$session.jsonl"
}

lookup() {
  words=$1 workspace=$scratch/$2
  shift 2
  printf '%s\n' "$words" | run search --workspace "$workspace" "$@"
}
absent() {
  lookup "$1" "$2" --all
  [ "$(cat reply)" = '{"v":1,"results":[]}' ] || fail "$1 visible in $2"
}
blocked() {
  call 3 read "$1" --workspace "$scratch/$2" --all --reply
  check error.code unavailable
}
save() {
  run export "$scratch/$1"
  check counts.source "$2"
  check counts.session "$3"
  check counts.message "$4"
  run verify "$scratch/$1/recall-000001.jsonl"
}

thread 1 here <<'END'
Amber compass local
Stay here.
END
run index
lookup 'amber compass' here
local_id=$(field 'results[0].id')

home=$scratch/away
first='Which route?
Amber compass east. The password is hunter2.'
echo "$first" | thread 2 there
thread 3 fork <<'END'
Amber compass forkonly
Stay on the fork.
END
run index
save old 1 2 4
old=$scratch/old/recall-000001.jsonl
mkdir branch
thread 2 there <<END
$first
Return route?
Northbound tomorrow.
END
run index
save new 1 2 6
new=$scratch/new/recall-000001.jsonl
home=$scratch/branch
# A restored copy can grow in two directions under the same original IDs.
run restore "$old" --to "$home/.local/share/recall"
thread 2 there <<END
$first
Different fork?
Westbound tonight.
END
run index
save divergent 1 2 6

# A different machine has an identical turn in a separate conversation.
home=$scratch/twin
echo "$first" | thread 4 there
thread 1 there <<'END'
Other device same native id
Different answer.
END
run index
save copy 1 2 4

# Only the saved repository evidence can link the old workspace to this one.
mv there retired
home=$scratch/local
run import "$old"
check counts.message 4
run doctor
check index current
check uncovered '[]'
[ "$(sql "json_array_length(doc,'$.sources')")" = 2 ] || fail 'doctor lost a source'
[ "$(sql "(SELECT count(*) FROM json_each(doc,'$.sources') WHERE json_extract(value,'$.provider')='codex' AND json_extract(value,'$.complete')=1 AND json_type(value,'$.root') IS NULL)")" = 1 ] || fail 'expected one archived Codex source'
grep -Fq "\"root\":\"$home/.codex\"" reply || fail 'local root lost'
lookup 'amber compass' here
check 'results[0].id' "$local_id"
check 'replies.results[0].excerpt' 'Amber compass east. The password is [hidden].'
away_id=$(field 'replies.results[0].id')
lookup forkonly fork
fork_id=$(field 'results[0].id')
run read "$fork_id" --workspace "$scratch/fork"
check excerpt 'Amber compass forkonly'

history() {
  run read "$local_id" --workspace "$scratch/here" --reply
  check excerpt 'Stay here.'
  run read "$away_id" --workspace "$scratch/here"
  check excerpt 'Which route?'
  run read "$away_id" --workspace "$scratch/here" --reply
  check excerpt 'Amber compass east. The password is [hidden].'
  absent hunter2 here
  absent forkonly here
  blocked "$fork_id" here
  blocked "$away_id" fork
}
history

# A transfer cut short and a complete file with a bad digest both contain
# the new turn. Neither may publish it, even temporarily across CLI calls.
sed '$d' "$new" >short
sed 's/Northbound/Southbound/' "$new" >changed
echo '{bad' >malformed
ln -s "$new" linked
mkfifo pipe
for bad in malformed short changed linked pipe; do
  call 5 import "$scratch/$bad"
  check error.code invalid_archive
  absent northbound here
  absent southbound here
  history
done

run import "$new"
save latest 2 3 8
checksum=$(field sha256)
run doctor
scan=$(sql "(SELECT json_extract(value,'$.read_ms') FROM json_each(doc,'$.sources') WHERE json_extract(value,'$.detached')=1)")
[ -n "$scan" ] || fail 'missing source scan time'
lookup northbound here
updated_id=$(field 'replies.results[0].id')
run import "$new"
run import "$old"
call 6 import "$scratch/divergent/recall-000001.jsonl"
check error.code conflict
# The two histories part at this prompt. Name its record, and show none of its text.
parted=$(sed -n 's/^{"type":"message","id":"\(m[0-9a-f]*\)","session_id":"\(s[0-9a-f]*\)".*Different fork?.*/session \2, message \1/p' "$scratch/divergent/recall-000001.jsonl")
[ -n "$parted" ] || fail 'missing the diverging prompt'
[ "$(cat errors)" = "the archive conflicts with the index at $parted" ] || fail 'a conflict does not name its record'
absent westbound here
save replayed 2 3 8
check sha256 "$checksum"
run doctor
[ "$(sql "(SELECT json_extract(value,'$.complete_ms') FROM json_each(doc,'$.sources') WHERE json_extract(value,'$.detached')=1)")" = "$scan" ] || fail 'replay changed complete time'
run import "$scratch/copy/recall-000001.jsonl"
thread 5 here <<'END'
Fresh local prompt
Fresh local answer.
END
run index
run index

combined() {
  history
  lookup northbound here
  check 'replies.results[0].id' "$updated_id"
  run read "$updated_id" --workspace "$scratch/here" --reply
  check excerpt 'Northbound tomorrow.'
  lookup 'fresh local' here
  check 'results[0].excerpt' 'Fresh local prompt'
  lookup 'other device' here
  other_id=$(field 'elsewhere.results[0].id')
  [ "$other_id" != "$local_id" ] || fail 'colliding native IDs'
  run read "$other_id" --workspace "$scratch/here" --reply
  check excerpt 'Different answer.'
  lookup 'which route' here
  check 'elsewhere.results[0].possible_mirror' 1
  check 'elsewhere.results[1].possible_mirror' 1
  [ "$(sql "(SELECT count(DISTINCT json_extract(value,'$.session')) FROM json_each(doc,'$.elsewhere.results'))")" = 2 ] || fail 'identical prompts lost a conversation'
  lookup 'amber compass' here
  check 'results[0].id' "$local_id"
  [ "$(sql "json_array_length(doc,'$.replies.results')")" = 2 ] || fail 'expected both imported answers alongside a prompt'
}
combined
save merged 3 6 14
home=$scratch/restored
run restore "$scratch/merged/recall-000001.jsonl" --to "$home/.local/share/recall"
combined

# Importing a combined export back at its origin must leave the live binding alone.
home=$scratch/local
run import "$scratch/merged/recall-000001.jsonl"
run index
combined
home=$scratch/away
printf '{broken\n' >>"$home/.codex/sessions/rollout-00000000-0000-4000-8000-000000000002.jsonl"
run index
run export "$scratch/partial"
check gaps 1
home=$scratch/local
run import "$scratch/partial/recall-000001.jsonl"
run doctor
check index stale
[ "$(sql "(SELECT count(*) FROM json_each(doc,'$.sources') WHERE json_extract(value,'$.detached')=1 AND json_extract(value,'$.complete')=0 AND json_extract(value,'$.gap_count')=1 AND json_extract(value,'$.complete_ms')=$scan)")" = 1 ] || fail 'missing partial source'

for v in 1 2; do
  home=$scratch/legacy$v
  mkdir "$home"
  if [ "$v" = 2 ]; then run restore "$fixtures/archive-v2.jsonl" --to "$home/.local/share/recall"; fi
  run import "$fixtures/archive-v$v.jsonl"
  run doctor
  check 'sources[0].detached' 1
  check 'sources[0].complete' 0
  check 'sources[0].read_ms' ''
  check index stale
  run read ma5612005b1fe4107 --workspace /demo --reply
  check excerpt 'Yes. Use SQLite.'
  check snapshot unknown
done

# Two long copies under different native IDs can end in different answers.
mkdir mirror1 mirror2 mixed
for n in 1 2; do
  home=$scratch/mirror$n
  awk -v n="$n" 'BEGIN {
    for (i=1; i<=128; i++) { print "Prompt", i; print "Answer", i }
    print "Final direction"; print (n == 1 ? "Turn left" : "Turn right")
  }' | thread "$n" here
  run index
  save "long$n" 1 1 258
  home=$scratch/mixed
  run import "$scratch/long$n/recall-000001.jsonl"
done
lookup 'final direction' here
check 'results[0].possible_mirror' 1
check 'results[1].possible_mirror' 1
left=$(field 'results[0].id')
right=$(field 'results[1].id')
run read "$left" --workspace "$scratch/here" --reply
a=$(field excerpt)
run read "$right" --workspace "$scratch/here" --reply
b=$(field excerpt)
case "$a,$b" in 'Turn left,Turn right'|'Turn right,Turn left') ;; *) fail 'mirror lost an ending' ;; esac
thread 1 here <<'END'
Fresh conversation despite a reused native ID
Independent answer.
END
run index
run index
save separate 3 3 518
