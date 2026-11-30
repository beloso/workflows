# Rulesets

Source of truth for this repo's rulesets. Import each in **Settings → Rules → Rulesets → New ruleset → Import a ruleset**; after changing one in the UI, export it back here.

| File | Protects |
|---|---|
| `main.json` | Default branch: no deletion or force push; changes through a PR. Repo admins bypass. |
| `release-tags.json` | `v*.*.*` tags are immutable: no update or deletion, no bypass. |
| `major-tags.json` | Major tags (`v1`, `v2`, …) are created, moved and deleted only by repo admins. |

When the `self-test` workflow exists, add it to `main.json` as a required status check.

Decided in "Visibility of beloso/workflows" (beloso/workflows#6).
