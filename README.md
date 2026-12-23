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

- Lookups never change the index. Run `recall index` again to pick up new conversations.
- A reply with a `snapshot` time may miss anything newer than that time. With `unknown`, it may miss anything.
- `"withheld":true` means that the text may hold a secret, so recall does not show it.
- A conversation belongs to the folder where it started, even if the agent changed folder later.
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

- Export works with conversations that could not be read. Its reply counts them as `gaps`, and the archive has what the index knew before.
- Export keeps the newest two good archives, and never deletes a damaged one.
- Restore only fills a new index. It never changes the files that the agents own.
- Restore also reads a file from `cass archive export`. Cass shortened and redacted some text, so those messages are marked partial. A later `recall index` replaces a session when it finds the original transcript.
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
