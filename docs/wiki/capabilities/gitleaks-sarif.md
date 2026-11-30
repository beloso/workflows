# gitleaks-sarif

Reusable workflow that scans with the gitleaks action and uploads the findings to code scanning (SARIF), for callers that want it.

## Behaviour

- It is its own workflow because GitHub checks the permissions of every job in a called workflow at startup, even skipped ones; a `security-events: write` job inside `gitleaks.yml` made callers granting only `contents: read` fail with `startup_failure` ([#14](https://github.com/beloso/workflows/issues/14), addendum).
- Rule for the catalogue: a reusable workflow never contains a job that needs more permissions than its documented caller grant ([#14](https://github.com/beloso/workflows/issues/14), addendum; [AGENTS.md](../../../AGENTS.md)).
- One job, `sarif`, with `contents: read`, `security-events: write`, `actions: read`; the caller must grant all three ([docs](../../gitleaks.md#sarif-upload-gitleaks-sarifyml)).
- Inputs `scope`, `config-path`, `baseline-path`, same meaning as [gitleaks](gitleaks.md); no secrets, no outputs; upload category `gitleaks` ([docs](../../gitleaks.md#sarif-upload-gitleaks-sarifyml)).
- The scan step is `continue-on-error`, so leaks do not fail this workflow (`gitleaks.yml` is the pass/fail check) and findings upload regardless ([workflow](../../../.github/workflows/gitleaks-sarif.yml)).
- Fork PRs have a read-only token, so call it on `push` and `schedule` only ([docs](../../gitleaks.md#sarif-upload-gitleaks-sarifyml)).
- Job name `sarif` is API ([docs](../../gitleaks.md)).

## Decisions

- [#14 Permissions and secrets](https://github.com/beloso/workflows/issues/14): addendum moved SARIF out of `gitleaks.yml` and removed its `sarif-upload` input.
- [#10 gitleaks research](https://github.com/beloso/workflows/issues/10): code scanning on private repos needs Code Security, hence opt-in.

## In the code

- [`gitleaks-sarif.yml`](../../../.github/workflows/gitleaks-sarif.yml) (uploads with `github/codeql-action/upload-sarif`, pinned by SHA); action [`gitleaks`](../../../.github/actions/gitleaks/).
- Self-test: case `gitleaks-sarif-wrapper`, after merge only ([repo-ci](repo-ci.md)).

## Related

- [gitleaks](gitleaks.md).
