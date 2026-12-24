---
name: verify-privacy
description: Drive the built recall binary to prove what it keeps private, as a reader sees it. Use after a change to secret hiding, search or read output, repository scope, an agent adapter, restore, or the modes of index and archive files.
---

# Verify privacy

Index synthetic conversations with the real binary, then look at every reply that can show a secret or another repository's text.

## Run

From the repository root:

```sh
mise run privacy
```

It builds a development binary and drives it. `mise run verify` includes it.

| Exit | Meaning |
| --- | --- |
| 0 | Pass. The last line is `all N checks passed`. |
| 1 | A check failed. Its line starts with `FAIL`. |
| 2 | The run is broken and proves nothing. Fix the run first. |

To drive another binary, such as a release:

```sh
.agents/skills/verify-privacy/scripts/drive.sh "$(mise x github:uinaf/recall@VERSION -- sh -c 'command -v recall')" dist/verify-privacy/release
```

- **Launch and seed:** each run makes a temporary home with its own index. It never reads real history. Give runs that go side by side different evidence folders, the second argument of `drive.sh`.
- **Doctor:** `version.txt` names the binary. The run stops with exit 2 unless its first `index` reply is `current`.
- **Needs:** `sqlite3` and `git`.

## Red

```sh
.agents/skills/verify-privacy/scripts/red.sh
```

It drives the current code, which must pass, then three broken variants, and compares the failed checks with the recorded lists. Pass: exit 0 and `each of the N checks fails on at least one variant`.

| Variant | What is broken |
| --- | --- |
| `v0.7.0` | The release before the fixes: a secret shows in other messages, a guess is confirmed, a crafted remote works, open files stay open |
| [open.patch](red/open.patch) | Nothing is hidden, and every folder is in scope |
| [closed.patch](red/closed.patch) | Commit hashes are hidden, and the rest of the repository is out of scope |

After you add or rename a check, run `red.sh --write` and review the changed lists. If a patch no longer applies, plant the same bug in the new code.

## Features

| Promise | How it is driven and proven |
| --- | --- |
| A secret that one message names is hidden in the whole conversation | [hide-secrets.md](features/hide-secrets.md) |
| A folder sees only its own repository | [stay-in-repository.md](features/stay-in-repository.md) |
| Only you can open the index and archives | [closed-files.md](features/closed-files.md) |

## Evidence

`dist/verify-privacy/run/` keeps each JSON reply, `result.txt`, `modes.txt` and standard error. Git ignores it, cleanup leaves it, and the next run replaces it. All secrets in it are made up.

| Environment | Revision | Result | Substituted |
| --- | --- | --- | --- |
| Local, development build | `a2565e2` | 60 of 60 | Synthetic transcripts for Codex, Claude Code and OpenCode |
| Local, published macOS binary | v0.7.3 | 60 of 60 | The same |
| CI on Linux, development build | each pull request | all must pass | The same |

## Scope

- **Bounds:** one short conversation for each agent, eight secret forms, four repositories and one linked worktree.
- **Not covered:** Antigravity, cass archives, pages after 4000 characters, two runs at once, and transcripts that real agents wrote. [smoke.sh](../../../build/smoke.sh) and the tests beside the code cover the first four in part.
- **No promise, so no check:** a password that is one plain word without `:` or `=`, a secret that only another conversation names, a copied remote URL, and a forged archive.
- **Assumption:** whoever runs recall as you can read the index file. Hiding only keeps secrets out of replies.

## Covers

`synced-at: a2565e2`

- `query/`: `secret.blood`, `replies.blood`, `query.blood`
- `repository/repository.blood`: `name_of`, `around`
- `index/index.blood`: `settle`, `judge`
- `cli/main.blood`: `claim`, `keep_private`, `private_folder`
- `store/store.blood`: `Store.create`
- `archive/archive.blood`: `export`, `restore`
- `adapters/`: `codex.blood`, `claude.blood`, `opencode.blood`

## On red

Run the check from the base branch against the changed binary. If it fails there too, report the reply that leaked and the message it came from. Keep the check as strong as it is, and ship an edit to it apart from the product fix.

## Upkeep

After a change to covered code, use `sync-verify-skill` in Update mode. Move `synced-at` only after a green run and a passing `red.sh`.
