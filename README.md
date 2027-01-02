![recall — find and cite local coding conversations.](https://uinaf.dev/og/banner/recall.png)

# recall

Find your prompts and replies in local OpenCode, Codex, Claude Code and
Antigravity history. Recall is one binary, with no account or daemon.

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

Ask “What did we decide about retries last week?” The skill tells the agent
to find the prompt, read the reply and cite the source, session and date.
If the index may be missing the answer,
it tells the agent to run `recall index` once and search again.

To look it up yourself, run these in your project. Replace `ID` with a
prompt's `id` from the search results:

```sh
echo 'retries' | recall search --workspace "$PWD"
recall read ID --workspace "$PWD"
recall read ID --workspace "$PWD" --reply
```

Search stays in this repository, including its worktrees and other clones.
The one exception is [the current conversation](docs/reference.md#the-current-conversation)
and its parents, which can come from other repositories. `recall --help` lists commands.

## Back up

Agents delete old transcripts, so the index can hold the only copy. Export it
regularly, and before moving machines:

```sh
recall export ~/recall-archives
```

On a new machine, restore your archive before the first `recall index`:

```sh
recall restore ~/recall-archives/recall-000001.jsonl --to ~/.local/share/recall
```

- `restore` also accepts [cass exports](docs/reference.md#archives).
- For another computer's history, [import each trusted export](docs/reference.md#import-and-freshness)
  from a private local file, then use `search` and `read` as usual.
  `recall doctor` shows which agents are indexed and when each source was read.
- [Raw Codex recovery](docs/reference.md#raw-codex-recovery) includes deleted
  threads still in the databases. The copies are unencrypted and unredacted.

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
