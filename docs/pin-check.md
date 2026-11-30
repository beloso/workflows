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
- Everything else fails, naming `file:line`. Quotes, `- uses:` list items, flow-style `- {uses: x@v4}` (also inside `[...]`) and trailing `# vX` comments are handled.
- Text inside block scalars (`run: |`, `run: >-`, `script: |` ...) is ignored: a `uses:` line there is script text, not a step. Tracking is by indentation, so the first line indented no deeper than the key ends the block.
- Unsupported forms fail with a clear message instead of passing: a `uses:` whose value is a block scalar (`uses: >-` / `uses: |`) or sits on the next line. Write the ref on the same line as `uses:`.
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
