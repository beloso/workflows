# actions-lint

Lints GitHub Actions workflows with `actionlint` (v1.7.12, sha256-verified for the runner arch), then runs [pin-check](pin-check.md). Ships as a composite action and as a reusable workflow wrapping it ([#8](https://github.com/beloso/workflows/issues/8), [#15](https://github.com/beloso/workflows/issues/15)).

## Inputs

Same for the action (`.github/actions/actions-lint`) and the workflow (`.github/workflows/actions-lint.yml`, `workflow_call`).

| Input | Default | Meaning |
| --- | --- | --- |
| `path` | `.` | Repository root to lint. Workflows are read from `<path>/.github/workflows`, pins from `<path>/.github`. A tree without them is skipped. |
| `self-repo` | `beloso/workflows` | `owner/repo` whose own refs pin-check exempts. Forks and other owners set their own name. |

No secrets, no outputs. Permissions: `contents: read` (the workflow's job declares it and checks out with `persist-credentials: false`; with the action you check out first).

The action runs pin-check by path (`$GITHUB_ACTION_PATH/../pin-check/pin-check.sh`), not by `uses:`: a composite cannot reliably `uses:` a sibling by local path for remote callers, and the path is the same repo at the same ref as the action. Hence `actions-lint` and `pin-check` always move together.

## Caller snippet

Workflow:

```yaml
permissions:
  contents: read
jobs:
  actionlint:
    uses: beloso/workflows/.github/workflows/actions-lint.yml@v1
```

Or the action, in your own job:

```yaml
    steps:
      - uses: actions/checkout@<sha> # vX.Y.Z
        with:
          persist-credentials: false
      - uses: beloso/workflows/.github/actions/actions-lint@v1
```

The workflow's job is named `actionlint`; when the caller job has the same name the check reports as `actionlint / actionlint`, so a required check must match that (a caller with a job `actionlint` that `uses:` the workflow gets `actionlint / actionlint`).

## Breaking-change notes

- The check name is part of the interface: renaming the `actionlint` job breaks branch protection in callers and needs a new major.
- Bumping the actionlint version can add findings: that ships as a minor only when it adds none on this repo's own tree, otherwise as a major.
