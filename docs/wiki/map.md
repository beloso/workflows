# Map

Where things live. Entry points are public API ([#8](https://github.com/beloso/workflows/issues/8)); see the catalogue in the [README](../../README.md).

## Catalogue entries

Each entry: a composite action `.github/actions/<name>/` (`action.yml` plus the script beside it, run as `bash "$GITHUB_ACTION_PATH/<script>.sh"`) and, for most, a thin reusable workflow `.github/workflows/<name>.yml` wrapping it ([#8](https://github.com/beloso/workflows/issues/8)). Docs in `docs/<name>.md` ([#15](https://github.com/beloso/workflows/issues/15)).

| Entry | Action | Workflow | Page |
| --- | --- | --- | --- |
| wiki-check | [`.github/actions/wiki-check/`](../../.github/actions/wiki-check/) | [`wiki-check.yml`](../../.github/workflows/wiki-check.yml) | [page](capabilities/wiki-check.md) |
| actions-lint | [`.github/actions/actions-lint/`](../../.github/actions/actions-lint/) | [`actions-lint.yml`](../../.github/workflows/actions-lint.yml) | [page](capabilities/actions-lint.md) |
| pin-check | [`.github/actions/pin-check/`](../../.github/actions/pin-check/) | none (action only) | [page](capabilities/actions-lint.md) |
| gitleaks | [`.github/actions/gitleaks/`](../../.github/actions/gitleaks/) | [`gitleaks.yml`](../../.github/workflows/gitleaks.yml) | [page](capabilities/gitleaks.md) |
| gitleaks-sarif | reuses the gitleaks action | [`gitleaks-sarif.yml`](../../.github/workflows/gitleaks-sarif.yml) | [page](capabilities/gitleaks-sarif.md) |

## This repo's own plumbing

- Own workflows: [`lint.yml`](../../.github/workflows/lint.yml), [`pr-title.yml`](../../.github/workflows/pr-title.yml), [`self-test.yml`](../../.github/workflows/self-test.yml), [`secrets.yml`](../../.github/workflows/secrets.yml), [`release.yml`](../../.github/workflows/release.yml); see [repo-ci](capabilities/repo-ci.md) and [release](capabilities/release.md).
- Scripts: [`.github/scripts/pr-title.sh`](../../.github/scripts/pr-title.sh); [`.github/scripts/release/`](../../.github/scripts/release/) (`breaking-guard.sh`, `rewrite-refs.sh`, `assert-refs.sh`); [`scripts/release.sh`](../../scripts/release.sh) (run by the owner).
- Tests: [`tests/run.sh`](../../tests/run.sh) runs every `tests/*.test.sh`; helpers in [`tests/lib/`](../../tests/lib/); fixtures in [`tests/fixtures/<name>/<case>/`](../../tests/fixtures/README.md).
- Rulesets as JSON (imported by hand): [`.github/rulesets/`](../../.github/rulesets/README.md).
- Release-note grouping: [`.github/release.yml`](../../.github/release.yml). PR template: [`.github/pull_request_template.md`](../../.github/pull_request_template.md).
- Contributor rules: [AGENTS.md](../../AGENTS.md) (`CLAUDE.md` is `@AGENTS.md`, [#16](https://github.com/beloso/workflows/issues/16)).
- This wiki is checked by [`wiki.yml`](../../.github/workflows/wiki.yml), which runs the local `wiki-check` action on `docs/wiki/` changes.

## Seams

- The gitleaks script only defines functions when sourced, so tests replace `expected_sha256` or `download_asset` and call `main` (the tamper case); `GITLEAKS_TEST_BIN` is a test-only binary override ([gitleaks.sh](../../.github/actions/gitleaks/gitleaks.sh)).
- `BREAKING_LOOKUP_CMD` replaces the GitHub lookup of `breaking` PRs in the release guard ([breaking-guard.sh](../../.github/scripts/release/breaking-guard.sh)).
