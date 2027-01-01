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
Commit product changes first. The candidate probe comes from the working tree.
The baseline uses the last [probe](https://github.com/uinaf/recall/tree/d4883cd/probe) for its reply format and handling of forks.
Both builds use the current checkout's compiler, package lock and checked SQLite sources.
The probe renames one removed `msgpack` call in the baseline so that it compiles.

The [reference](probe/search.blood) uses SQLite for tokenization and counts distinct matches in Blood.
It checks equal-score ties and hand-picked rankings. It does not independently verify SQLite or general BM25 scores.
Each fresh index assigns a random source ID. The reference derives each expected citation from that ID and the synthetic transcript.
The lab requires stale text, incorrect fallback and [disclosure](probe/privacy.blood) failures in separate broken builds, then checks the restored build.
Keep running [the full privacy checks](.agents/skills/verify-privacy/SKILL.md) through `mise run verify`.

### Timing sensitivity

On one idle host run `mise run timing` from the same checkout. This opt-in
experiment needs Python with SQLite support and `/usr/bin/time` (GNU
time on Linux). Keep the console log and `dist/timing-*.jsonl`. Don't run
other jobs on that host during collection. On Linux, `taskset -c 2 mise run timing`
pins the experiment to CPU 2 if that CPU is available.

The probe builds the baseline, candidate, a candidate with an extra full-text
scan of the visible prompts, and a clean rebuild after removing that scan.
Each must pass search and privacy checks. The [driver](probe/timing.py)
uses disposable homes and only synthetic Codex transcripts:

| Command | Fixed input | Variation |
| --- | --- | --- |
| Full index | 32 files, 256 prompts, empty index | 8 or 128 tokens per prompt |
| Refresh | 32 files, 256 prompts, saved index | 2 or 16 changed files |
| Lookup | 32 files, 5,120 prompts, saved index | 4 or 28 files in scope |

Every measurement starts from an empty directory or a copy of the same
snapshot. Index checks compare all stored bodies and changed-file counts.
Search checks compare exact citations. Before timing, each build must hide
the sentinel here and find it in its own workspace. Fixture setup, copying
and answer checks are outside the timed interval. Wall and CPU include
the time wrapper. Peak RSS is in bytes. The log separates wrapper-only
samples and first calls after preflight. There are no intentional waits.

Each batch alternates AB and BA for 30 pairs. Summaries report Q1, median
and Q3, with a 95% interval from 4,000 resamples of paired wall differences
(B minus A). Both candidate-only batches must have medians and entire intervals
inside ±100 ms for full indexing or ±10 ms otherwise. Identical baseline and
candidate digests measure noise only. For each lookup, the planted scan's
lower bound must exceed the floor and both noise estimates. The restored
interval must fit inside ±10 ms. Report sensitivity only for workloads that
detect the scan. A noisy batch, inconclusive restoration, or no detected
slowdown leaves the experiment unresolved. Keep timing out of CI.

## Pull requests

Use a [Conventional Commits](https://www.conventionalcommits.org) title.

## Releases

[Release](.github/workflows/release.yml) tests the commit it releases and publishes
nothing if a check fails. Run it manually to rehearse installation without signing
or publishing, such as after a change to `packaging/`. Only pushes to `main` can publish.
If publication stops, follow the [shared recovery steps](https://github.com/uinaf/.github#publish-cli-archives)
with the original run.
