# workflows: project wiki

`beloso/workflows` is a public, MIT repo of reusable GitHub Actions workflows and composite actions, called by other repos with `uses: beloso/workflows/...@v1` ([brief #1](https://github.com/beloso/workflows/issues/1), [#6](https://github.com/beloso/workflows/issues/6)). It holds no secrets: callers pass them. The public API is each workflow's file name, inputs, secrets, outputs, job/check names and the tag ([map #2](https://github.com/beloso/workflows/issues/2)).

Read this page whole, then the pages your task touches. The wiki summarises; the sources (decision tickets and their addenda, [AGENTS.md](../../AGENTS.md), [README](../../README.md), [docs/](../)) decide. Contract: skills repo `sdd/WIKI.md`. Only the `wiki-keeper` edits this wiki. This repo has no OpenSpec, ADRs or GLOSSARY: the decision tickets are the ADR equivalent.

## Pages

- [map.md](map.md): where things live.
- [commands.md](commands.md): local gates, releasing, adding a self-test case.
- [gotchas.md](gotchas.md): non-obvious facts that cost time.

### Capabilities

- [wiki-check](capabilities/wiki-check.md): checks a project's `docs/wiki/` (links, coverage, home size, drift).
- [actions-lint](capabilities/actions-lint.md): `actionlint` then `pin-check` (SHA pinning).
- [gitleaks](capabilities/gitleaks.md): secret scan of a range or the full history, redacted.
- [gitleaks-sarif](capabilities/gitleaks-sarif.md): upload gitleaks findings to code scanning, in its own workflow.
- [release](capabilities/release.md): local release script, tag workflow, release notes, tag rulesets.
- [repo-ci](capabilities/repo-ci.md): this repo's own lint, pr-title, self-test and secrets workflows, and the self-test conventions.

## Decisions (tickets)

- [#6 Visibility](https://github.com/beloso/workflows/issues/6): public, MIT, rulesets as code.
- [#8 How coupled scripts reach the runner](https://github.com/beloso/workflows/issues/8): composite actions with the script beside them; local releases; wrapper tests after merge.
- [#9 Single source of wiki-check.sh](https://github.com/beloso/workflows/issues/9): the script lives here.
- [#10 gitleaks in a reusable workflow](https://github.com/beloso/workflows/issues/10) and [#11 gitleaks contract](https://github.com/beloso/workflows/issues/11): upstream CLI, sha256-pinned.
- [#14 Permissions and secrets](https://github.com/beloso/workflows/issues/14): least privilege, no `secrets: inherit`, SARIF in its own workflow.
- [#15 Documentation shape](https://github.com/beloso/workflows/issues/15): README catalogue, `docs/<name>.md`, no changelog.
- [#16 Contributor rules](https://github.com/beloso/workflows/issues/16): AGENTS.md, commits, PRs, slicing.

## Shipped

None yet: the one brief, #1, is still open.

## In progress

- [Brief #1: Shared workflows](https://github.com/beloso/workflows/issues/1), merging through the integration PR [#32](https://github.com/beloso/workflows/pull/32) (`impl/shared-workflows` into `main`). The `frontier.sh` listing at bootstrap shows 0 of 17 slices closed; #17 is claimed and the rest are blocked on the GitHub side, although most of their code is already on the integration branch. Slices from the brief:
  - [#17](https://github.com/beloso/workflows/issues/17) AGENTS.md, CLAUDE.md, PR template; [#18](https://github.com/beloso/workflows/issues/18) release-note categories and labels; [#19](https://github.com/beloso/workflows/issues/19) lint workflow; [#20](https://github.com/beloso/workflows/issues/20) PR-title check; [#21](https://github.com/beloso/workflows/issues/21) self-test skeleton and catalogue README; [#22](https://github.com/beloso/workflows/issues/22) required checks and merge methods.
  - [#23](https://github.com/beloso/workflows/issues/23)/[#24](https://github.com/beloso/workflows/issues/24) wiki-check action and workflow; [#25](https://github.com/beloso/workflows/issues/25)/[#26](https://github.com/beloso/workflows/issues/26) pin-check and actions-lint; [#27](https://github.com/beloso/workflows/issues/27)/[#28](https://github.com/beloso/workflows/issues/28)/[#29](https://github.com/beloso/workflows/issues/29) gitleaks action, scope and config inputs, workflow.
  - [#30](https://github.com/beloso/workflows/issues/30) release workflow; [#31](https://github.com/beloso/workflows/issues/31) release v1.0.0 (no `v*` tag exists yet, so `@v1` refs in docs do not resolve until it is cut).
  - Two consumer slices in `beloso/skills`: [#21](https://github.com/beloso/skills/issues/21) call the shared wiki-check workflow, [#22](https://github.com/beloso/skills/issues/22) wiki-keeper runs wiki-check from here ([#9](https://github.com/beloso/workflows/issues/9)).
  - Later (fog, not slices): automatic notice of new gitleaks releases; revisit `uses: $/...` and `job.workflow_sha` ([map #2](https://github.com/beloso/workflows/issues/2)); sharing the AGENTS/commit/PR pattern with other repos.
