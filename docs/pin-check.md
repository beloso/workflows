# pin-check

Composite action that fails when a third-party `uses:` is not pinned to a full 40-char commit SHA ([#16](https://github.com/beloso/workflows/issues/16)).

## Inputs

| Input | Default | Meaning |
| --- | --- | --- |
| `path` | `.github` | Directory scanned for `workflows/*.yml\|yaml` and every `action.yml\|yaml`. |
| `self-repo` | `beloso/workflows` | `owner/repo` whose own refs are exempt (see below). |

No secrets, no outputs. Permissions: `contents: read` (the caller checks out first).

## Rules

- Allowed: local `./...`; `docker://...@sha256:<64 hex>`; `owner/repo[/path]@<40 hex>` for actions and reusable workflows.
- Everything else fails, naming `file:line`. Quotes, `- uses:` list items and trailing `# vX` comments are handled; `uses:` text inside `run:` scripts is ignored (only lines starting with `uses:` or `- uses:` count).
- Refs to `self-repo` are allowed at any ref: this repo's workflows call its own actions as `beloso/workflows/.github/actions/<name>@main` until the release job rewrites them to `@vX.Y.Z` (decision [#8](https://github.com/beloso/workflows/issues/8)). Forks or other owners set `self-repo` to their own name.

## Caller snippet

```yaml
permissions:
  contents: read
jobs:
  pins:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@<sha> # vX.Y.Z
        with:
          persist-credentials: false
      - uses: beloso/workflows/.github/actions/pin-check@v1
```

Local run: `bash .github/actions/pin-check/pin-check.sh [dir...]`.

## Breaking-change notes

None yet.
