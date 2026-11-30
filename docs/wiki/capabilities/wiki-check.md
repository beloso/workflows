# wiki-check

Deterministic checks on a project's `docs/wiki/`, as a composite action and a reusable workflow. The `wiki-keeper` runs the same script locally before committing. This repo is the single source of the script ([#9](https://github.com/beloso/workflows/issues/9)).

## Behaviour

- Every relative link in `docs/wiki/**/*.md` must resolve to a file or directory; `http(s)`, `mailto` and `#anchor` links are skipped ([script](../../../.github/actions/wiki-check/wiki-check.sh)).
- Every `openspec/specs/<cap>/` needs `docs/wiki/capabilities/<cap>.md` ([docs](../../wiki-check.md)).
- `docs/wiki/README.md` is missing or over 200 lines: fail ([script](../../../.github/actions/wiki-check/wiki-check.sh)).
- With a base ref, a change under `openspec/specs/` or `docs/adr/` without any change under `docs/wiki/` fails ([docs](../../wiki-check.md)).
- A repo with no `docs/wiki/` and no specs passes without checking anything; specs but no wiki fails ([script](../../../.github/actions/wiki-check/wiki-check.sh)).
- `base` empty means `origin/<base branch>` on `pull_request` and no drift check on other events; the checkout needs `fetch-depth: 0` or the drift check cannot find the base ([docs](../../wiki-check.md)).
- Permissions `contents: read`; use `persist-credentials: false`; trigger on `pull_request`, never `pull_request_target` ([docs](../../wiki-check.md), [#14](https://github.com/beloso/workflows/issues/14)).
- The job and check name `wiki-check` is API: renaming it, removing or renaming an input, or widening permissions is a breaking change ([docs](../../wiki-check.md)).

## Decisions

- [#9 Single source of wiki-check.sh](https://github.com/beloso/workflows/issues/9): script lives here beside its fixtures; the wiki-keeper runs a cached `@v1` copy; contract changes land here first (a rule that breaks existing wikis is a v2); `skills` becomes a `uses:` caller.
- [#8 How coupled scripts reach the runner](https://github.com/beloso/workflows/issues/8): action with the script beside it; the workflow wraps it.

## In the code

- Action and script: [`.github/actions/wiki-check/`](../../../.github/actions/wiki-check/); workflow: [`wiki-check.yml`](../../../.github/workflows/wiki-check.yml) (checks out with full history, calls the action at `@main` until release).
- Tests: [`tests/wiki-check.test.sh`](../../../tests/wiki-check.test.sh), fixtures in [`tests/fixtures/wiki-check/`](../../../tests/fixtures/wiki-check/) (`valid`, `broken-link`), built into git repos by [`tests/lib/fixture-repo.sh`](../../../tests/lib/fixture-repo.sh).
- This repo's own wiki is guarded by [`wiki.yml`](../../../.github/workflows/wiki.yml), which uses the action by local path.
- Docs: [docs/wiki-check.md](../../wiki-check.md).

## Related

- [repo-ci](repo-ci.md): the self-test cases (`wiki-check-pass`, `wiki-check-fail-broken-link`, `wiki-check-wrapper`).
- Consumer: `beloso/skills` slices [#21](https://github.com/beloso/skills/issues/21), [#22](https://github.com/beloso/skills/issues/22).
