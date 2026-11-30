# actions-lint (with pin-check)

Lints a repo's workflows with `actionlint`, then runs `pin-check`, which fails on third-party `uses:` not pinned to a full commit SHA. `pin-check` is also a standalone action.

## Behaviour

- actionlint is v1.7.12, installed with a sha256 check for the runner arch ([docs](../../actions-lint.md), [installer](../../../.github/actions/actions-lint/install-actionlint.sh)).
- Workflow files are passed to actionlint explicitly; a tree with no `.github/workflows` skips actionlint instead of failing ([script](../../../.github/actions/actions-lint/actions-lint.sh)).
- pin-check runs by path (`$GITHUB_ACTION_PATH/../pin-check/pin-check.sh`), not `uses:`, so `actions-lint` and `pin-check` always move together ([docs](../../actions-lint.md)).
- Inputs `path` (default `.`) and `self-repo` (default `beloso/workflows`); no secrets, no outputs; permissions `contents: read` ([docs](../../actions-lint.md)).
- pin-check allows local `./...`, `docker://...@sha256:<64 hex>` and `owner/repo[/path]@<40 hex>`; everything else fails with `file:line` ([docs](../../pin-check.md)).
- Text inside block scalars (`run: |`) is ignored; a `uses:` whose value is a block scalar or on the next line fails with a clear message; flow-style `{uses: ...}` and trailing comments are handled ([docs](../../pin-check.md)).
- Refs to `self-repo` are allowed at any ref, because internal refs stay `@main` until the release rewrites them ([docs](../../pin-check.md), [#8](https://github.com/beloso/workflows/issues/8)). Forks set `self-repo` to their own name.
- The workflow's job is named `actionlint` and the name is API: renaming it breaks callers' branch protection and needs a new major ([docs](../../actions-lint.md)).
- An actionlint bump ships as a minor only if it adds no findings on this repo's tree, else a major ([docs](../../actions-lint.md)).
- Repo rule: third-party actions are pinned by full SHA with a version comment, never tag or branch ([AGENTS.md](../../../AGENTS.md), [#16](https://github.com/beloso/workflows/issues/16)).

## Decisions

- [#8 How coupled scripts reach the runner](https://github.com/beloso/workflows/issues/8): composite action plus thin workflow.
- [#15 Documentation shape](https://github.com/beloso/workflows/issues/15): one `docs/<name>.md` per entry.
- [#16 Contributor rules](https://github.com/beloso/workflows/issues/16): pinning by SHA, `actionlint` as a gate.

## In the code

- [`.github/actions/actions-lint/`](../../../.github/actions/actions-lint/), [`.github/actions/pin-check/`](../../../.github/actions/pin-check/), workflow [`actions-lint.yml`](../../../.github/workflows/actions-lint.yml).
- Tests: [`tests/pin-check.test.sh`](../../../tests/pin-check.test.sh); fixtures [`tests/fixtures/pin-check/`](../../../tests/fixtures/pin-check/) and [`tests/fixtures/actions-lint/`](../../../tests/fixtures/actions-lint/).
- Docs: [actions-lint](../../actions-lint.md), [pin-check](../../pin-check.md).

## Related

- [repo-ci](repo-ci.md): `lint.yml` runs this action on every PR (required check `actionlint`).
