# workflows

Reusable GitHub Actions workflows, composite actions and caller templates, shared across repos. Call them with `uses: beloso/workflows/...@v1`. The repo holds no secrets; callers pass any they need.

## Catalogue

| Name | Purpose | Permissions | Docs |
| --- | --- | --- | --- |
| `actions-lint` (workflow, action) | `actionlint` (sha256-verified) then `pin-check` | `contents: read` | [docs/actions-lint.md](docs/actions-lint.md) |
| `gitleaks` (workflow, action) | Scan a range or the full history for secrets (gitleaks, sha256-verified), redacted JSON report, optional SARIF | `contents: read` (`security-events: write` for SARIF) | [docs/gitleaks.md](docs/gitleaks.md) |
| `pin-check` (action) | Fail on third-party `uses:` not pinned to a full SHA | `contents: read` | [docs/pin-check.md](docs/pin-check.md) |
| `wiki-check` (workflow, action) | Check `docs/wiki/` links, capability coverage, size and drift | `contents: read` | [docs/wiki-check.md](docs/wiki-check.md) |

Each entry has a `docs/<name>.md` with inputs, secrets, outputs, permissions, a copy-paste caller snippet and breaking-change notes.

## Caller conventions

- **Versions:** `@v1` is the moving major tag (non-breaking updates only); `@vX.Y.Z` is immutable. Pin to `@vX.Y.Z` when you need exact reproducibility. A breaking change ships as a new major.
- **Permissions:** set `permissions: contents: read` at the top of your calling workflow and add only what a workflow's docs say it needs (for example `security-events: write`). Reusable workflows declare least-privilege job permissions themselves.
- **Secrets:** pass secrets explicitly by name under `secrets:`. Never use `secrets: inherit`.
- Never trigger these workflows from `pull_request_target`.

## Contributing

Rules for humans and agents are in [AGENTS.md](AGENTS.md). Tests: `bash tests/run.sh` locally; the `self-test` workflow runs in CI (fixture layout in [tests/fixtures/README.md](tests/fixtures/README.md)).
