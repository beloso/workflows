# Gotchas

Non-obvious facts that cost time. Sources are linked where one owns the fact; the rest come from build learnings.

## Workflow syntax and permissions

- GitHub validates every job's permissions in a called workflow at startup, even skipped jobs: a caller granting only `contents: read` fails with `startup_failure` if the callee has any job needing more. Put extra-permission jobs in their own workflow ([#14](https://github.com/beloso/workflows/issues/14), addendum; [gitleaks-sarif](capabilities/gitleaks-sarif.md)).
- Untrusted values (PR titles, inputs, branch names) go through `env:`, never `${{ }}` inside `run:` ([#16](https://github.com/beloso/workflows/issues/16)).
- In `action.yml`, quote `description:` values containing `: `; a plain scalar breaks, and actionlint reports it on the caller's `uses:` line ([action.yml](../../.github/actions/gitleaks/action.yml)).
- Wrapper workflows call their action at `@main`, so a PR cannot test its own action through them: PRs test actions by local path, wrapper cases run after merge ([#8](https://github.com/beloso/workflows/issues/8), addendum).
- `GITHUB_TOKEN` cannot push a commit that changes `.github/workflows/`, so releases are cut locally ([#8](https://github.com/beloso/workflows/issues/8), addendum; [release](capabilities/release.md)).
- A required check's name is the job name (`actionlint`, `pr-title`, `self-test`); renaming a job breaks the ruleset and callers ([rulesets](../../.github/rulesets/README.md)). Get the exact names and the Actions app id (15368) from `gh api repos/<owner>/<repo>/commits/<sha>/check-runs`.

## Shell steps

- `run:` steps default to `bash -e {0}`, without pipefail. Capture a failing command's code with `rc=0; cmd || rc=$?`, never `cmd; rc=$?` (the step aborts first) ([self-test.yml](../../.github/workflows/self-test.yml)).
- `cmd | tee` hides `cmd`'s failure without pipefail; set `shell: bash` (which adds `-o pipefail`) when you pipe.
- A pipeline into a `while read` loop loses the failure of a command inside it; the release guard reads from a here-string for that reason ([breaking-guard.sh](../../.github/scripts/release/breaking-guard.sh)).

## gitleaks

- gitleaks 8.30.1 exits 0 ("0 commits scanned") when git rejects the range, so an unreachable base would pass silently. The action runs `git rev-list base..head` first and reports a scan error; keep that check in every range mode ([gitleaks.sh](../../.github/actions/gitleaks/gitleaks.sh)).
- A shallow checkout is refused (scan error): use `fetch-depth: 0` ([docs](../gitleaks.md)).
- Without `--verbose` the log has no finding location (rule, file, commit); the action always passes it ([gitleaks.sh](../../.github/actions/gitleaks/gitleaks.sh)).
- `.gitleaksignore` holds finding fingerprints (from the report's `Fingerprint`), not paths ([docs](../gitleaks.md)).
- `--report-path` writes one report per run; a scan that needs both JSON and SARIF is two runs ([gitleaks.sh](../../.github/actions/gitleaks/gitleaks.sh)).
- Test fixtures assemble fake secrets at runtime so the repo's own history stays clean ([docs](../gitleaks.md)).

## actionlint

- With no file arguments actionlint walks up to the `.git` root and errors when there is no `.github/workflows/`. Pass explicit files for fixture paths; `actions-lint.sh` does, and skips a tree with none ([actions-lint.sh](../../.github/actions/actions-lint/actions-lint.sh)).

## Shell and tools

- `run-gates.sh` splits a gate on newlines, so `shellcheck $(git ls-files '*.sh')` must be piped through `tr '\n' ' '`.
- `gh api` against `actions/*` repos may be blocked in the sandbox. To find a pin use `git ls-remote --tags https://github.com/<owner>/<repo>`: tags are lightweight, but peel `^{}` for annotated ones (for example `github/codeql-action`).
- Rulesets cannot be written through the session proxy; they are JSON in `.github/rulesets/`, imported by hand ([#6](https://github.com/beloso/workflows/issues/6), [rulesets README](../../.github/rulesets/README.md)).

## Parallel slices and self-test

- Parallel slices conflict in `self-test.yml` where jobs are appended and in the aggregate `needs` list. After resolving, check that the aggregate still has `if: always()`, lists every case, and accepts only `success` or `skipped`.
- Must-fail cases assert on `steps.<id>.outcome`, not `conclusion` ([self-test.yml](../../.github/workflows/self-test.yml)).

## Releasing

- No `v*` tag exists yet: `@v1` in docs and templates does not resolve until [#31](https://github.com/beloso/workflows/issues/31) cuts v1.0.0, and internal refs between releases are `@main` ([#8](https://github.com/beloso/workflows/issues/8)).
- Local `main` must equal `origin/main`; the script fetches missing release tags but not the moving major tags, which would be rejected as updates ([release.sh](../../scripts/release.sh)).
- **Dependabot ignores `beloso/workflows` refs.** It bumps the SHA-pinned third-party actions monthly in one `ci:`-prefixed PR labelled `ci` (so `pr-title` passes), but must never touch the internal `@main` refs: `scripts/release.sh` rewrites those per release ([`.github/dependabot.yml`](../../.github/dependabot.yml), [#8](https://github.com/beloso/workflows/issues/8)).
