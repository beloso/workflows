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

Releases are cut locally by the repo owner (`GITHUB_TOKEN` cannot push a commit that changes workflow files, and a GitHub App token would add an App and a secret). From a clean checkout of `main` that equals `origin/main`, with `gh` authenticated:

```sh
scripts/release.sh X.Y.Z --dry-run   # no leading v; prints the diff, notes preview and push commands
scripts/release.sh X.Y.Z
```

The script:

- refuses a version that is not `X.Y.Z`, is not greater than the last `vX.Y.Z` tag, or is a minor/patch bump while a PR labelled `breaking` merged since that tag (a breaking change needs a new major); the first release accepts any valid version;
- rewrites every `uses: beloso/workflows/.github/actions/<name>@...` in `.github/workflows/*.yml` to `@vX.Y.Z`, then fails if any such ref is left at another version;
- commits that on a detached HEAD, tags it `vX.Y.Z` (it fails if the tag exists locally or on origin) and force-moves the major tag `vX` to it, so `main` never gets the release commit and keeps pointing at `@main`;
- prints what it will push, then pushes the two tags atomically.

Pushing `vX.Y.Z` triggers the `release` workflow (`.github/workflows/release.yml`, the only job with `contents: write`), which creates the GitHub Release with generated notes (grouped by PR label, see `.github/release.yml`); if the Release already exists it says so and succeeds. Only repo admins can move `vX` (`major tags owner only` ruleset, see `.github/rulesets/README.md`); `vX.Y.Z` tags have no bypass.

Scripts live in `.github/scripts/release/` and `scripts/release.sh`, and are tested by `tests/release.test.sh`.

## Contributing

Rules for humans and agents are in [AGENTS.md](AGENTS.md). Tests: `bash tests/run.sh` locally, and `tests/run-linux.sh` to run them as CI does, in an Ubuntu container (needs Docker); the `self-test` workflow runs in CI (fixture layout in [tests/fixtures/README.md](tests/fixtures/README.md)).
