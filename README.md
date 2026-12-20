<img src="assets/icon.png" width="128" height="128" alt="Recall">

# recall

An agent-first CLI for finding and citing local coding conversations.

**Planning stage.** There is no installable build yet. The [roadmap](https://github.com/uinaf/recall/issues/1) starts with a portability check for [Blood](https://github.com/anomalyco/blood) and SQLite FTS5.

## Proposed workflow

Search one workspace for an original request. Read the prompt and its reply separately, so an agent can distinguish what someone asked for from what happened next.

```sh
printf '%s\n' 'index local' | recall search --workspace "$PWD"
recall read m7 --workspace "$PWD"
recall read m7 --workspace "$PWD" --reply
```

`m7` stands in for an ID returned by search. An assistant reply can describe an intended change. Check the implementation before reporting that it shipped.

The first adapters will target OpenCode and Codex. The plan includes a bundled skill and verified archives for offline recovery.

Use synthetic examples in issues. Keep real transcripts, private paths and credentials off GitHub.
