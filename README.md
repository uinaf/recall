![recall — find and cite local coding conversations.](https://uinaf.dev/og/banner/recall.png)

# recall

An agent-first CLI for finding and citing local coding conversations.

**Early development.** Recall reads OpenCode, Codex, Claude Code and Antigravity history. There is no release yet, and the index format can still change. The [roadmap](https://github.com/uinaf/recall/issues/1) tracks more agents.

## Use

Build the index, then search one workspace for an original request. Read the prompt and its reply separately, so an agent can distinguish what someone asked for from what happened next.

```sh
recall index
printf '%s\n' 'index local' | recall search --workspace "$PWD"
recall read m7 --workspace "$PWD"
recall read m7 --workspace "$PWD" --reply
```

`m7` stands in for an ID returned by search. An assistant reply can describe an intended change. Check the implementation before reporting that it shipped.

- Only `recall index` writes. Run it again to pick up new conversations.
- A reply with a `snapshot` time may miss anything newer than that time.
- `recall doctor` shows what the index covers and which agents it cannot read.
- Replies are JSON on standard output. `recall --help` lists every option.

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

- Export refuses an index with gaps, and keeps the newest two archives.
- Restore only fills a new index. It never changes the files that the agents own.
- Restore also reads a file from `cass archive export`. Cass shortened and redacted some text, so those messages are marked partial. A later `recall index` replaces every session whose original still exists.
- Archives are plain text that only you can read. Encrypt them before they leave the machine.

## Privacy

The index holds private text. It lives in `~/.local/share/recall`, or in `RECALL_HOME`.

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
