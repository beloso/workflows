# workflows

Reusable GitHub Actions workflows, composite actions and caller templates, shared across repos. Call them with `uses: beloso/workflows/...@v1`. The repo holds no secrets; callers pass any they need.

## Catalogue

| Name | Purpose | Permissions | Docs |
| --- | --- | --- | --- |
| `actions-lint` (workflow, action) | `actionlint` (sha256-verified) then `pin-check` | `contents: read` | [docs/actions-lint.md](docs/actions-lint.md) |
| `gitleaks` (workflow, action) | Scan a range or the full history for secrets (gitleaks, sha256-verified), redacted JSON report | `contents: read` | [docs/gitleaks.md](docs/gitleaks.md) |
| `gitleaks-sarif` (workflow) | Scan with gitleaks and upload the findings to code scanning (SARIF); separate from `gitleaks` so its callers need not grant write permissions | `contents: read`, `security-events: write`, `actions: read` | [docs/gitleaks.md](docs/gitleaks.md#sarif-upload-gitleaks-sarifyml) |
| `pin-check` (action) | Fail on third-party `uses:` not pinned to a full SHA | `contents: read` | [docs/pin-check.md](docs/pin-check.md) |
| `wiki-check` (workflow, action) | Check `docs/wiki/` links, capability coverage, size and drift | `contents: read` | [docs/wiki-check.md](docs/wiki-check.md) |

Each entry has a `docs/<name>.md` with inputs, secrets, outputs, permissions, a copy-paste caller snippet and breaking-change notes.

## Caller conventions

- **Versions:** `@v1` is the moving major tag (non-breaking updates only); `@vX.Y.Z` is immutable. Pin to `@vX.Y.Z` when you need exact reproducibility. A breaking change ships as a new major.
- **Permissions:** set `permissions: contents: read` at the top of your calling workflow and add only what a workflow's docs say it needs (for example `security-events: write`). Reusable workflows declare least-privilege job permissions themselves.
- **Secrets:** pass secrets explicitly by name under `secrets:`. Never use `secrets: inherit`.
- Never trigger these workflows from `pull_request_target`.

## Releasing

Releases are cut by the `release` workflow (`.github/workflows/release.yml`), run by hand from the default branch: **Actions → release → Run workflow**, with `version` as `X.Y.Z` (no `v`) and `dry-run` (default on).

1. Dry-run first. It checks the version, prints the ref-rewrite diff and the generated release notes in the job summary, and pushes nothing.
2. Run again with `dry-run` off to release.

The job (the only one with `contents: write`):

- refuses a version that is not `X.Y.Z`, is not greater than the last `vX.Y.Z` tag, or is a minor/patch bump while a PR labelled `breaking` merged since that tag (a breaking change needs a new major); the first release accepts any valid version;
- rewrites every `uses: beloso/workflows/.github/actions/<name>@...` in `.github/workflows/*.yml` to `@vX.Y.Z`;
- commits that on a detached HEAD as `github-actions[bot]`, tags it `vX.Y.Z` (it fails if the tag exists) and pushes only the tag, so `main` never gets the release commit and keeps pointing at `@main`;
- force-moves the major tag `vX` to the release commit, then creates the GitHub Release with generated notes (grouped by PR label, see `.github/release.yml`).

The `major tags owner only` ruleset lets repo admins and the GitHub Actions app (the release job's `GITHUB_TOKEN`) move `vX`; `vX.Y.Z` tags have no bypass. If the major-tag push is rejected, the job fails with an error pointing at the ruleset, before the GitHub Release is created: fix the ruleset, run the printed command, and create the Release by hand. See `.github/rulesets/README.md`.

Scripts live in `.github/scripts/release/` and are tested by `tests/release.test.sh`.

## Contributing

Rules for humans and agents are in [AGENTS.md](AGENTS.md). Tests: `bash tests/run.sh` locally; the `self-test` workflow runs in CI (fixture layout in [tests/fixtures/README.md](tests/fixtures/README.md)).
