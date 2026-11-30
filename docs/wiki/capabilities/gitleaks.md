# gitleaks

Scans a commit range or the full history for secrets with the upstream gitleaks CLI (v8.30.1, MIT), sha256-pinned; composite action plus reusable workflow. Linux runners only.

## Behaviour

- The CLI is run directly, not gitleaks-action (which needs a licence key for organization repos and ships a stale gitleaks) ([#10](https://github.com/beloso/workflows/issues/10)).
- gitleaks 8.30.1 with linux x64 and arm64 sha256 fixed in the action, chosen by `runner.arch`; no version input; a bump is a minor release, a major if it adds findings on this repo's history ([#11](https://github.com/beloso/workflows/issues/11), [docs](../../gitleaks.md)).
- `scope: auto`: `pull_request` scans `base..head`, `push` scans `before..after`, `schedule`/`workflow_dispatch` scan full history; `range` and `full` override ([#11](https://github.com/beloso/workflows/issues/11), [docs](../../gitleaks.md)).
- A push that creates a branch (zero `before`) or whose `before` is absent (force push) scans the full history, with a note in the summary ([docs](../../gitleaks.md)).
- A shallow checkout, an unreachable range or a bad scope is a scan error, never a silent pass ([docs](../../gitleaks.md), [script](../../../.github/actions/gitleaks/gitleaks.sh)).
- Leaks exit 2 so the summary tells them from errors (`leaks found`, `scan error`, `not run` for a checksum failure) ([#11](https://github.com/beloso/workflows/issues/11), [docs](../../gitleaks.md)).
- `--redact` is always on and not configurable; the log, summary and reports hold no secret value ([#11](https://github.com/beloso/workflows/issues/11)).
- Config comes from the caller: `.gitleaks.toml` at the root, else defaults; optional `config-path` and `baseline-path` (a gitleaks JSON report); `.gitleaksignore` is read by gitleaks. No central config ([#11](https://github.com/beloso/workflows/issues/11), [docs](../../gitleaks.md)).
- The workflow uploads the redacted JSON report as artifact `gitleaks-report`, 7 days, also after failure ([#11](https://github.com/beloso/workflows/issues/11), [docs](../../gitleaks.md)).
- The action takes `base`, `head`, `path`, `report-path`, `report-format` besides the workflow's three inputs; no secrets, no outputs ([docs](../../gitleaks.md)).
- Permissions `contents: read` only; the checkout needs `fetch-depth: 0` ([#14](https://github.com/beloso/workflows/issues/14), [docs](../../gitleaks.md)).
- Job name `gitleaks` and artifact name `gitleaks-report` are API ([docs](../../gitleaks.md)).
- Test fixtures assemble their fake secrets at runtime so the history stays clean ([docs](../../gitleaks.md)).

## Decisions

- [#10 Running gitleaks in a reusable workflow](https://github.com/beloso/workflows/issues/10): research and resolution (CLI over the action; `--exit-code=2`; `--redact`).
- [#11 gitleaks workflow contract](https://github.com/beloso/workflows/issues/11): scope, config, failure and output, version.
- [#14 Permissions and secrets](https://github.com/beloso/workflows/issues/14): SARIF split out, see [gitleaks-sarif](gitleaks-sarif.md).

## In the code

- [`.github/actions/gitleaks/`](../../../.github/actions/gitleaks/) (`gitleaks.sh`, with a source-able function seam, see [map](../map.md#seams)); workflow [`gitleaks.yml`](../../../.github/workflows/gitleaks.yml).
- Tests: [`tests/gitleaks.test.sh`](../../../tests/gitleaks.test.sh), fixtures built by [`tests/fixtures/gitleaks/make-repo.sh`](../../../tests/fixtures/gitleaks/make-repo.sh).
- Docs: [docs/gitleaks.md](../../gitleaks.md).

## Related

- [gitleaks-sarif](gitleaks-sarif.md); [repo-ci](repo-ci.md) (`secrets.yml` scans this repo, many `gitleaks-*` self-test cases).
- Gotchas: [gitleaks quirks](../gotchas.md#gitleaks).
