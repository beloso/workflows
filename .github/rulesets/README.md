# Rulesets

Source of truth for this repo's rulesets. Import each in **Settings → Rules → Rulesets → New ruleset → Import a ruleset**; after changing one in the UI, export it back here.

| File | Protects |
|---|---|
| `main.json` | Default branch: no deletion or force push; changes through a PR (squash or merge commit only) with the required checks green. Repo admins bypass. |
| `release-tags.json` | `v*.*.*` tags are immutable: no update or deletion, no bypass. |
| `major-tags.json` | Major tags (`v1`, `v2`, …) are created, moved and deleted only by repo admins (the owner's `scripts/release.sh` moves them). |

## `main.json` details

- **Required status checks:** `actionlint` (`lint.yml`), `pr-title` (`pr-title.yml`) and `self-test` (`self-test.yml`, the aggregate job). A red or missing check blocks the merge. `strict_required_status_checks_policy` is `false`, so a PR need not be up to date with `main`. Each check is pinned to `integration_id` 15368 (GitHub Actions), so only Actions can report it. Keep these job names stable; renaming a job breaks the rule.
- **Merge methods:** `squash` and `merge` only, no rebase. Squash for single-change PRs, merge commit for integration PRs (`impl/*`), per `AGENTS.md`.
- **Applying changes:** the owner re-imports the JSON by hand (edit the existing ruleset, or delete and import again); automation cannot write rulesets.

## `major-tags.json` details

- **Bypass actors:** the repo admin role only. The owner moves `vN` from a local checkout with `scripts/release.sh`; the `release` workflow only creates the GitHub Release and never touches tags ([#6](https://github.com/beloso/workflows/issues/6), addendum 2, which supersedes the earlier GitHub Actions bypass).
- `v*.*.*` tags stay immutable (`release-tags.json` has no bypass).
- After importing the new JSON, remove the GitHub Actions app from the live ruleset's bypass list if it is still there.

Decided in "Visibility of beloso/workflows" (beloso/workflows#6).
