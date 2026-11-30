# gitleaks

Scans a commit range or the full history for secrets with a pinned, sha256-verified gitleaks (v8.30.1, linux x64 and arm64, chosen by `runner.arch`). Ships as a composite action and a reusable workflow wrapping it ([#11](https://github.com/beloso/workflows/issues/11), [#14](https://github.com/beloso/workflows/issues/14), [#15](https://github.com/beloso/workflows/issues/15)). Linux runners only; there is no version input, a gitleaks bump is a minor release.

- Workflow: `beloso/workflows/.github/workflows/gitleaks.yml@v1` (checks out with full history, scans, uploads a JSON report, optionally uploads SARIF).
- Action: `beloso/workflows/.github/actions/gitleaks@v1` (for callers that run their own checkout; the checkout needs `fetch-depth: 0`).

## Inputs

Workflow (`workflow_call`):

| Input | Default | Meaning |
| --- | --- | --- |
| `scope` | `auto` | `auto`, `range` or `full` (see below). |
| `config-path` | empty | A gitleaks config (`--config`). Empty: `.gitleaks.toml` at the repo root if present, else gitleaks defaults. |
| `baseline-path` | empty | A gitleaks JSON report; the findings in it are ignored. |
| `sarif-upload` | `false` | Also upload SARIF to code scanning (needs `security-events: write`). |

The action takes `scope`, `config-path` and `baseline-path` too, plus:

| Input | Default | Meaning |
| --- | --- | --- |
| `base`, `head` | empty | Explicit range (`base` exclusive, `head` inclusive). When both are set they override the event's range. |
| `path` | `.` | Repository to scan, relative to the workspace. |
| `report-path` | empty | Write a redacted report here (also on clean runs). Empty: no report. |
| `report-format` | `json` | `json`, `sarif`, `csv`, `junit` or `template`; only with `report-path`. |

No secrets and no outputs. `--redact` is always on and not configurable: neither the log, the summary nor any report holds a secret value.

## Scope

With `scope: auto` the event decides:

| Event | Scanned |
| --- | --- |
| `pull_request` | `base..head` of the PR |
| `push` | `before..after` |
| `push` creating a branch (all-zero `before`) | the full history (no base exists) |
| `schedule`, `workflow_dispatch`, others | the full history |

`full` always scans everything; `range` needs `base` and `head` (action) or a `pull_request`/`push` event, else it is a scan error. An unreachable range is a scan error too, never a silent pass.

## Caller config

Everything lives in the calling repo; there is no central config.

- `.gitleaks.toml` at the root is picked up automatically; `config-path` points elsewhere. Extend the defaults with `[extend] useDefault = true`.
- `.gitleaksignore` (one finding fingerprint per line, from the report's `Fingerprint`) is read by gitleaks itself.
- `baseline-path`: generate one with `gitleaks git --report-format json --report-path baseline.json` and commit it; later runs report only new findings.

## Result

The job fails on leaks and on scan errors; the step summary says which:

- `leaks found` (exit 2 from gitleaks): rule, file and commit are in the step log. Rotate real secrets; deleting them from a later commit does not remove them from history.
- `scan error` (bad scope, range not in the checkout, gitleaks failure): nothing was fully scanned, this is not a leak result.
- `not run`: the download failed its checksum check.

The workflow uploads the redacted JSON report as artifact `gitleaks-report` (7 days, also after a failure).

## Permissions

The workflow's `gitleaks` job needs `contents: read`. The `sarif` job runs only with `sarif-upload: true` (also after leaks failed the scan) and declares `security-events: write`, `actions: read` and `contents: read` (the last two for private repos). Permissions cannot be conditional, so a reusable workflow can only be granted what its caller grants: set `permissions: contents: read` at the top of your workflow and, when you enable SARIF, add `security-events: write` and `actions: read` to the calling job. If GitHub refuses to start the run for a permissions mismatch while `sarif-upload` is off, grant them there too. SARIF upload does not work for PRs from forks (their token is read-only), so use `sarif-upload` on `push` and `schedule` only.

## Caller snippet (workflow)

```yaml
name: secrets

on:
  pull_request:
  push:
    branches: [main]
  schedule:
    - cron: "17 4 * * 1" # weekly full-history scan

permissions:
  contents: read

jobs:
  gitleaks:
    uses: beloso/workflows/.github/workflows/gitleaks.yml@v1
```

With SARIF on pushes and the weekly scan, give the calling job more:

```yaml
jobs:
  gitleaks:
    permissions:
      contents: read
      security-events: write
      actions: read
    uses: beloso/workflows/.github/workflows/gitleaks.yml@v1
    with:
      sarif-upload: ${{ github.event_name != 'pull_request' }}
```

## Caller snippet (action)

```yaml
jobs:
  gitleaks:
    runs-on: ubuntu-latest
    permissions:
      contents: read
    steps:
      - uses: actions/checkout@<sha> # vX.Y.Z
        with:
          fetch-depth: 0
          persist-credentials: false
      - uses: beloso/workflows/.github/actions/gitleaks@v1
```

This repo scans itself this way (`.github/workflows/secrets.yml`), by local path, because a PR cannot change the `@main` action the wrapper calls. Test fixtures assemble their fake secrets at runtime so the history stays clean.

## Breaking-change notes

- The job names `gitleaks` and `sarif` are part of the interface (callers may require the checks); renaming them needs a new major. So does removing or renaming an input, widening `permissions`, or the artifact name `gitleaks-report`.
- A gitleaks bump can add findings: it ships as a minor only when it adds none on this repo's own history, otherwise as a major.
