# Test fixtures

Fixtures are the inputs `self-test` feeds to the actions and workflows in this repo.

## Layout

```
tests/fixtures/<name>/<case>/
```

- `<name>` matches the action or workflow under test (`.github/actions/<name>` or `.github/workflows/<name>.yml`).
- `<case>` is one scenario. Name it for the expected result: `pass-<what>` or `fail-<what>`.
- Put everything the case needs inside its directory (sample files, a README line saying what it proves). Keep fixtures small and free of secrets.

Every new behaviour gets at least one passing and one must-fail case ([AGENTS.md](../../AGENTS.md)).

## How cases run

- Script tests: `tests/<name>.test.sh`, standalone, run by `bash tests/run.sh` (the `scripts` job). They may read fixtures from here.
- Action cases: jobs in `.github/workflows/self-test.yml` that call the action by local path (`./.github/actions/<name>`) with a fixture as input. See the pattern documented in that file.
- Must-fail cases: the case step uses `continue-on-error: true`, and an assert step fails unless that step's outcome was `failure`.
