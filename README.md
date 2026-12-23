<img src="assets/icon.png" width="128" height="128" alt="Recall">

# recall

An agent-first CLI for finding and citing local coding conversations.

**Early development.** The binary only reports its version so far. The [roadmap](https://github.com/uinaf/recall/issues/1) tracks search, reading and archives.

## Proposed workflow

Search one workspace for an original request. Read the prompt and its reply separately, so an agent can distinguish what someone asked for from what happened next.

```sh
printf '%s\n' 'index local' | recall search --workspace "$PWD"
recall read m7 --workspace "$PWD"
recall read m7 --workspace "$PWD" --reply
```

`m7` stands in for an ID returned by search. An assistant reply can describe an intended change. Check the implementation before reporting that it shipped.

The first adapters will target OpenCode and Codex. The plan includes a bundled skill and verified archives for offline recovery.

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
