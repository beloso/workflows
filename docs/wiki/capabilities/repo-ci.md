# repo-ci

This repo's own CI: lint, PR-title check, secret scan, wiki check and `self-test`, plus the conventions for adding test cases. These are not catalogue entries.

## Behaviour

- `lint.yml` job `actionlint` runs the actions-lint action by local path, so a PR exercises its own version ([workflow](../../../.github/workflows/lint.yml)).
- `pr-title.yml` job `pr-title` validates the title: Conventional Commit `type(scope)?!?: subject`, types `feat fix docs ci chore refactor test`, at most 72 chars, no full stop, imperative subject (past-tense and third-person first words rejected) ([#16](https://github.com/beloso/workflows/issues/16), [script](../../../.github/scripts/pr-title.sh)).
- It also checks exactly one type label matching the title type (`feat` is `feature`) and `breaking` if and only if `!`; it only checks, it never sets labels (that needs `pull-requests: write`, unavailable to forks without `pull_request_target`) ([#16](https://github.com/beloso/workflows/issues/16), addendum 2).
- A `Revert "<title>"` PR is validated by its inner title and never needs `breaking` ([#16](https://github.com/beloso/workflows/issues/16), addendum 2).
- `secrets.yml` job `gitleaks` scans this repo with the action by local path on PR, push to `main` and weekly ([workflow](../../../.github/workflows/secrets.yml)).
- `wiki.yml` job `wiki` runs the wiki-check action by local path when `docs/wiki/**` or the action changes, and on push to `main` ([workflow](../../../.github/workflows/wiki.yml)).
- Required checks on `main`: `actionlint`, `pr-title`, `self-test`, each pinned to Actions (integration id 15368); merge methods squash and merge only; admins bypass; `strict` is off ([rulesets](../../../.github/rulesets/README.md), [#6](https://github.com/beloso/workflows/issues/6)).
- Merge method: squash for single-change PRs (the PR title becomes the commit), merge commit for `impl/*` integration PRs so each slice stays one commit ([#16](https://github.com/beloso/workflows/issues/16), addendum). The original #16 text said "squash only"; the addendum supersedes it.
- `self-test.yml` runs on PR, push to `main` and dispatch. Action cases call the action by local path against `tests/fixtures/` on every PR. Wrapper-workflow cases (`uses: ./.github/workflows/<name>.yml`) run only when `github.event_name != 'pull_request'`, because wrappers call their action at `@main` and a PR cannot change it ([#8](https://github.com/beloso/workflows/issues/8), addendum).
- Every new behaviour gets one passing and one must-fail fixture ([AGENTS.md](../../../AGENTS.md), [#16](https://github.com/beloso/workflows/issues/16)). Fixtures live in `tests/fixtures/<name>/<case>/`, named `pass-<what>` or `fail-<what>` ([fixtures README](../../../tests/fixtures/README.md)).
- A must-fail case sets `continue-on-error: true` on the case step and a following step asserts `steps.<id>.outcome == 'failure'` (`outcome`, not `conclusion`, which is always success there) ([self-test.yml](../../../.github/workflows/self-test.yml)).
- The final job `self-test` has `if: always()`, lists every case in `needs`, and passes only when every result is `success` or `skipped`; its name never changes because it is a required check ([self-test.yml](../../../.github/workflows/self-test.yml)).
- Post-merge runs on `main` are never cancelled; PR runs are (`cancel-in-progress` only for `pull_request`) ([#8](https://github.com/beloso/workflows/issues/8), addendum; [self-test.yml](../../../.github/workflows/self-test.yml)).
- Script tests are `tests/<name>.test.sh`, standalone, run by `bash tests/run.sh` (the `scripts` case) ([tests/run.sh](../../../tests/run.sh)).

## Decisions

- [#16 Contributor rules](https://github.com/beloso/workflows/issues/16): AGENTS.md, commits, PR template, labels, slicing.
- [#8](https://github.com/beloso/workflows/issues/8) addendum: testing model. [#6](https://github.com/beloso/workflows/issues/6): rulesets.

## In the code

- [`.github/workflows/`](../../../.github/workflows/) (own: lint, pr-title, self-test, secrets, wiki, release), [`tests/`](../../../tests/run.sh), [`.github/rulesets/`](../../../.github/rulesets/README.md), [PR template](../../../.github/pull_request_template.md).

## Related

- [commands](../commands.md#add-a-self-test-case), [gotchas](../gotchas.md), [release](release.md).
