# homebrew-tap

Homebrew formulae for `alz`, the command-line tool of
[agent-layerz](https://github.com/gautamr/agent-layerz).

## Install

```sh
brew install gautamr/tap/alz
alz --version
```

or `brew tap gautamr/tap` first and then `brew install alz`. Upgrade with `brew upgrade alz`.

The formula installs the prebuilt `alz` binary of a GitHub release of agent-layerz: macOS (Apple
silicon and Intel) and Linux (arm64 and x86_64, statically linked). `brew test alz` runs
`alz --version`.

## How the formula is updated

`Formula/alz.rb` is written by the workflow
[`update-formula`](.github/workflows/update-formula.yml) and by nothing else; do not edit it by hand.
agent-layerz holds no credential to this repository. This repository pulls:

1. Once a day, and when started by hand, the workflow reads the latest final release of
   agent-layerz (a pre-release is never picked up by the schedule).
2. It downloads the four archives and `SHA256SUMS` of the release.
3. For each archive it checks the SHA-256 against `SHA256SUMS` and runs `gh attestation verify`
   against `gautamr/agent-layerz`, requiring the signer workflow
   `.github/workflows/release.yml`, the release tag as the source ref, and a GitHub-hosted runner
   ([`scripts/verify-release.sh`](scripts/verify-release.sh)). One failure refuses the whole run.
4. Only then it writes the formula, with one URL and SHA-256 for each platform
   ([`scripts/render-formula.sh`](scripts/render-formula.sh)), and commits it with this
   repository's own workflow token.

The release's assets, notes and tag name are untrusted input: the tag must be `v<semver>`, reaches
the shell only through environment variables, and nothing downloaded is unpacked, run or evaluated
by the workflow.

### Running it by hand

Actions, "update-formula", "Run workflow":

- `tag` (optional): a release such as `v0.2.0-rc.1`. Empty means the latest final release. Naming a
  pre-release and leaving `publish` on commits that pre-release to the formula.
- `publish`: turn it off to verify the release and show the formula in the run summary without
  committing. A run started on a branch other than the default one never commits either.

A scheduled workflow in a public repository is switched off by GitHub after 60 days without
repository activity; enable it again from the Actions tab if that happens.

## License

[MIT](LICENSE)
