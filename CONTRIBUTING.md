# Contributing

Use synthetic examples in issues and tests. Keep real transcripts, private paths and credentials off GitHub.

## Build

Install [mise](https://mise.jdx.dev) and a C toolchain that meets [Blood's platform requirements](https://github.com/anomalyco/blood#get-started), then run:

```sh
mise trust && mise install
mise run verify
dist/recall --version
```

## Release

Commits and pull request titles follow [Conventional Commits](https://www.conventionalcommits.org), and the squashed title decides the next version. A `feat` raises the minor version, and a `fix` or `perf` raises the patch version. Other types publish nothing. A breaking change also raises the minor version until 1.0.

Each release is built, installed and tested offline on every platform before [semantic-release](.releaserc.json) publishes it. It then updates the [Homebrew tap](https://github.com/uinaf/homebrew-tap). The version in the source stays `0.0.0`, because CI sets it.

A run that stops after it pushed the tag leaves a version without a release. Publish the tested archives of that run by hand, and delete a leftover draft first:

```sh
gh run download RUN_ID --dir run && mkdir release && mv run/*/* release/
packaging/collect.sh VERSION release
gh release create vVERSION --verify-tag --generate-notes release/*.tar.gz release/SHA256SUMS
packaging/formula.sh VERSION release/SHA256SUMS   # commit as Formula/recall.rb in the tap
```
