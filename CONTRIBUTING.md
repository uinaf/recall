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

## Pull requests

Use a [Conventional Commits](https://www.conventionalcommits.org) title.

## Releases

Run [Release](.github/workflows/release.yml) manually to rehearse installation
without signing or publishing. Only pushes to `main` can publish.
If publication stops, follow the [shared recovery steps](https://github.com/uinaf/.github#publish-cli-archives)
with the original run.
