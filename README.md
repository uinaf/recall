![recall — find and cite local coding conversations.](https://uinaf.dev/og/banner/recall.png)

# recall

[![BloodPkg](https://bloodpkg.org/badge/uinaf/recall.svg)](https://bloodpkg.org/pkg/uinaf/recall/)

Find what you told your coding agent, and what it answered.

```console
$ echo 'index local' | recall search --workspace ~/acme
{"v":1,"results":[{"id":"m7c1e","session":"5f0d2a","source":"codex","index":1,"date":"2026-01-02T10:00:00Z","excerpt":"Keep the index local?"}]}

$ recall read m7c1e --workspace ~/acme
{"v":1,"id":"m7c1e","session":"5f0d2a","source":"codex","date":"2026-01-02T10:00:00Z","excerpt":"Keep the index local?"}

$ recall read m7c1e --workspace ~/acme --reply
{"v":1,"id":"m7c1e","session":"5f0d2a","source":"codex","date":"2026-01-02T10:00:00Z","excerpt":"Yes. Use SQLite."}
```

Recall searches the history that OpenCode, Codex, Claude Code and Antigravity
already keep on your machine. It is one binary, with no account and no daemon.

## Install

```sh
brew trust --formula uinaf/tap/recall
brew install uinaf/tap/recall
```

It runs on macOS 15 with Apple silicon, and on Linux with glibc 2.34. Without
Homebrew, take an archive from the [latest release].

The macOS binary is signed and notarized. To check that this repository built
an archive, on any system:

```sh
gh attestation verify recall-VERSION-linux-x64.tar.gz --repo uinaf/recall
```

## Use

Index your history, then install the skill that teaches your agent to look things up:

```sh
recall index
recall skill claude --install   # or codex, or opencode
```

Now ask it:

> What did we decide about retries last week?

The agent finds your prompt, reads the reply, and cites the session and date. It
looks only at conversations in the same repository, including its worktrees and
other clones. When the index is behind, it runs `recall index` again, which takes
a second or two.

`recall doctor` shows which agents the index covers, and `recall --help` lists
every command.

## Back up

For a separate, unencrypted copy of Codex's raw history, run
`recall snapshot codex --to /absolute/path/to/new-folder`. This reads
`CODEX_HOME` (default `~/.codex`) and includes deleted threads still present
in the databases. It bypasses search filters and redaction. Keep the folder
private and encrypt it before upload. This command leaves the index alone.

Agents delete old transcripts, but Recall keeps what it has read. Export it to an
archive:

```sh
recall export ~/recall-archives
```

To search another computer's history alongside yours, bring a trusted export
here as a private local file. Run `recall import ~/incoming/recall-000001.jsonl`
and use your usual `search` and `read` commands. Repeat for each new export.
`recall doctor` shows when each source was last read. See [import and freshness](docs/reference.md#import-and-freshness).

On a new machine, restore the archive before the first `recall index`:

```sh
recall restore ~/recall-archives/recall-000001.jsonl --to ~/.local/share/recall
```

Coming from cass? `recall restore` also reads what `cass archive export` wrote.

## Privacy

- Nothing leaves your machine. Recall makes no network calls.
- Recall reads your agents' files and never changes them.
- Replies hide text that looks like a secret, but Recall can miss one.
- The index and the archives hold everything as plain text that only your user
  can read. Encrypt an archive before you move it.

## Links

- [Replies, errors and recovery](docs/reference.md)
- [Contributing](https://github.com/uinaf/recall/blob/main/CONTRIBUTING.md)
- [Security](https://github.com/uinaf/recall/security/policy)
- [MIT license](LICENSE)

[latest release]: https://github.com/uinaf/recall/releases/latest
