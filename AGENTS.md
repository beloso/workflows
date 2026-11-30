# AGENTS.md

`beloso/workflows` is a public repo of reusable GitHub Actions workflows, composite actions and caller templates, consumed by other repos with `uses: beloso/workflows/...@vX.Y.Z`. It holds no secrets; callers pass them. The repo is public so repos under other owners can call it ([#6](https://github.com/beloso/workflows/issues/6)). Each rule below links the ticket that decided it. Planning and charting notes: [#2](https://github.com/beloso/workflows/issues/2).

## Always

- Pin third-party actions by full commit SHA with a version comment, e.g. `uses: actions/checkout@<sha> # v7.0.1` ([#16](https://github.com/beloso/workflows/issues/16)).
- Declare least-privilege `permissions` on every job (default `contents: read`); callers' templates set `permissions: contents: read` at the top ([#16](https://github.com/beloso/workflows/issues/16), [#14](https://github.com/beloso/workflows/issues/14)).
- A reusable workflow never contains a job that needs more permissions than its documented caller grant: GitHub checks every job's permissions at startup, even skipped ones. Put the extra-permission job in its own workflow ([#14](https://github.com/beloso/workflows/issues/14), addendum).
- Pass untrusted input (PR titles, inputs, branch names) through `env:`, never `${{ }}` inside `run:` ([#16](https://github.com/beloso/workflows/issues/16)).
- Declare any future secret by name under `on.workflow_call.secrets` ([#14](https://github.com/beloso/workflows/issues/14)).
- Give every new behaviour a passing and a must-fail fixture in `self-test` ([#16](https://github.com/beloso/workflows/issues/16)).
- Update `docs/<name>.md` and the README catalogue table when inputs or outputs change ([#16](https://github.com/beloso/workflows/issues/16)).
- Label every PR with exactly one type label matching the title type (`feat`→`feature`; `fix`, `docs`, `ci`, `chore`, `refactor`, `test` share their name), plus `breaking` if and only if the title has `!`; `pr-title` checks it, you set it ([#16](https://github.com/beloso/workflows/issues/16), addendum 2).
- Run `actionlint` and the `github-actions-security-review` skill on workflow changes ([#16](https://github.com/beloso/workflows/issues/16)).
- Commits: Conventional Commits, `type(optional scope): imperative subject`, at most 72 chars, no full stop. Types: `feat`, `fix`, `docs`, `ci`, `chore`, `refactor`, `test`. Use `!` for breaking changes. The body says why ([#16](https://github.com/beloso/workflows/issues/16)).
- PRs: fill every section of `.github/pull_request_template.md`; write "n/a" with a reason when one does not apply. The title follows the commit format, and `!` in it if and only if the label `breaking` is set (the `pr-title` job checks both, and the type label) ([#16](https://github.com/beloso/workflows/issues/16)).
- Merge method: **squash** for single-change PRs, so the PR title becomes the commit on `main`; **merge commit** for integration PRs (`impl/*`), so each slice stays one commit on `main` ([#16](https://github.com/beloso/workflows/issues/16), addendum).
- Slice size: one slice per merge into the integration branch; a slice changes one thing reviewable in one read, ideally under ~300 changed lines excluding fixtures; refactors and behaviour changes are separate slices ([#16](https://github.com/beloso/workflows/issues/16), addendum).

## Ask first

- Any breaking change (it needs a new major version) ([#16](https://github.com/beloso/workflows/issues/16)).
- Adding a workflow or action to the catalogue ([#16](https://github.com/beloso/workflows/issues/16)).
- Adding a secret input ([#16](https://github.com/beloso/workflows/issues/16)).
- Widening `permissions` ([#16](https://github.com/beloso/workflows/issues/16), [#14](https://github.com/beloso/workflows/issues/14)).
- Adding a new third-party action ([#16](https://github.com/beloso/workflows/issues/16)).
- Changing rulesets (`.github/rulesets/`) or the release process ([#16](https://github.com/beloso/workflows/issues/16)).
- Bumping gitleaks ([#16](https://github.com/beloso/workflows/issues/16)).
- A PR outside `project-build` over ~300 changed lines: propose how to split it ([#16](https://github.com/beloso/workflows/issues/16), addendum).

## Never

- Use `secrets: inherit` in templates ([#16](https://github.com/beloso/workflows/issues/16), [#14](https://github.com/beloso/workflows/issues/14)).
- Use `pull_request_target` ([#16](https://github.com/beloso/workflows/issues/16), [#14](https://github.com/beloso/workflows/issues/14)).
- Pin actions by tag or branch ([#16](https://github.com/beloso/workflows/issues/16)).
- Move or delete `v*.*.*` tags ([#16](https://github.com/beloso/workflows/issues/16), [#6](https://github.com/beloso/workflows/issues/6)).
- Push to `main` directly ([#16](https://github.com/beloso/workflows/issues/16), [#6](https://github.com/beloso/workflows/issues/6)).
- Put secrets in code, issues or logs ([#16](https://github.com/beloso/workflows/issues/16), [#6](https://github.com/beloso/workflows/issues/6)).
- Skip or disable tests to get green ([#16](https://github.com/beloso/workflows/issues/16)).
