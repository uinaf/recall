# Contributing

Use synthetic examples in issues and tests. Keep real transcripts, private paths and credentials off GitHub.

## Build

Install [mise](https://mise.jdx.dev), the `sqlite3` command and a C toolchain that meets [Blood's platform requirements](https://github.com/anomalyco/blood#get-started), then run:

```sh
mise trust && mise install
mise run verify
mise run build
dist/recall --version
```

## Search lab

Run `mise run lab` from a checkout with [v0.7.4](https://github.com/uinaf/recall/releases/tag/v0.7.4) in its history.
The [probe](probe/lab.blood) builds that commit and `HEAD` in scratch directories.
Commit product changes first. The probe itself comes from the working tree.
Both builds use the current checkout's compiler, package lock and checked SQLite sources.

The [reference](probe/search.blood) uses SQLite for tokenization and counts distinct matches in Blood.
It checks equal-score ties and hand-picked rankings. It does not independently verify SQLite or general BM25 scores.
Each fresh index assigns a random source ID. The reference derives each expected citation from that ID and the synthetic transcript.
The lab requires stale text, incorrect fallback and [disclosure](probe/privacy.blood) failures in separate broken builds, then checks the restored build.
Keep running [the full privacy checks](.agents/skills/verify-privacy/SKILL.md) through `mise run verify`.

## Pull requests

Use a [Conventional Commits](https://www.conventionalcommits.org) title.

## Releases

Run [Release](.github/workflows/release.yml) manually to rehearse installation
without signing or publishing. Only pushes to `main` can publish.
If publication stops, follow the [shared recovery steps](https://github.com/uinaf/.github#publish-cli-archives)
with the original run.
