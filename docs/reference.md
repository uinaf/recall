# Replies, errors and recovery

Every reply except the skill, help and version text is one JSON object on standard output.

## Replies

In both `recall search` and `recall read`:

| Field | Meaning |
| --- | --- |
| `session`, `source`, `date` | The conversation, the agent it ran in and the time of the prompt. |
| `source_id` | The source's `id` in `recall doctor`. Use `id` on the result itself for `recall read`. |
| `snapshot` | Anything newer than this time may be missing. With `unknown`, anything may be missing. |
| `[hidden]` | Something that may be a secret stood here. A value that one message calls a secret is hidden in the whole conversation, and a search does not find hidden text. Recall can miss a secret, so treat all text as private. |

In `recall search`:

| Field | Meaning |
| --- | --- |
| `results` | Up to five prompts from the folder, best match first. |
| `elsewhere` | Up to five more from other folders of the same repository, such as worktrees and clones. |
| `replies` | Up to five turns where the agent wrote the keywords, from the whole repository. Each result cites the prompt that started the turn. |
| `excerpt` | The part of the prompt, or in `replies` of the agent's message, that matches best. |
| `folder` | Where a conversation in `elsewhere` or `replies` ran, when that is not the given folder. |
| `from` | Where the agent's message that matches starts. `recall read ID --replies --from N` shows it. Absent when that is the start. |
| `weak` | Each result matches only one of the keywords. Strong local prompts suppress weak `elsewhere` prompts. Replies qualify independently. |
| `possible_mirror` | Another visible session has the same prompt at the same millisecond. It may be a copy or a fork. Read each citation separately. |

In `recall read`:

| Field | Meaning |
| --- | --- |
| `excerpt` | Up to 4000 characters of the text. |
| `truncated` | The text goes on. `--from 4000` shows the next part. |
| `replies` | Only with `--reply` or `--replies`: how many messages the agent wrote before the next prompt, when that is more than one. `--reply` shows the last one, `--replies` all of them in order with an empty line between two. |
| `partial` | Words may be missing or changed, because Recall read this text from a damaged transcript, a fallback source or a cass archive. `--from` cannot show more of it. |

`session`, `source` and `date` always describe the prompt `ID`, also with `--reply`, `--replies` or `--before`.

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

`recall snapshot codex --to DIR` creates a private directory at a new absolute
path. Each `thread_history_N.sqlite` holds a consistent copy of one database,
including committed changes in its write-ahead log. The files can represent
different moments. `thread_projects.sqlite` maps `threads.id` to `cwd` and
`source` when the readable state databases agree. Missing or conflicting
mappings leave both columns null.

The reply reports `histories` copied, `unmapped` threads and `unavailable`
state databases. A missing, empty or damaged history fails the command. Use
only a successful result. After interruption, check the destination for
partial files and retry with a new path. Open the copies with SQLite.
`recall restore` accepts Recall archives only. Raw snapshots include private
data outside the searchable history and have no encryption or redaction.

A reply from the agent can describe a change that never happened. Check the code.

## What a search covers

Search reads the prompts that you typed and every message that the agent wrote after them, also progress updates. Add `--all` to include subagents and turns that no typed prompt started. It never finds the answer to a slash command, because there is no prompt to cite.

Recall skips a transcript of more than 1 GiB. `recall doctor` lists it as `unreadable`.

A second `recall index` waits up to 10 minutes for the first one. Lookups never wait and never write.

### Repositories

- Two folders belong to one repository when their remotes have the same address. Recall takes `origin`, or the only remote. A fork is another repository.
- Without a remote, or when its address is a path on this computer, only linked worktrees belong together.
- A conversation belongs to the folder where it started, even if the agent changed folder later.
- `recall index` saves the repository, so a conversation stays with it after its folder is gone. It cannot follow a repository that was renamed: use the old folder as `--workspace`.
- Folders keep results relevant and are no access control. Anyone who can run Recall as you can name any folder, and the Git files in a folder say which repository it is.

### The current conversation

`recall search` and `recall read` also find earlier human prompts in the conversation they run in, even when that conversation ran in another folder or repository. The latest user prompt of the conversation and its parents is left out so the question does not match itself. Earlier turns before a compaction remain available as long as the index holds them. Compaction summaries are not user prompts; synthetic prompts such as delegated subagents and replayed context still need `--all`. Assistant replies stay in `replies` and are credited to the agent, never to the user.

The agent names that conversation in a variable:

| Agent | Variable |
| --- | --- |
| OpenCode | `OPENCODE_SESSION_ID` |
| Claude Code | `CLAUDE_CODE_SESSION_ID` |
| Codex | `CODEX_THREAD_ID` |
| Antigravity | `ANTIGRAVITY_CONVERSATION_ID` |

Each variable counts only for sessions of its provider. If one agent runs inside another, both conversations count. A fork is another conversation, so its prompts stay under the usual workspace rules. An ID that is not in the index, such as that of a new subagent, changes nothing. Unset the variable to search only by workspace scope:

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
| 3 | `unavailable` | No such prompt in this workspace. |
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

- An archive is one checked JSONL file with everything in the index. `recall verify FILE` checks it.
- The check finds damage, not forgery. Restore only an archive that you made, because its text becomes your history.
- Export keeps the newest two archives. It removes an older one only when the newest has every conversation in it with at least as many messages, and never removes a damaged one.
- Restore only fills a new index.
- Recall reads archives from older versions. An older Recall refuses an archive from a newer one.
- A cass archive has shortened and redacted text, so its messages are marked partial. A later `recall index` replaces a session only when the original transcript covers all of it.

## Where the index lives

In `RECALL_HOME`, or else in `recall` below `XDG_DATA_HOME`. The default is `~/.local/share/recall`.
