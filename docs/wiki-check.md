# wiki-check

Reusable workflow and composite action that run deterministic checks on a project's `docs/wiki/` ([#9](https://github.com/beloso/workflows/issues/9)): relative links resolve, every `openspec/specs/<cap>/` has `docs/wiki/capabilities/<cap>.md`, the wiki home page is at most 200 lines, and (with a base ref) specs or ADRs did not change without the wiki. A repo with no `docs/wiki/` and no specs passes without checking anything.

- Workflow: `beloso/workflows/.github/workflows/wiki-check.yml@v1` (checks out, then calls the action).
- Action: `beloso/workflows/.github/actions/wiki-check@v1` (for callers that run their own checkout).

## Inputs

Both forms take the same inputs.

| Input | Default | Meaning |
| --- | --- | --- |
| `base` | empty | Git ref to diff against for the drift check. Empty means `origin/<base branch>` on `pull_request` events and no drift check on other events. |
| `path` | `.` | Repository root to check, relative to the workspace. |

No secrets, no outputs. The workflow's job is named `wiki-check`.

## Permissions

`contents: read`. The workflow sets it on its job; the caller sets it at the top of its own workflow ([#14](https://github.com/beloso/workflows/issues/14)).

## Requirements

- The checkout must have full history (`fetch-depth: 0`) so the base ref exists. The workflow does this itself; with the action, do it in your own checkout step. Without it the drift check cannot find the base ref and fails.
- Use `persist-credentials: false` on the checkout; nothing here needs the token.
- Trigger on `pull_request`, never `pull_request_target`.

## Caller snippet (workflow)

```yaml
name: wiki-check

on:
  pull_request:
    paths:
      - "docs/wiki/**"
      - "openspec/specs/**"
      - "docs/adr/**"

permissions:
  contents: read

jobs:
  wiki-check:
    uses: beloso/workflows/.github/workflows/wiki-check.yml@v1
```

## Caller snippet (action)

```yaml
jobs:
  wiki-check:
    runs-on: ubuntu-latest
    permissions:
      contents: read
    steps:
      - uses: actions/checkout@<sha> # vX.Y.Z
        with:
          fetch-depth: 0
          persist-credentials: false
      - uses: beloso/workflows/.github/actions/wiki-check@v1
```

Local run: `bash .github/actions/wiki-check/wiki-check.sh [--base <ref>] [<repo-root>]`.

## Breaking-change notes

The job and check name `wiki-check` is part of the API: consumers may require it in rulesets, so renaming it is a breaking change (new major). So are removing or renaming an input, or widening `permissions`. Otherwise: none yet.
