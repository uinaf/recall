---
name: verify-privacy
description: Test Recall privacy after changes to secret hiding, search or read output, repository scope, adapters, restore, or index and archive permissions.
---

# Verify privacy

## Run

Run from the repository root with `sqlite3` and `git` installed:

```sh
mise run privacy
```

`mise run verify` includes this development build and test. Each run indexes
synthetic conversations in a temporary home. It never reads real history.

| Exit | Meaning |
| --- | --- |
| 0 | The last line starts with `all N checks passed`. |
| 1 | A check failed. Its line starts with `FAIL`. |
| 2 | The run is broken and proves nothing. Fix the run first. |

To test another binary, pass its path and a disposable evidence directory.
`drive.sh` deletes that directory first. Use separate paths for concurrent runs.

```sh
.agents/skills/verify-privacy/scripts/drive.sh "$(mise x github:uinaf/recall@VERSION -- sh -c 'command -v recall')" dist/verify-privacy/release
```

The first `index` must report `current` or the run exits 2.

## Red

```sh
.agents/skills/verify-privacy/scripts/red.sh
```

Current code must pass first. Each broken variant must fail exactly the
recorded checks. Look for exit 0 and `each of the N checks fails on at least one variant`.

| Variant | What is broken |
| --- | --- |
| Pre-fix release in [red.sh](scripts/red.sh) | Secrets appear in other messages, guesses are confirmed, a crafted remote works and open files stay open |
| [open.patch](red/open.patch) | Nothing is hidden, and every folder is in scope |
| [closed.patch](red/closed.patch) | Commit hashes are hidden, and the rest of the repository is out of scope |

After you add or rename a check, run `red.sh --write` and review the changed lists. If a patch no longer applies, plant the same bug in the new code.

## Features

| Promise | How it is driven and proven |
| --- | --- |
| A secret that one message names is hidden in the whole conversation | [hide-secrets.md](features/hide-secrets.md) |
| Workspace scope without a current session | [stay-in-repository.md](features/stay-in-repository.md) |
| Only you can open the index and archives | [closed-files.md](features/closed-files.md) |

## Evidence

`dist/verify-privacy/run/` keeps the binary version (`version.txt`), saved JSON
replies, `result.txt`, `modes.txt` and `stderr.txt`. Git ignores it. It survives
cleanup until the next run. All secrets are synthetic. Linux PR checks must pass.

## Scope

- **Bounds:** short Codex, Claude Code and OpenCode conversations, eight extra secret forms, four repositories and one linked worktree. Only Codex is checked again after restore.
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
