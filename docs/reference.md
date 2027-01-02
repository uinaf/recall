# Replies, errors and recovery

Every reply except the skill, help and version text is one JSON object on standard output.

## Replies

An agent's reply can describe a change that never happened. Check the code.

In both `recall search` and `recall read`:

| Field | Meaning |
| --- | --- |
| `session`, `source`, `date` | The prompt's conversation, agent and time, even with `--reply`, `--replies` or `--before`. |
| `source_id` | The source's `id` in `recall doctor`. Use `id` on the result itself for `recall read`. |
| `snapshot` | Anything newer than this time may be missing. With `unknown`, anything may be missing. |
| `[hidden]` | Something that may be a secret stood here. A value that one message calls a secret is hidden in the whole conversation, and a search does not find hidden text. Recall can miss a secret, so treat all text as private. |

In `recall search`:

| Field | Meaning |
| --- | --- |
| `results` | Up to five prompts from the folder, best match first. |
| `elsewhere` | Up to five prompts from other folders in the repository or [the current conversation](#the-current-conversation). |
| `replies` | Up to five turns across the search scope where the agent wrote the keywords. Each cites the prompt that started the turn. |
| `excerpt` | The part of the prompt, or in `replies` of the agent's message, that matches best. |
| `folder` | Where a conversation in `elsewhere` or `replies` ran, when that is not the given folder. |
| `from` | Character offset of the matching agent message. Omitted at the start. Use `recall read ID --workspace DIR --replies --from N`. |
| `weak` | Each result matches only one of the keywords. Strong local prompts suppress weak `elsewhere` prompts. Replies qualify independently. |
| `possible_mirror` | Another visible session has the same prompt at the same millisecond. It may be a copy or a fork. Read each citation separately. |

In `recall read`:

| Field | Meaning |
| --- | --- |
| `excerpt` | Up to 4000 characters of the text. |
| `truncated` | The text goes on. `--from 4000` shows the next part. |
| `replies` | Only with `--reply` or `--replies`: how many messages the agent wrote before the next prompt, when that is more than one. `--reply` shows the last one, `--replies` all of them in order with an empty line between two. |
| `partial` | Words may be missing or changed, because Recall read this text from a damaged transcript, a fallback source or a cass archive. `--from` cannot show more of it. |

In `recall export`, `gaps` is the number of conversations that Recall could not read. The archive has what the index knew before.

### Import and freshness

1. On each computer run `recall index`, then `recall export DIR`. Keep each computer's exports in its own private directory. The receipt gives the `path`, `sha256` of the records before the trailer and `counts` of source, session and message records. Copies and forks can have different IDs. Counts cannot tell you how many conversations are unique.
2. Transfer only approved files. Archives contain unredacted text. `recall verify FILE` checks structure, IDs, counts and digest. Anyone who can rewrite a file can replace its digest too. Authenticate the sender and protect the file outside Recall.
3. Run `recall import FILE` for each local Recall archive. It verifies the records in the same transaction that adds them to the selected index. It returns the archive receipt; counts describe the input. After interruption, run the same command again. Use `restore` only for an empty destination.

Imports keep the original citations. Different sources can use the same native session ID.
Within one source and session the shorter history must match the start of the longer one.
Replaying an older export keeps later messages. A conflict cancels the entire import.
Standard error then names the first source, session or message that disagrees, by its `id` in the archive;
keep both files and inspect them in separate temporary indexes. Imported sources stay
detached from live agent folders, even after another export and restore.

For monitoring, save the expected `sources[].id` values from each producer's `recall doctor`
outside Recall. Local IDs use the agent name and random bytes. Rebuilding an index can
change them. Match by ID across computers, never by folder or provider alone.

- An absent ID is missing. `detached: true` identifies an explicit import.
- `read_ms` and `complete_ms` are Unix milliseconds at the source. Compare the last complete
  scan with your own age limit. Flag absent or future times for inspection. Import time
  never refreshes either value. Older archives can have unknown times.
- `complete: false` or a nonzero imported `gap_count` calls for inspection. Imported gaps
  have a count only. A locally current index cannot tell whether another computer has
  newer history. Keep the full doctor output private: local sources include paths.

### Raw Codex recovery

`recall snapshot codex --to DIR` copies raw history from `CODEX_HOME`
(default `~/.codex`) to a new private directory at an absolute path.
It bypasses search filters and leaves the index alone. Keep the copies
private and encrypt them before upload.

Each `thread_history_N.sqlite` holds a consistent copy of one database,
including committed changes in its write-ahead log. The files can represent
different moments. `thread_projects.sqlite` maps `threads.id` to `cwd` and
`source` when the readable state databases agree. Missing or conflicting
mappings leave both columns null.

The reply reports `histories` copied, `unmapped` threads and `unavailable`
state databases. A missing, empty or damaged history fails the command. Use
only a successful result. After interruption, check the destination for
partial files and retry with a new path. Open the copies with SQLite.
`recall restore` cannot read these snapshots. They include private data
outside searchable history, without encryption or redaction.

## What a search covers

Give `search` and `read` an absolute `--workspace DIR` without `..` components.
The filesystem root is invalid. Search takes 1 to 12 keywords on standard input.
It covers typed prompts and subsequent agent messages, including progress updates.
Use `--all` for subagents and turns without a typed prompt. Search never finds
the answer to a slash command, even with `--all`, because there is no prompt to cite.

Recall skips a transcript of more than 1 GiB. `recall doctor` lists it as `unreadable`.

`index`, `import` and `restore` wait up to 10 minutes for another writer.
Lookups never wait for that lock or write to the index.

### Repositories

- Two folders belong to one repository when their remotes have the same address. Recall takes `origin`, or the only remote. A fork is another repository.
- Without a remote, or when its address is a path on this computer, only linked worktrees belong together.
- A conversation belongs to the folder where it started, even if the agent changed folder later.
- `recall index` saves the repository, so a conversation stays with it after its folder is gone. It cannot follow a repository that was renamed: use the old folder as `--workspace`.
- Folders keep results relevant and are no access control. Anyone who can run Recall as you can name any folder, and the Git files in a folder say which repository it is.

### The current conversation

`search` and `read` include indexed human prompts from the current conversation
and its parents, even before compaction or across repositories. To avoid matching
the question itself, `search` skips the latest prompt of each of these sessions.
If the newest message is a queued follow-up, it also skips the last non-queued prompt.

Compaction summaries aren't user prompts. Delegated tasks and replayed context
need `--all`. Credit `replies` to the agent, never the user.

The agent names that conversation in a variable:

| Agent | Variable |
| --- | --- |
| OpenCode | `OPENCODE_SESSION_ID` |
| Claude Code | `CLAUDE_CODE_SESSION_ID` |
| Codex | `CODEX_THREAD_ID` |
| Antigravity | `ANTIGRAVITY_CONVERSATION_ID` |

Each variable selects indexed sessions of its provider. Unknown IDs have no
effect. Nested agents can select both conversations. Other forks follow the
usual workspace rules. Unset all applicable variables for workspace-only
search. For Claude Code alone:

```sh
echo 'index local' | env -u CLAUDE_CODE_SESSION_ID recall search --workspace ~/acme
```

## Errors

An error is a JSON reply too, such as `{"v":1,"error":{"code":"invalid_input","reason":"too_many_keywords"}}`. When a command can help, `next` has it.

| Exit | `code` | Meaning |
| --- | --- | --- |
| 0 | none | The command worked, even if it found nothing. |
| 1 | `internal` | Recall could not do its work. Standard error may say why. |
| 2 | `invalid_input` | The command or its input is wrong. `reason` says how. |
| 3 | `unavailable` | No such prompt in scope, or the Codex snapshot failed. |
| 3 | `no_reply` | The agent said nothing there. |
| 4 | `incomplete_index` | No history has been read yet. |
| 5 | `invalid_archive` | The archive is damaged, empty or not an archive. |
| 6 | `conflict` | An import conflicts with stored history, or a skill that recall did not write or that you edited is in the way. |
| 7 | `busy` | Another run still writes. Try again later. |
| 8 | `damaged` | The index is damaged. |

[`Fault`](https://github.com/uinaf/recall/blob/main/contract/wire.blood) lists each `reason`. For `unknown_command` and `bad_arguments`, standard error also has the usage.

## Recover a damaged index

Recall never deletes a damaged index. `move_away` in the reply names its folder. Move the whole folder, because the files beside `index.db` can hold history too. Then index again:

```sh
mv ~/.local/share/recall ~/recall-damaged
recall index
```

If some of the original history is gone, restore an archive first, and then index:

```sh
recall restore ~/recall-archives/recall-000001.jsonl --to ~/.local/share/recall
recall index
```

## Archives

- A Recall archive is one JSONL file of indexed history. [Verification](#import-and-freshness)
  detects damage but cannot prove who wrote it. Restore only your own archives: their text becomes your history.
- Export keeps the newest two archives. It removes an older one only when the newest has every conversation in it with at least as many messages, and never removes a damaged one.
- Restore only fills a new index.
- Recall reads archives from older versions. An older Recall refuses an archive from a newer one.
- `cass archive export` shortens and redacts text. Recall marks those messages partial. A later `recall index` replaces a session only when the original transcript covers all of it.

## Where the index lives

In `RECALL_HOME`, or else in `recall` below `XDG_DATA_HOME`. The default is `~/.local/share/recall`.
