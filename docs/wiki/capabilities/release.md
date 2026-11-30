# release

How a version is cut: locally by the owner, then a tag-triggered workflow creates the GitHub Release.

## Behaviour

- Releases are cut locally with `scripts/release.sh X.Y.Z` (no leading `v`), because `GITHUB_TOKEN` cannot push a commit that changes `.github/workflows/` and a GitHub App token would add an App and a secret ([#8](https://github.com/beloso/workflows/issues/8), addendum; [README](../../../README.md#releasing)).
- Run from a clean checkout of `main` equal to `origin/main`; `--dry-run` prints the diff, a notes preview and the push commands and changes nothing ([script](../../../scripts/release.sh)).
- The breaking guard refuses a version that is not strict `X.Y.Z`, is not greater than the last tag, or is a minor/patch bump while a PR labelled `breaking` merged since the last tag; the first release accepts any valid version ([#15](https://github.com/beloso/workflows/issues/15), [guard](../../../.github/scripts/release/breaking-guard.sh)).
- The script rewrites every `uses: beloso/workflows/.github/actions/<name>@...` in `.github/workflows/*.yml` to `@vX.Y.Z`, then fails if any such ref is left stale ([#8](https://github.com/beloso/workflows/issues/8), [rewrite](../../../.github/scripts/release/rewrite-refs.sh), [assert](../../../.github/scripts/release/assert-refs.sh)).
- The commit is made on a detached HEAD and tagged `vX.Y.Z`; the major tag `vX` is force-moved to it; both are pushed atomically; `main` keeps `@main` refs and never gets the release commit ([#8](https://github.com/beloso/workflows/issues/8), [script](../../../scripts/release.sh)).
- It fails if the tag exists locally or on origin; release tags are never updated ([script](../../../scripts/release.sh)).
- Pushing `v*.*.*` triggers `release.yml`, the only job with `contents: write`: it creates the Release with generated notes, and succeeds without doing anything if the Release exists ([workflow](../../../.github/workflows/release.yml)).
- Notes group PRs by label (Breaking, Features, Fixes, Other); `docs`, `ci`, `chore`, `refactor`, `test` are excluded ([#16](https://github.com/beloso/workflows/issues/16), addendum 2; [release.yml](../../../.github/release.yml)). There is no CHANGELOG ([#15](https://github.com/beloso/workflows/issues/15)).
- A `breaking` PR forces a new major ([#15](https://github.com/beloso/workflows/issues/15), [#2](https://github.com/beloso/workflows/issues/2)). Consumers use the moving `@v1`; `@vX.Y.Z` is immutable ([README](../../../README.md)).
- Tag protection: `v*.*.*` immutable with no bypass; major tags created, moved and deleted only by repo admins; the GitHub Actions bypass added in #8's addendum was removed ([#6](https://github.com/beloso/workflows/issues/6), addendum 2; [rulesets](../../../.github/rulesets/README.md)).
- Changing the release process needs asking first ([AGENTS.md](../../../AGENTS.md)).

## Decisions

- [#8](https://github.com/beloso/workflows/issues/8) (addendum): local release, tag-triggered Release workflow, wrapper-case timing.
- [#6](https://github.com/beloso/workflows/issues/6) (addendums 1 and 2): tag rulesets; admin-only major tags.
- [#15](https://github.com/beloso/workflows/issues/15), [#16](https://github.com/beloso/workflows/issues/16): notes and labels.

## In the code

- [`scripts/release.sh`](../../../scripts/release.sh), [`.github/scripts/release/`](../../../.github/scripts/release/), [`release.yml`](../../../.github/workflows/release.yml), [`.github/release.yml`](../../../.github/release.yml), [`release-tags.json`](../../../.github/rulesets/release-tags.json), [`major-tags.json`](../../../.github/rulesets/major-tags.json).
- Tests: [`tests/release.test.sh`](../../../tests/release.test.sh).
- TODO: no `v*` tag exists yet, so every `@v1` in docs is forward-looking until slice [#31](https://github.com/beloso/workflows/issues/31) cuts v1.0.0.

## Related

- [repo-ci](repo-ci.md): `pr-title` enforces the labels the guard and the notes depend on; [commands](../commands.md#release).
