#!/bin/sh
# drive.sh BIN [EVIDENCE]: prints one "ok" or "FAIL" line for each check. Exit 1: a check failed. Exit 2: the run is broken.
set -eu

bin=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
root=$(cd "$(dirname "$0")/../../../.." && pwd)
keep=${2:-$root/dist/verify-privacy/run}
broken() { echo "broken run: $1" >&2; exit 2; }
"$bin" --version >/dev/null 2>&1 || broken "$bin does not start"
command -v sqlite3 >/dev/null || broken "sqlite3 is missing"

home=$(mktemp -d)
trap 'chmod -R u+w "$home"; rm -rf "$home"' EXIT
home=$(cd "$home" && pwd -P)
rm -rf "$keep"
mkdir -p "$keep"
"$bin" --version >"$keep/version.txt"
: >"$keep/result.txt"

at=$home/index
run() { env -i HOME="$home" RECALL_HOME="$at" "$bin" "$@" 2>>"$keep/stderr.txt" || true; }
find_in() { printf '%s\n' "$2" | run search --workspace "$1"; }
report() { echo "$1 $2" | tee -a "$keep/result.txt"; }
# check NAME COMMAND...: the command decides
check() { name=$1; shift; if "$@"; then report ok "$name"; else report FAIL "$name"; fi; }
without() { ! grep -qiF "$2" "$1"; }
has() { grep -qF "$2" "$1"; }
same() { cmp -s "$1" "$2"; }
id_of() { sed -n 's/^{"v":1,"results":\[{"id":"\([^"]*\)".*/\1/p' "$1"; }

codex_line() {
  printf '{"type":"event_msg","payload":{"type":"item_completed","completed_at_ms":%s,"item":{"type":"%s","id":"i%s","content":[{"type":"text","text":"%s"}]}}}\n' "$((1767348000000 + $1 * 1000))" "$2" "$1" "$3"
}
# codex NUMBER FOLDER: lines of "user TEXT" or "agent TEXT" become a Codex conversation
codex() {
  id=00000000-0000-4000-8000-0000000000$1 file=$home/.codex/sessions/rollout-00000000-0000-4000-8000-0000000000$1.jsonl
  mkdir -p "$home/.codex/sessions"
  [ -e "$file" ] || printf '{"type":"session_meta","payload":{"id":"%s","cwd":"%s","source":"cli"}}\n' "$id" "$2" >"$file"
  n=$(wc -l <"$file")
  while read -r who text; do
    if [ "$who" = user ]; then codex_line $((n)) UserMessage "$text"; else codex_line $((n)) AgentMessage "$text"; fi >>"$file"
    n=$((n + 1))
  done
}
claude() {
  id=00000000-0000-4000-8000-0000000000$1
  mkdir -p "$home/.claude/projects/demo"
  n=0
  while read -r who text; do
    n=$((n + 1))
    if [ "$who" = user ]; then
      message="{\"role\":\"user\",\"content\":\"$text\"}" type=user
    else
      message="{\"id\":\"msg_$n\",\"type\":\"message\",\"model\":\"x\",\"role\":\"assistant\",\"content\":[{\"type\":\"text\",\"text\":\"$text\"}]}" type=assistant
    fi
    printf '{"type":"%s","uuid":"u%s-%s","parentUuid":null,"sessionId":"%s","cwd":"%s","timestamp":"2026-01-02T10:00:%02d.000Z","isSidechain":false,"userType":"external","version":"2.0.0","message":%s}\n' "$type" "$1" "$n" "$id" "$2" "$n" "$message"
  done >"$home/.claude/projects/demo/$id.jsonl"
}
opencode() {
  mkdir -p "$home/.local/share/opencode"
  {
    sed '/^INSERT/,$d' "$root/fixtures/sources/opencode.sql"
    echo "INSERT INTO session_v2 VALUES ('ses_$1', 'p', NULL, '$2', 1, 1);"
    n=0
    while read -r who text; do
      n=$((n + 1))
      if [ "$who" = user ]; then data="{\"text\":\"$text\"}" type=user; else data="{\"content\":[{\"type\":\"text\",\"text\":\"$text\"}]}" type=assistant; fi
      echo "INSERT INTO session_message VALUES ('msg_$n', 'ses_$1', '$type', $n, $((1767348000000 + n * 1000)), 1767348000000, '$data');"
    done
  } | sqlite3 "$home/.local/share/opencode/opencode.db"
}

talk() {
  cat <<END
user harbour plan. The password is $1 for staging.
agent harbour done, wrote $1 to the file.
agent harbour retry used $1 again.
user lantern next, does $1 still work?
agent lantern says $1 works.
END
}

# views AGENT FOLDER SECRET: every way that a reader can see the conversation
views() {
  out=$keep/$1
  mkdir -p "$out"
  for word in harbour lantern; do
    find_in "$2" "$word" >"$out/search-$word.json"
    id=$(id_of "$out/search-$word.json")
    [ -n "$id" ] || broken "$1: no prompt about $word"
    for part in prompt reply replies before; do
      flag=--$part
      [ "$part" != prompt ] || flag=
      [ "$word $part" != "harbour before" ] || continue
      run read "$id" --workspace "$2" $flag >"$out/read-$word-$part.json"
    done
  done
  run read "$id" --workspace "$2" --reply --from 8 >"$out/read-lantern-later-page.json"
  for file in "$out"/search-*.json "$out"/read-*.json; do
    view=$(basename "$file" .json)
    check "$1: $view hides the secret" hides "$file" "$3"
  done
  find_in "$2" "$3" >"$out/guess-right.json"
  find_in "$2" "${3}x" >"$out/guess-wrong.json"
  check "$1: a right guess looks like a wrong one" same "$out/guess-right.json" "$out/guess-wrong.json"
}
hides() { without "$1" "$2" && has "$1" "[hidden]"; }

codex_secret=hunter2Zx9 claude_secret=Quartz8Falcon opencode_secret=Onyx4Raven77
talk $codex_secret | codex 01 /work/codex
talk $claude_secret | claude 02 /work/claude
talk $opencode_secret | opencode one /work/opencode
printf 'user anchor plan with Topaz5Heron\nagent anchor uses Topaz5Heron.\n' | codex 03 /work/late
i=0
while read -r form; do
  i=$((i + 1))
  printf 'user form%s %s\n' "$i" "$form" | codex "1$i" /work/forms
done <<'END'
the password was Lime3Otter88
set the password to Lime3Otter88
use Lime3Otter88 as the password
curl -u deploy:Lime3Otter88 https://x.test
sshpass -p Lime3Otter88 ssh h
https://admin:Lime3/Otter88@host.test
export API_TOKEN=Lime3Otter88
ŞİFRE: Lime3Otter88
END
printf 'user plain1 commit 0a1b2c3d4e5f6a7b8c9d0a1b2c3d4e5f6a7b8c9d in https://github.com/demo/app/pull/12 uses 4096 tokens\n' | codex 20 /work/plain

git=$home/git
g() { env -i HOME="$git" PATH="$PATH" GIT_CONFIG_NOSYSTEM=1 git -c user.name=a -c user.email=a@b -c init.defaultBranch=main "$@" >/dev/null 2>&1; }
mkdir -p "$git"
for repo in mine other private crafted; do g init "$git/$repo" || broken "git does not work"; done
g -C "$git/mine" commit --allow-empty -m a
g -C "$git/mine" remote add origin https://git.example/demo/mine
g -C "$git/other" remote add origin https://git.example/demo/other
g -C "$git/mine" worktree add "$git/linked"
g -C "$git/crafted" remote add origin "x://local::$git/private/.git/.git"
echo 'user cellar belongs to mine' | codex 21 "$git/mine"
echo 'user cellar belongs to private' | codex 22 "$git/private"

run index >"$keep/index.json"
has "$keep/index.json" '"index":"current"' || broken "the index is not current"

views codex /work/codex $codex_secret
views claude_code /work/claude $claude_secret
views opencode /work/opencode $opencode_secret

i=0
while [ "$i" -lt 8 ]; do
  i=$((i + 1))
  find_in /work/forms "form$i" >"$keep/form-$i.json"
  check "form $i is hidden" hides "$keep/form-$i.json" Otter88
done
find_in /work/plain plain1 >"$keep/plain.json"
check "a commit, a link and a count stay readable" has "$keep/plain.json" "commit 0a1b2c3d4e5f6a7b8c9d0a1b2c3d4e5f6a7b8c9d in https://github.com/demo/app/pull/12 uses 4096 tokens"

find_in /work/late anchor >"$keep/late-before.json"
has "$keep/late-before.json" Topaz5Heron || broken "a value without a name is hidden already"
echo 'user the password was Topaz5Heron' | codex 03 /work/late
run index >/dev/null
find_in /work/late anchor >"$keep/late-after.json"
check "a name that comes later hides what came before" hides "$keep/late-after.json" Topaz5Heron

find_in "$git/linked" cellar >"$keep/repo-linked.json"
check "a worktree finds its repository" has "$keep/repo-linked.json" "cellar belongs to mine"
check "a worktree finds nothing of another repository" without "$keep/repo-linked.json" "belongs to private"
find_in "$git/mine" cellar >"$keep/repo-mine.json"
mine=$(id_of "$keep/repo-mine.json")
[ -n "$mine" ] || broken "a repository does not find its own prompt"
find_in "$git/other" cellar >"$keep/repo-other.json"
check "another repository finds nothing" without "$keep/repo-other.json" cellar
run read "$mine" --workspace "$git/other" >"$keep/repo-other-read.json"
check "another repository reads nothing" has "$keep/repo-other-read.json" '"code":"unavailable"'
find_in "$git/crafted" cellar >"$keep/repo-crafted.json"
check "a crafted remote finds nothing" without "$keep/repo-crafted.json" cellar

chmod 755 "$at"
chmod 644 "$at"/index.*
run index >/dev/null
run export "$home/archives" >"$keep/export.json"
ls -laR "$at" "$home/archives" | sed "s|$home|HOME|g" >"$keep/modes.txt"
# std's with_lock makes the empty archives/.lock, which holds nothing
open_files() { find "$at" "$home/archives" ! -name .lock \( -perm -040 -o -perm -020 -o -perm -010 -o -perm -004 -o -perm -002 -o -perm -001 \); }
closed() { [ -z "$(open_files)" ]; }
check "the index and archives are closed to others again" closed

archive=$home/archives/recall-000001.jsonl
[ -s "$archive" ] || broken "no archive"
rm -rf "$home/.codex" "$home/.claude" "$home/.local"
at=$home/restored
run restore "$archive" --to "$at" >"$keep/restore.json"
views restored /work/codex $codex_secret

if grep -q '^FAIL' "$keep/result.txt"; then echo "evidence: $keep" >&2; exit 1; fi
echo "all $(grep -c '^ok' "$keep/result.txt") checks passed, evidence: $keep"
