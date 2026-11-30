# gitleaks

Scans a commit range or the full history for secrets with a pinned, sha256-verified gitleaks (v8.30.1, linux x64 and arm64, chosen by `runner.arch`). Ships as a composite action and a reusable workflow wrapping it ([#11](https://github.com/beloso/workflows/issues/11), [#14](https://github.com/beloso/workflows/issues/14), [#15](https://github.com/beloso/workflows/issues/15)). Linux runners only; there is no version input, a gitleaks bump is a minor release.

- Workflow: `beloso/workflows/.github/workflows/gitleaks.yml@v1` (checks out with full history, scans, uploads a JSON report).
- Workflow `beloso/workflows/.github/workflows/gitleaks-sarif.yml@v1`: uploads findings to code scanning, see [SARIF upload](#sarif-upload-gitleaks-sarifyml).
- Action: `beloso/workflows/.github/actions/gitleaks@v1` (for callers that run their own checkout; the checkout needs `fetch-depth: 0`).

## Inputs

Workflow (`workflow_call`):

| Input | Default | Meaning |
| --- | --- | --- |
| `scope` | `auto` | `auto`, `range` or `full` (see below). |
| `config-path` | empty | A gitleaks config (`--config`). Empty: `.gitleaks.toml` at the repo root if present, else gitleaks defaults. |
| `baseline-path` | empty | A gitleaks JSON report; the findings in it are ignored. |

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
| `push` creating a branch (all-zero `before`), or whose `before` commit is not in the checkout (force push) | the full history (no base exists), with a note in the summary |
| `schedule`, `workflow_dispatch`, others | the full history |

`full` always scans everything. A shallow checkout (no `fetch-depth: 0`) is a scan error in every mode, since commits would be missing; `range` needs `base` and `head` (action) or a `pull_request`/`push` event, else it is a scan error. An unreachable range is a scan error too, never a silent pass.

## Caller config

Everything lives in the calling repo; there is no central config.

- `.gitleaks.toml` at the root is picked up automatically; `config-path` points elsewhere. Extend the defaults with `[extend] useDefault = true`.
- `.gitleaksignore` (one finding fingerprint per line, from the report's `Fingerprint`) is read by gitleaks itself.
- `baseline-path`: generate one with `gitleaks git --report-format json --report-path baseline.json` and commit it; later runs report only new findings.

## Result

The job fails on leaks and on scan errors; the step summary says which:

- `leaks found` (exit 2 from gitleaks): the step log lists each finding (`--verbose`): rule, file, line, commit, author and date, with the secret value redacted. Author name and email appear in the log. Rotate real secrets; deleting them from a later commit does not remove them from history.
- `scan error` (bad scope, shallow checkout, range not in the checkout, gitleaks failure): nothing was fully scanned, this is not a leak result.
- `not run`: the download failed its checksum check.

The workflow uploads the redacted JSON report as artifact `gitleaks-report` (7 days, also after a failure).

## Permissions

`gitleaks.yml` has one job, `gitleaks`, and needs only `contents: read`. SARIF upload is a separate workflow (below) so that callers who do not want code scanning never have to grant `security-events: write`.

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

## SARIF upload (`gitleaks-sarif.yml`)

`beloso/workflows/.github/workflows/gitleaks-sarif.yml@v1` scans and uploads a SARIF report to code scanning under category `gitleaks`. It is separate from `gitleaks.yml` because GitHub validates the permissions of every job in a called workflow at startup, even skipped ones: a `sarif` job needing `security-events: write` inside `gitleaks.yml` made callers granting only `contents: read` fail with `startup_failure` ([#14](https://github.com/beloso/workflows/issues/14), addendum).

- Inputs: `scope`, `config-path`, `baseline-path`, same meaning and defaults as above. No secrets, no outputs.
- One job, `sarif`, with `contents: read`, `security-events: write` and `actions: read` (the last two for private repos). The caller must grant all three.
- The scan step is `continue-on-error`: leaks do not fail this workflow, the pass/fail check is `gitleaks.yml`'s job. Findings are uploaded also when the scan found leaks.
- SARIF upload does not work for PRs from forks (their token is read-only), so call it on `push` and `schedule` only.

```yaml
jobs:
  gitleaks-sarif:
    if: github.event_name != 'pull_request'
    permissions:
      contents: read
      security-events: write
      actions: read
    uses: beloso/workflows/.github/workflows/gitleaks-sarif.yml@v1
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

- The job names `gitleaks` (in `gitleaks.yml`) and `sarif` (in `gitleaks-sarif.yml`) are part of the interface (callers may require the checks); renaming them needs a new major. So does removing or renaming an input, widening `permissions`, or the artifact name `gitleaks-report`.
- A gitleaks bump can add findings: it ships as a minor only when it adds none on this repo's own history, otherwise as a major.
