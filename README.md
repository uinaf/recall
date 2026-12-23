![recall — find and cite local coding conversations.](https://uinaf.dev/og/banner/recall.png)

# recall

An agent-first CLI for finding and citing local coding conversations.

**Early development.** Recall reads OpenCode, Codex, Claude Code and Antigravity history. The index format can still change before version 1. The [roadmap](https://github.com/uinaf/recall/issues/1) tracks more agents.

## Install

Take the archive for your system from the [latest release](https://github.com/uinaf/recall/releases/latest), with `SHA256SUMS` beside it.

| System | Archive | Needs |
| --- | --- | --- |
| macOS on Apple silicon | `recall-VERSION-macos-arm64.tar.gz` | macOS 15 |
| Linux on x64 | `recall-VERSION-linux-x64.tar.gz` | glibc 2.34 |
| Linux on Arm | `recall-VERSION-linux-arm64.tar.gz` | glibc 2.34 |

```sh
shasum -a 256 --ignore-missing -c SHA256SUMS
tar -xzf recall-*.tar.gz
mkdir -p ~/.local/bin && mv recall-*/recall ~/.local/bin/
recall --version
```

The macOS binary is signed and notarized. To check that this repository built an archive, on any system:

```sh
gh attestation verify recall-*.tar.gz --repo uinaf/recall
```

## Use

Build the index, then search one workspace for an original request. Read the prompt and its reply separately, so an agent can distinguish what someone asked for from what happened next.

```sh
recall index
printf '%s\n' 'index local' | recall search --workspace "$PWD"
recall read m7 --workspace "$PWD"
recall read m7 --workspace "$PWD" --reply
```

`m7` stands in for an ID returned by search. An assistant reply can describe an intended change. Check the implementation before reporting that it shipped.

- Lookups never change the index. Run `recall index` again to pick up new conversations.
- A reply with a `snapshot` time may miss anything newer than that time. With `unknown`, it may miss anything.
- `"withheld":true` means that the text may hold a secret, so recall does not show it.
- A conversation belongs to the folder where it started, even if the agent changed folder later.
- `recall doctor` shows what the index covers and which agents it cannot read.
- Replies are JSON on standard output. `recall --help` lists every option.

A second `recall index` waits up to 10 minutes for the first one and says so on standard error. Lookups never wait for it. Until a first run has read some history, they answer `incomplete_index`.

## Errors

An error is a JSON reply too, such as `{"v":1,"error":{"code":"invalid_input","reason":"too_many_keywords"}}`. When a command can help, `next` has it.

| Exit | `code` | Meaning |
| --- | --- | --- |
| 0 | none | The command worked, even if it found nothing or withheld the text. |
| 1 | `internal` | Recall could not do its work. Standard error may say why. |
| 2 | `invalid_input` | The command or its input is wrong. `reason` says how. |
| 3 | `unavailable` | No such prompt in this workspace. |
| 3 | `no_reply` | The prompt has no reply. |
| 4 | `incomplete_index` | No history has been read yet. |
| 5 | `invalid_archive` | The archive is damaged, empty or not an archive. |
| 6 | `conflict` | A skill that recall did not write, or that you edited, is in the way. |
| 7 | `busy` | Another run still writes. Try again later. |
| 8 | `damaged` | The index is damaged. |

`reason` is one of `unknown_command`, `bad_arguments`, `bad_workspace`, `bad_home`, `no_keywords`, `too_many_keywords`, `input_too_long`, `not_text`, `not_found` or `in_use`. Only the first two print the usage on standard error.

### Recover a damaged index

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

## Teach your agent

The bundled skill tells an agent when to look something up and how to cite it.

```sh
recall skill                    # print the skill
recall skill claude             # show the state of the installed copy
recall skill claude --install   # write it
```

Use `codex` or `opencode` in the same way. Install never replaces your own edits or another skill with that name.

## Archives

An archive is one checked JSONL file with everything in the index. It can rebuild the index on a machine that has none of the original history.

```sh
recall export ~/recall-archives
recall verify ~/recall-archives/recall-000001.jsonl
recall restore ~/recall-archives/recall-000001.jsonl --to ~/recall-restored
RECALL_HOME=~/recall-restored recall doctor
```

- Export works with conversations that could not be read. Its reply counts them as `gaps`, and the archive has what the index knew before.
- Export keeps the newest two good archives, and never deletes a damaged one.
- Restore only fills a new index. It never changes the files that the agents own.
- Restore also reads a file from `cass archive export`. Cass shortened and redacted some text, so those messages are marked partial. A later `recall index` replaces a session only when the original transcript covers all of it.
- Archives are plain text that only you can read. Encrypt them before they leave the machine.

## Privacy

The index holds private text. It lives in `RECALL_HOME`, or else in `recall` below `XDG_DATA_HOME`, which is `~/.local/share` by default.

## Build

Install [mise](https://mise.jdx.dev) and a C toolchain that meets [Blood's platform requirements](https://github.com/anomalyco/blood#get-started), then run:

```sh
mise trust && mise install
mise run verify
dist/recall --version
```

[`mise.lock`](mise.lock) pins the Blood compiler. [`build/fetch-sqlite.sh`](build/fetch-sqlite.sh) pins the SQLite source compiled into the binary.

## Contributing

Use synthetic examples in issues. Keep real transcripts, private paths and credentials off GitHub.

## License

[MIT](LICENSE)

## Release

Pull request titles follow [Conventional Commits](https://www.conventionalcommits.org), and the squashed title decides the next version. A `feat` raises the minor version, and a `fix` or `perf` raises the patch version. Other types publish nothing. A breaking change also raises the minor version until 1.0.

Each release is built, installed and tested offline on every platform before [semantic-release](.releaserc.json) publishes it. The version in the source stays `0.0.0`, because CI sets it.

A run that stops after it pushed the tag leaves a version without a release. Publish the tested archives of that run by hand, and delete a leftover draft first:

```sh
gh run download RUN_ID --dir run && mkdir release && mv run/*/* release/
packaging/collect.sh VERSION release
gh release create vVERSION --verify-tag --generate-notes release/*.tar.gz release/SHA256SUMS
```
