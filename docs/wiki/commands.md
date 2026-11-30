# Commands

Run from the repo root. Tools: `export PATH=/home/user/.local/bin:$PATH` in the agent sandbox (actionlint, shellcheck, gitleaks installed there; no `act`, no `bats`).

## Local gates

| Gate | Command |
| --- | --- |
| Workflows | `actionlint` (see [gotchas](gotchas.md#actionlint)) |
| Shell | `shellcheck $(git ls-files '*.sh')` |
| Script tests | `bash tests/run.sh` (runs every `tests/*.test.sh`) |
| Pins | `bash .github/actions/pin-check/pin-check.sh .github` |
| actions-lint (both) | `bash .github/actions/actions-lint/actions-lint.sh .` |
| Secrets | `gitleaks dir . --redact --no-banner` |
| This wiki | `bash .github/actions/wiki-check/wiki-check.sh .` (add `--base origin/main` for the drift check) |
| PR title | `bash .github/scripts/pr-title.sh "<title>" "<labels,comma,separated>"` |

Through `run-gates.sh` (skills repo `sdd/scripts/`) the gate string is split on newlines: write `"shellcheck $(git ls-files '*.sh' | tr '\n' ' ')"` ([gotchas](gotchas.md#shell-and-tools)).

CI-only: the `self-test` workflow, whose wrapper cases run after merge only ([repo-ci](capabilities/repo-ci.md)). Required checks on `main`: `actionlint`, `pr-title`, `self-test` ([rulesets](../../.github/rulesets/README.md)).

Before a workflow change also run the `github-actions-security-review` skill ([AGENTS.md](../../AGENTS.md), [#16](https://github.com/beloso/workflows/issues/16)).

## Release

Owner only, from a clean `main` equal to `origin/main`, with `gh` authenticated ([README](../../README.md#releasing), [#8](https://github.com/beloso/workflows/issues/8) addendum):

```sh
scripts/release.sh X.Y.Z --dry-run   # no leading v; diff, notes preview, push commands
scripts/release.sh X.Y.Z             # tag vX.Y.Z, move vX, push both atomically
```

Details in [release](capabilities/release.md). If the push fails, nothing was released: delete the local tags (`git tag -d vX.Y.Z vX`) before retrying ([script](../../scripts/release.sh)).

## Add a self-test case

1. Add a fixture `tests/fixtures/<name>/pass-<what>/` and `fail-<what>/` ([fixtures README](../../tests/fixtures/README.md)). Build fake secrets at runtime.
2. Add jobs to [`self-test.yml`](../../.github/workflows/self-test.yml): a passing action case by local path, and a must-fail case (`continue-on-error: true` plus an assert step on `steps.<id>.outcome`). The patterns are in the comment at the top of that file.
3. A wrapper-workflow case gets `if: github.event_name != 'pull_request'`.
4. List every new job in the `needs` of the aggregate `self-test` job; keep its `if: always()`.
5. For script logic, also add `tests/<name>.test.sh` (standalone, non-zero on failure); `tests/run.sh` picks it up.
6. Update `docs/<name>.md` and the README table if inputs or outputs changed ([AGENTS.md](../../AGENTS.md)).

## Rulesets

JSON in `.github/rulesets/`; import by hand in Settings, Rules, Rulesets ([rulesets README](../../.github/rulesets/README.md), [#6](https://github.com/beloso/workflows/issues/6)).

## PR and commit

Title `type(scope)?: imperative subject`, at most 72 chars; label `breaking`, `feature`, `fix` or the other type label; `!` if and only if `breaking` ([#16](https://github.com/beloso/workflows/issues/16)). `gh` works through REST (`gh api`) only in the agent sandbox.
