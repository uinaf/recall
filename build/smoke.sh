#!/bin/sh
set -eu

bin=$1
home=$(mktemp -d)
trap 'chmod -R u+w "$home"; rm -rf "$home"' EXIT
home=$(cd "$home" && pwd -P)

run() { env -i HOME="$home" "$bin" "$@" 2>"$home/stderr"; }

snapshot() {
  src="$home/raw '?#"
  dst="$home/copy '?#"
  mkdir "$src"
  raw() { env -i HOME="$home" CODEX_HOME="$src" "$bin" snapshot codex --to "$dst"; }
  if raw >/dev/null; then exit 1; fi
  test ! -e "$dst"
  sqlite3 "$src/thread_history_1.sqlite" "CREATE TABLE thread_items(thread_id TEXT, body TEXT);"
  if raw >/dev/null; then exit 1; fi
  test ! -e "$dst"
  sqlite3 "$src/thread_history_1.sqlite" "INSERT INTO thread_items VALUES ('gone','raw'),('a','one'),('b','two');"
  ln -s thread_history_1.sqlite "$src/thread_history_3.sqlite"
  sqlite3 "$src/state_1.sqlite" "CREATE TABLE threads(id,cwd,source); INSERT INTO threads VALUES ('a','/repo','cli'),('b','/other','exec');"
  sqlite3 "$src/state_2.sqlite" "CREATE TABLE threads(id,cwd,source); INSERT INTO threads VALUES ('b','/conflict','exec');"
  echo broken > "$src/state_3.sqlite"
  sqlite3 "$src/state_4.sqlite" "CREATE TABLE threads(id,cwd,source); INSERT INTO threads VALUES ('a','/partial','cli'),('gone',CAST(x'ff' AS TEXT),'cli');"
  test "$(raw)" = '{"v":1,"histories":1,"unmapped":2,"unavailable":2}'
  if raw >/dev/null; then exit 1; fi
  test "$(sqlite3 -readonly "$dst/thread_history_1.sqlite" "SELECT body FROM thread_items WHERE thread_id='gone'")" = raw
  test "$(sqlite3 -readonly "$dst/thread_projects.sqlite" 'SELECT * FROM threads ORDER BY id')" = 'a|/repo|cli
b||
gone||'
  test "$(ls -A "$dst")" = 'thread_history_1.sqlite
thread_projects.sqlite'
  test ! -e "$home/.local/share/recall"
}

# expect STATUS OUTPUT ARGS...: standard input is passed on
expect() {
  want_status=$1 want=$2
  shift 2
  status=0
  got=$(run "$@") || status=$?
  if [ "$status" -ne "$want_status" ] || [ "$got" != "$want" ]; then
    printf 'recall %s\n  expected %s %s\n  got      %s %s\n' "$*" "$want_status" "$want" "$status" "$got" >&2
    exit 1
  fi
}

find_id() { printf '%s\n' "$1" | run search --workspace "$2" ${3:-} | sed -n 's/.*"results":\[{"id":"\([^"]*\)".*/\1/p'; }

refused_input() { error invalid_input ",\"reason\":\"$1\""; }

# read_as ID THREAD EXCERPT
read_as() { printf '{"v":1,"id":"%s","session":"00000000-0000-4000-8000-00000000000%s","source":"codex","source_id":"%s","date":"2026-01-02T10:00:00Z","excerpt":"%s"}' "$1" "$2" "$source_id" "$3"; }

error() { printf '{"v":1,"error":{"code":"%s"%s}}' "$1" "${2:-}"; }

# thread NUMBER FOLDER SOURCE, then lines of "user TEXT" or "agent TEXT"
thread() {
  id=00000000-0000-4000-8000-00000000000$1
  mkdir -p "$home/.codex/sessions"
  {
    printf '{"type":"session_meta","payload":{"id":"%s","cwd":"%s","source":%s}}\n' "$id" "$2" "$3"
    n=0
    while read -r who text; do
      n=$((n + 1))
      kind=UserMessage
      [ "$who" = user ] || kind=AgentMessage
      printf '{"type":"event_msg","payload":{"type":"item_completed","completed_at_ms":1767348000000,"item":{"type":"%s","id":"i%s","content":[{"type":"text","text":"%s"}]}}}\n' "$kind" "$n" "$text"
    done
  } >"$home/.codex/sessions/rollout-$id.jsonl"
}

# Release checks run this without the fetched sources, so read the pin. 3XXYYZZ is 3.XX.YY.
sqlite=$(sed -n 's/^archive=sqlite-amalgamation-\([0-9]*\)$/\1/p' "$(dirname "$0")/fetch-sqlite.sh")
sqlite=$((sqlite / 1000000)).$((sqlite / 10000 % 100)).$((sqlite / 100 % 100))
expect 0 "recall 0.0.0 (sqlite $sqlite)" --version
expect 2 "$(refused_input unknown_command)" --unknown
grep -q '^usage: ' "$home/stderr" || { echo "a command mistake does not print the usage" >&2; exit 1; }
expect 2 "$(refused_input unknown_command)"
for wrong in 'index --all' 'doctor now' 'export' 'verify' 'restore a b' 'search' 'search --reply --workspace /demo' 'search --from 1 --workspace /demo' 'read m1 --reply --before --workspace /demo' 'read m1 --reply --replies --workspace /demo' 'read m1 --from x --workspace /demo' 'read --workspace /demo' 'read m1' 'read m1 --nope --workspace /demo' 'skill vim'; do
  echo index | expect 2 "$(refused_input bad_arguments)" $wrong
done
usage=$(run --help) || true
case $usage in "usage: recall search"*) ;; *) echo "--help does not print the usage" >&2; exit 1 ;; esac
for ask in help -h 'help search' 'search --help' 'search -h' 'search --workspace /demo --help' 'read m1 -h' 'index --help' 'doctor -h' 'export --help' 'verify -h' 'restore a --to --help' 'skill --help' 'skill claude --install -h'; do
  left=$(echo untouched | { expect 0 "$usage" $ask; cat; })
  [ "$left" = untouched ] || { echo "recall $ask does not only print help" >&2; exit 1; }
done
[ -z "$(find "$home" -mindepth 1 ! -name stderr)" ] || { echo "help wrote something" >&2; exit 1; }
snapshot
refused=$(error incomplete_index ',"next":"recall doctor"')
expect 0 '{"v":1,"index":"missing","sources":[],"uncovered":[],"next":"recall index"}' doctor
echo index | expect 4 "$refused" search --workspace /demo
[ ! -e "$home/.local" ] || { echo "a lookup wrote to the data folder" >&2; exit 1; }

thread 1 /demo '"cli"' <<'END'
user Keep the index local?
agent Yes. Use SQLite.
user Rotate the backup?
agent The password is hunter2.
user Ship the release?
END
thread 2 /demo '{"subagent":"review"}' <<'END'
user Keep the index local, child
END
thread 3 /elsewhere '"cli"' <<'END'
user Keep the index local over there
agent Only elsewhere.
END

mkdir "$home/real"
ln -s real "$home/link"
thread 4 "$home/link/" '"cli"' <<'END'
user Keep the linked folder
agent I will look.
agent It is kept.
END

run index >"$home/reply"
grep -q '"index":"current"' "$home/reply" || { cat "$home/reply" "$home/stderr" >&2; exit 1; }

source_id=$(sed -n 's/.*"id":"\(codex-[a-f0-9]*\)".*/\1/p' "$home/reply")
asked=$(find_id 'index local' /demo)
expect 0 "$(read_as "$asked" 1 "Keep the index local?")" read "$asked" --workspace /demo
expect 0 "$(read_as "$asked" 1 "Yes. Use SQLite.")" read "$asked" --workspace /demo/ --reply
ref="\"id\":\"$asked\",\"session\":\"00000000-0000-4000-8000-000000000001\",\"source\":\"codex\",\"source_id\":\"$source_id\",\"index\":1,\"date\":\"2026-01-02T10:00:00Z\""
echo 'index local' | expect 0 "{\"v\":1,\"results\":[{$ref,\"excerpt\":\"Keep the index local?\",\"possible_mirror\":false}]}" search --workspace /demo
expect 0 "$(read_as "$asked" 1 "Keep the index local?")" read "$asked" --workspace /./demo//.
echo 'child' | expect 0 '{"v":1,"results":[]}' search --workspace /demo
echo 'yes sqlite' | expect 0 "{\"v\":1,\"results\":[],\"replies\":{\"results\":[{$ref,\"excerpt\":\"Yes. Use SQLite.\",\"possible_mirror\":false}]}}" search --workspace /demo
for word in --help -h help; do
  echo "$word" | expect 0 '{"v":1,"results":[]}' search --workspace /demo
done

thread_one=00000000-0000-4000-8000-000000000001
echo 'index local' | env -i HOME="$home" CODEX_THREAD_ID="$thread_one" "$bin" search --workspace /demo | grep -q "\"id\":\"$asked\"" || { echo "a caller does not find its earlier prompt" >&2; exit 1; }
echo 'ship release' | env -i HOME="$home" CODEX_THREAD_ID="$thread_one" "$bin" search --workspace /demo | grep -q '"results":\[\]' || { echo "a search echoes the latest prompt" >&2; exit 1; }
echo 'index local' | env -i HOME="$home" CODEX_THREAD_ID="$thread_one" "$bin" search --workspace /elsewhere | grep -q "\"id\":\"$asked\"" || { echo "a caller does not find its earlier prompt in another workspace" >&2; exit 1; }
[ "$(env -i HOME="$home" CODEX_THREAD_ID="$thread_one" "$bin" read "$asked" --workspace /elsewhere)" = "$(read_as "$asked" 1 "Keep the index local?")" ] || { echo "a caller cannot read its earlier prompt in another workspace" >&2; exit 1; }
if echo 'index local' | env -i HOME="$home" "$bin" search --workspace /elsewhere | grep -q "\"id\":\"$asked\""; then
  echo "another workspace leaks a conversation" >&2
  exit 1
fi

[ -n "$(find_id linked "$home//link/.")" ] || { echo "another spelling of a folder finds nothing" >&2; exit 1; }
linked=$(find_id linked "$home/link")
expect 0 "$(read_as "$linked" 4 "It is kept." | sed 's/}$/,"replies":2}/')" read "$linked" --workspace "$home/link" --reply
expect 0 "$(read_as "$linked" 4 'I will look.\n\nIt is kept.' | sed 's/}$/,"replies":2}/')" read "$linked" --workspace "$home/link" --replies
echo 'is kept' | run search --workspace "$home/link" | grep -q "\"replies\":{\"results\":\[{\"id\":\"$linked\".*\"from\":14,\"possible_mirror\":false}" || { echo "a search does not say where a reply starts" >&2; exit 1; }
expect 0 "$(read_as "$linked" 4 "It is kept." | sed 's/}$/,"replies":2}/')" read "$linked" --workspace "$home/link" --replies --from 14

chmod 755 "$home/.local/share/recall"
chmod 644 "$home/.local/share/recall"/index.*
run index >/dev/null
[ -z "$(find "$home/.local/share/recall" -perm +077 2>/dev/null || find "$home/.local/share/recall" -perm /077)" ] || { echo "an index that others can read stays open" >&2; exit 1; }
chmod 755 "$home/.local/share/recall"
: >"$home/.local/share/recall/mine"
run index >/dev/null
[ -n "$(find "$home/.local/share/recall" -prune -perm -055)" ] || { echo "index closes a folder with other files" >&2; exit 1; }
rm "$home/.local/share/recall/mine"

chmod -R a-w "$home/.local"
expect 0 "$(read_as "$asked" 1 "Yes. Use SQLite.")" read "$asked" --workspace /demo --reply
[ -n "$(find_id 'index local' /demo)" ] || { echo "a read-only folder blocks search" >&2; exit 1; }
chmod -R u+w "$home/.local"

child=$(find_id child /demo --all)
[ -n "$child" ]
expect 3 "$(error unavailable)" read "$child" --workspace /demo
expect 0 "$(read_as "$child" 2 "Keep the index local, child")" read "$child" --workspace /demo --all

foreign=$(find_id 'index local' /elsewhere)
[ -n "$foreign" ]
expect 3 "$(error unavailable)" read "$foreign" --workspace /demo --all --reply

backup=$(find_id backup /demo)
expect 0 "$(read_as "$backup" 1 "The password is [hidden].")" read "$backup" --workspace /demo --reply
expect 0 "$(read_as "$backup" 1 "Yes. Use SQLite.")" read "$backup" --workspace /demo --before
expect 0 "$(read_as "$backup" 1 "SQLite.")" read "$backup" --workspace /demo --before --from 9
expect 3 "$(error no_reply)" read "$asked" --workspace /demo --before
echo 'backup nowhere' | run search --workspace /demo | grep -q "\"id\":\"$backup\".*\"weak\":true" || { echo "one keyword does not find a weak match" >&2; exit 1; }
expect 3 "$(error no_reply)" read "$(find_id release /demo)" --workspace /demo --reply

for bad in / // /. demo /demo/../other ''; do
  echo index | expect 2 "$(refused_input bad_workspace)" search --workspace "$bad"
done
if grep -q '^usage: ' "$home/stderr"; then echo "a bad value prints the usage" >&2; exit 1; fi
echo | expect 2 "$(refused_input no_keywords)" search --workspace /demo
echo '? --' | expect 2 "$(refused_input no_keywords)" search --workspace /demo
echo a b c d e f g h i j k l m | expect 2 "$(refused_input too_many_keywords)" search --workspace /demo
if grep -q '^usage: ' "$home/stderr"; then echo "too many keywords print the usage" >&2; exit 1; fi
head -c 5000 /dev/zero | tr '\0' a | expect 2 "$(refused_input input_too_long)" search --workspace /demo
printf '\377' | expect 2 "$(refused_input not_text)" search --workspace /demo

echo broken >>"$home/.codex/sessions/rollout-00000000-0000-4000-8000-000000000003.jsonl"
run read "$asked" --workspace /demo | grep -q '"snapshot":"20' || { echo "a stale read has no snapshot" >&2; exit 1; }
run doctor | grep -q '"index":"stale".*"next":"recall index"' || { echo "doctor does not report a stale index" >&2; exit 1; }

run index >/dev/null
run export "$home/archives" | grep -q '"gaps":1}' || { echo "an export hides its gaps" >&2; exit 1; }
rm -rf "$home/archives"
thread 3 /elsewhere '"cli"' <<'END'
user Keep the index local over there
agent Only elsewhere.
END
run index >/dev/null
run export "$home/archives" >"$home/first"
file=$(sed -n 's/.*"path":"\([^"]*\)".*/\1/p' "$home/first")
[ "$file" = "$home/archives/recall-000001.jsonl" ]
expect 0 "$(cat "$home/first")" verify "$file"
cp -R "$home/.codex" "$home/.codex-kept"
rm -rf "$home/.codex"
expect 0 "$(cat "$home/first")" restore "$file" --to "$home/restored"
expect 2 "$(refused_input in_use)" restore "$file" --to "$home/restored"
expect 2 "$(refused_input not_found)" restore "$home/absent" --to "$home/other"
[ ! -e "$home/other" ] || { echo "a restore without an archive made a folder" >&2; exit 1; }
restored() { env -i HOME="$home" RECALL_HOME="$home/restored" "$bin" "$@"; }
want="$(read_as "$asked" 1 "Yes. Use SQLite.")"
[ "$(restored read "$asked" --workspace /demo --reply)" = "$want" ] || { echo "a restored index lost a reply" >&2; exit 1; }
[ "$(echo 'index local' | restored search --workspace /demo)" = "$(echo 'index local' | run search --workspace /demo | sed 's/,"snapshot":"[^"]*"//')" ]
sed 's/Use SQLite/Use sqlite/' "$file" >"$home/changed"
expect 5 "$(error invalid_archive)" verify "$home/changed"
expect 5 "$(error invalid_archive)" restore "$home/changed" --to "$home/other"

run restore fixtures/archive/cass-v3.jsonl --to "$home/cass" >/dev/null
[ "$(echo 'index local' | env -i HOME="$home" RECALL_HOME="$home/cass" "$bin" search --workspace /demo | grep -c '"source":"claude_code"')" = 1 ] || { echo "a cass export lost a prompt" >&2; exit 1; }

mkdir -p "$home/broken/.local/share/opencode"
broken() { env -i HOME="$home/broken" "$bin" "$@" 2>/dev/null; }
echo junk >"$home/broken/.local/share/opencode/opencode.db"
chmod a-r "$home/broken/.local/share/opencode/opencode.db"
broken index >/dev/null
broken doctor >"$home/reply"
grep -q '"index":"incomplete"' "$home/reply" || { echo "doctor hides a source that cannot be read" >&2; exit 1; }
if grep -q '"next"' "$home/reply"; then echo "doctor repeats advice that cannot help" >&2; exit 1; fi
chmod u+r "$home/broken/.local/share/opencode/opencode.db"
broken doctor | grep -q '"next":"recall index"' || { echo "doctor ignores restored access" >&2; exit 1; }
broken index >/dev/null
if broken doctor | grep -q '"next"'; then echo "doctor repeats advice after a retry" >&2; exit 1; fi
echo more >>"$home/broken/.local/share/opencode/opencode.db"
broken doctor | grep -q '"next":"recall index"' || { echo "doctor ignores a source that changed" >&2; exit 1; }

rm -rf "$home/broken"
mkdir -p "$home/broken/.codex/sessions"
echo x >"$home/broken/.codex/state_5.sqlite"
broken index >/dev/null
chmod a-x "$home/broken/.codex"
broken doctor | grep -q '"next":"recall index"' || { echo "doctor ignores lost access" >&2; exit 1; }
broken index >/dev/null || { echo "one source without access stops the run" >&2; exit 1; }
broken doctor >"$home/reply"
chmod u+x "$home/broken/.codex"
grep -q '"reason":"unreadable"' "$home/reply" || { cat "$home/reply" >&2; exit 1; }
if grep -q '"next"' "$home/reply"; then echo "doctor repeats advice without access" >&2; exit 1; fi
broken doctor | grep -q '"next":"recall index"' || { echo "doctor ignores restored folder access" >&2; exit 1; }

rm -rf "$home/broken"
mkdir -p "$home/broken/.local/share/opencode"
broken index | grep -q '"sources":\[\],"uncovered":\[\]}' || { echo "index repeats advice without any history" >&2; exit 1; }
echo junk >"$home/broken/.local/share/opencode/opencode.db"
cp -R "$home/.codex-kept" "$home/broken/.codex"
broken index >/dev/null
echo 'index local' | broken search --workspace /demo | grep -q '"id":.*"snapshot":"unknown"' || { echo "one broken agent stops every lookup" >&2; exit 1; }

mkdir -p "$home/pipes/.local/share/opencode" "$home/pipes/.gemini/antigravity-cli/brain"
mkfifo "$home/pipes/.local/share/opencode/opencode.db" "$home/pipes/.gemini/antigravity-cli/history.jsonl"
env -i HOME="$home/pipes" "$bin" index >"$home/reply" 2>/dev/null &
waiting=$!
tries=0
while kill -0 "$waiting" 2>/dev/null; do
  tries=$((tries + 1))
  if [ "$tries" -gt 100 ]; then kill "$waiting"; echo "a named pipe hangs the run" >&2; exit 1; fi
  sleep 0.1
done
[ "$(grep -o '"reason":"unreadable"' "$home/reply" | wc -l | tr -d ' ')" = 2 ] || { cat "$home/reply" >&2; exit 1; }

mkdir -p "$home/huge/.claude/projects/demo"
dd if=/dev/zero of="$home/huge/.claude/projects/demo/00000000-0000-4000-8000-000000000009.jsonl" bs=1 count=1 seek=1073741824 2>/dev/null
env -i HOME="$home/huge" "$bin" index 2>/dev/null | grep -q '"reason":"unreadable"' || { echo "a transcript without a sane size is read" >&2; exit 1; }

expect_at() { RECALL_AT=$1; shift; env -i HOME="$home" RECALL_HOME="$RECALL_AT" "$bin" "$@" 2>/dev/null || true; }
[ "$(expect_at relative doctor)" = "$(refused_input bad_home)" ] || { echo "a relative RECALL_HOME is accepted" >&2; exit 1; }
mkdir "$home/damaged"
head -c 8192 "$home/restored/index.db" >"$home/damaged/index.db"
cp "$home/damaged/index.db" "$home/damaged-before"
recovery=",\"next\":\"recall index\",\"move_away\":\"$home/damaged\""
[ "$(echo index | expect_at "$home/damaged" search --workspace /demo)" = "$(error damaged "$recovery")" ] || { echo "a damaged index does not say how to recover" >&2; exit 1; }
[ "$(expect_at "$home/damaged" index)" = "$(error damaged "$recovery")" ] || { echo "indexing over a damaged index does not say how to recover" >&2; exit 1; }
expect_at "$home/damaged" doctor | grep -q "\"index\":\"damaged\".*$recovery}" || { echo "doctor does not say how to recover a damaged index" >&2; exit 1; }
[ "$(expect_at "$home/restored" restore "$file" --to "$home/damaged")" = "$(error damaged ",\"move_away\":\"$home/damaged\"")" ] || { echo "restoring over a damaged index does not say how to recover" >&2; exit 1; }
cmp "$home/damaged/index.db" "$home/damaged-before"
mv "$home/damaged" "$home/damaged-kept"
expect_at "$home/damaged" index | grep -q '"index":"' || { echo "moving a damaged index away does not help" >&2; exit 1; }

mkdir -p "$home/slow/.codex/sessions"
awk 'BEGIN {
  id = "00000000-0000-4000-8000-000000000009"
  printf "{\"type\":\"session_meta\",\"payload\":{\"id\":\"%s\",\"cwd\":\"/demo\",\"source\":\"cli\"}}\n", id
  for (n = 1; n <= 100000; n++) printf "{\"type\":\"event_msg\",\"payload\":{\"type\":\"item_completed\",\"completed_at_ms\":1767348000000,\"item\":{\"type\":\"UserMessage\",\"id\":\"i%d\",\"content\":[{\"type\":\"text\",\"text\":\"prompt %d\"}]}}}\n", n, n
}' >"$home/slow/.codex/sessions/rollout-00000000-0000-4000-8000-000000000009.jsonl"
slow() { env -i HOME="$home/slow" "$bin" "$@"; }
env -i HOME="$home/slow" "$bin" index >"$home/first-run" 2>/dev/null &
first=$!
second='' third=''
give_up() { kill -9 "$first" $second $third 2>/dev/null; echo "$1" >&2; exit 1; }
tries=0
until [ -s "$home/slow/.local/share/recall/index.db-wal" ]; do
  tries=$((tries + 1))
  [ "$tries" -le 600 ] || give_up "a long first run never started to write"
  sleep 0.05
done
kill -STOP "$first"
[ ! -s "$home/first-run" ] || give_up "the first run ended before the second one started"
env -i HOME="$home/slow" "$bin" index >"$home/second-run" 2>"$home/waits" &
second=$!
env -i HOME="$home/slow" "$bin" restore "$file" --to "$home/slow/.local/share/recall" >"$home/refill" 2>"$home/refill-waits" &
third=$!
sleep 7
[ ! -s "$home/second-run" ] || give_up "a second run does not wait: $(cat "$home/second-run")"
grep -q 'waiting' "$home/waits" || give_up "a second run does not say that it waits"
[ ! -s "$home/refill" ] || give_up "a restore does not wait: $(cat "$home/refill")"
grep -q 'waiting' "$home/refill-waits" || give_up "a restore does not say that it waits"
asked_at=$(date +%s)
[ "$(echo prompt | slow search --workspace /demo 2>/dev/null)" = "$refused" ] || give_up "a lookup does not answer while a run writes"
[ $(($(date +%s) - asked_at)) -le 2 ] || give_up "a lookup waits for a run"
kill -CONT "$first"
wait "$first" || give_up "the first run failed"
wait "$second" || give_up "the second run failed: $(cat "$home/waits")"
wait "$third" || true
[ "$(cat "$home/refill")" = "$(refused_input in_use)" ] || give_up "a restore filled an index in use"
for run in first second; do
  grep -q '"index":"current"' "$home/$run-run" || give_up "the $run run left no current index"
done

mkdir "$home/clean"
clean() { env -i HOME="$home/clean" "$bin" "$@"; }
clean restore "$file" --to "$home/clean/.local/share/recall" >/dev/null
[ "$(clean read "$asked" --workspace /demo --reply)" = "$(restored read "$asked" --workspace /demo --reply)" ] || { echo "a clean profile cannot restore into the default place" >&2; exit 1; }
for private in "$home/clean/.local/share/recall" "$home/.local/share/recall"; do
  [ -n "$(find "$private" -prune -perm 700)" ] || { echo "$private is not private" >&2; exit 1; }
done

run skill | grep -q '^name: recall$'
env -i CLAUDE_CONFIG_DIR="$home/set" "$bin" skill claude | grep -q "$home/set/skills/recall" || { echo "skill needs HOME for a set folder" >&2; exit 1; }
for agent in "claude .claude" "codex .agents" "opencode .config/opencode"; do
  file="$home/${agent#* }/skills/recall/SKILL.md" agent=${agent% *}
  expect 0 "{\"v\":1,\"path\":\"$file\",\"state\":\"absent\",\"next\":\"recall skill $agent --install\"}" skill "$agent"
  [ ! -e "$file" ]
  expect 0 "{\"v\":1,\"path\":\"$file\",\"state\":\"current\"}" skill "$agent" --install
  echo mine >>"$file"
  expect 6 "$(error conflict)" skill "$agent" --install
  tail -1 "$file" | grep -qx mine
done

# recall reads Git's files itself, so real Git says what the answers must be
git=$home/git
mkdir "$git"
g() { env -i HOME="$git" PATH="$PATH" GIT_CONFIG_NOSYSTEM=1 git -c user.name=a -c user.email=a@b -c init.defaultBranch=main -c protocol.file.allow=always "$@" >/dev/null 2>&1; }
g init "$git/main"
g -C "$git/main" commit --allow-empty -m a
g -C "$git/main" remote add upstream https://git.example/up/app
g -C "$git/main" remote add origin git@git.example:demo/app.git
g -C "$git/main" worktree add "$git/linked"
g -C "$git/main" worktree add "$git/main/.claude/worktrees/gone"
g clone "$git/main" "$git/copy"
g init --separate-git-dir "$git/apart.git" "$git/apart"
g -C "$git/apart" remote add only https://me:pw@git.example:8443/demo/apart
g -C "$git/main" submodule add "$git/copy" "$git/main/part" || g -C "$git/main" submodule add "$git/copy" part
g -C "$git/main/part" remote set-url origin https://git.example/demo/part
g init --bare "$git/bare.git"
g -C "$git/bare.git" remote add origin https://git.example/demo/bare
g -C "$git/main" push "$git/bare.git" main
g -C "$git/bare.git" worktree add "$git/from-bare" main
mkdir -p "$git/main/deep/er" "$git/none"
number=0
for folder in main linked main/deep/er main/.claude/worktrees/gone copy apart main/part from-bare none; do
  number=$((number + 1))
  thread "$number" "$git/$folder" '"cli"' <<END
user Where does this belong, $folder?
END
  url=$(env -i HOME="$git" PATH="$PATH" git -C "$git/$folder" remote get-url origin 2>/dev/null) || url=
  [ "$folder" != apart ] || url=https://git.example:8443/demo/apart
  case $url in
    git@*) url=git.example/${url#*:} ;;
    https://*) url=${url#https://} ;;
    *) url= ;;
  esac
  printf '%s %s\n' "$number" "${url%.git}"
done >"$home/wanted"
g -C "$git/main" worktree remove "$git/main/.claude/worktrees/gone"
at() { env -i HOME="$home" RECALL_HOME="$home/placed" "$bin" "$@" 2>/dev/null; }
at index >/dev/null
at export "$home/placed-archives" >/dev/null
sed -n 's/.*"native_id":"00000000-0000-4000-8000-00000000000\([0-9]\)".*"origin":"root"\(.*\)}$/\1 \2/p' "$home/placed-archives/recall-000001.jsonl" |
  sed 's/,"repository":"\([^"]*\)","evidence":.*/\1/' | sort >"$home/placed-found"
diff "$home/wanted" "$home/placed-found" >&2 || { echo "recall and Git disagree about a repository" >&2; exit 1; }
if grep -q 'local:\|me:pw' "$home/placed-archives/recall-000001.jsonl"; then echo "an archive has a local name or a password" >&2; exit 1; fi
lookup() { env -i HOME="$git" RECALL_HOME="$home/placed" "$bin" "$@" 2>/dev/null; }
echo 'where belong' | lookup search --workspace "$git/linked" >"$home/reply"
[ "$(grep -o '"session":"[^"]*"' "$home/reply" | sed 's/.*\(.\)"/\1/' | tr -d '\n' | cut -c1)" = 2 ] || { echo "the folder itself does not come first" >&2; exit 1; }
[ "$(grep -o '"folder":"[^"]*"' "$home/reply" | wc -l | tr -d ' ')" = 3 ] || { echo "a search does not find the rest of the repository" >&2; cat "$home/reply" >&2; exit 1; }
gone=$(tr '{' '\n' <"$home/reply" | sed -n 's/^"id":"\([^"]*\)".*worktrees\/gone".*/\1/p')
lookup read "$gone" --workspace "$git/linked" | grep -q 'Where does this belong' || { echo "a deleted worktree cannot be read" >&2; exit 1; }
[ "$(lookup read "$gone" --workspace "$git/main/part")" = "$(error unavailable)" ] || { echo "another repository can be read" >&2; exit 1; }
