#!/usr/bin/env bash
# Tests for .github/actions/gitleaks/gitleaks.sh over generated fixture repos.
# Needs a gitleaks binary: GITLEAKS_TEST_BIN (test-only), else the one on PATH.
# Each run_main/run_env call sets its inputs inside a subshell on purpose.
# shellcheck disable=SC2030,SC2031
set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
script="$root/.github/actions/gitleaks/gitleaks.sh"
make="$root/tests/fixtures/gitleaks/make-repo.sh"
bin="${GITLEAKS_TEST_BIN:-$(command -v gitleaks || true)}"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
fail=0
check() { # check <name> <expected-rc> <actual-rc>
  if [ "$2" = "$3" ]; then echo "  ok   $1"; else echo "  FAIL $1 (expected rc $2, got $3)"; fail=1; fi
}

# run_main <repo> <base> <head> [function overrides code]: runs main in a subshell
run_main() {
  (
    # shellcheck source=/dev/null
    source "$script"
    export GITLEAKS_REPO_PATH="$1" GITLEAKS_BASE="$2" GITLEAKS_HEAD="$3"
    export GITHUB_STEP_SUMMARY="$work/summary.md"
    eval "${4:-:}"
    main
  ) >"$work/out.log" 2>&1
}

# run_env <repo> <VAR=value>...: runs main with only those inputs set (scope, event, config...)
run_env() {
  local repo="$1"; shift
  (
    # shellcheck source=/dev/null
    source "$script"
    unset GITLEAKS_BASE GITLEAKS_HEAD GITLEAKS_SCOPE GITLEAKS_EVENT_NAME GITLEAKS_PR_BASE \
      GITLEAKS_PR_HEAD GITLEAKS_PUSH_BEFORE GITLEAKS_PUSH_AFTER GITLEAKS_CONFIG_PATH GITLEAKS_BASELINE_PATH GITLEAKS_REPORT_PATH GITLEAKS_REPORT_FORMAT
    export GITLEAKS_REPO_PATH="$repo" GITHUB_STEP_SUMMARY="$work/summary.md"
    for kv in "$@"; do export "${kv?}"; done
    main
  ) >"$work/out.log" 2>&1
}

have_bin=0
[ -x "$bin" ] && have_bin=1
if [ "$have_bin" != 1 ]; then
  if [ "${CI:-}" = true ]; then
    echo "  FAIL no gitleaks binary in CI (set GITLEAKS_TEST_BIN): the scan cases must not be skipped"
    exit 1
  fi
  echo "  note: no gitleaks binary (set GITLEAKS_TEST_BIN): scan cases skipped locally; CI fails instead"
fi

read -r cb ch < <(bash "$make" "$work/clean" clean)
read -r lb lh < <(bash "$make" "$work/leak" leak)
export GITLEAKS_TEST_BIN="$bin"

# Shallow checkout: a scan error in every scope mode, with or without a binary.
read -r sb sh < <(bash "$make" "$work/deep" history)
git clone -q --depth 1 "file://$work/deep" "$work/shallow"
: >"$work/summary.md"
run_env "$work/shallow" GITLEAKS_SCOPE=full; check "shallow checkout, scope full, is a scan error" 2 $?
grep -q "fetch-depth: 0" "$work/summary.md" || { echo "  FAIL shallow summary lacks the fix"; fail=1; }
run_env "$work/shallow" "GITLEAKS_BASE=$sb" "GITLEAKS_HEAD=$sh"; check "shallow checkout, range, is a scan error" 2 $?
run_env "$work/shallow" GITLEAKS_EVENT_NAME=schedule; check "shallow checkout, auto, is a scan error" 2 $?

if [ "$have_bin" = 1 ]; then
: >"$work/summary.md"
run_main "$work/clean" "$cb" "$ch"; check "clean range passes" 0 $?
grep -q "no leaks found" "$work/summary.md" || { echo "  FAIL clean summary"; fail=1; }

: >"$work/summary.md"
run_main "$work/leak" "$lb" "$lh"; check "leak range fails" 1 $?
if ! grep -q "leaks found" "$work/summary.md" || grep -q "scan error" "$work/summary.md"; then echo "  FAIL leak summary"; fail=1; fi
if grep -q "QYLPMN5HHHFPZAM2" "$work/out.log" "$work/summary.md"; then echo "  FAIL secret value printed"; fail=1; else echo "  ok   secret value not printed"; fi

: >"$work/summary.md"
run_main "$work/leak" "0000000000000000000000000000000000000000" "$lh"; check "bad base is a scan error" 2 $?
grep -q "scan error" "$work/summary.md" || { echo "  FAIL error summary"; fail=1; }

# Scope: a leak buried in an old commit, with a clean range on top.
read -r hb hh < <(bash "$make" "$work/hist" history)
zero="0000000000000000000000000000000000000000"
: >"$work/summary.md"
run_env "$work/hist" "GITLEAKS_BASE=$hb" "GITLEAKS_HEAD=$hh"; check "range ignores the old leak" 0 $?
run_env "$work/hist" "GITLEAKS_BASE=$hb" "GITLEAKS_HEAD=$hh" GITLEAKS_SCOPE=full; check "scope full finds the old leak" 1 $?
run_env "$work/hist" GITLEAKS_EVENT_NAME=schedule; check "auto + schedule scans everything" 1 $?
run_env "$work/hist" GITLEAKS_EVENT_NAME=workflow_dispatch; check "auto + dispatch scans everything" 1 $?
run_env "$work/hist" GITLEAKS_EVENT_NAME=pull_request "GITLEAKS_PR_BASE=$hb" "GITLEAKS_PR_HEAD=$hh"; check "auto + PR scans base..head" 0 $?
run_env "$work/hist" GITLEAKS_EVENT_NAME=push "GITLEAKS_PUSH_BEFORE=$hb" "GITLEAKS_PUSH_AFTER=$hh"; check "auto + push scans before..after" 0 $?
: >"$work/summary.md"
run_env "$work/hist" GITLEAKS_EVENT_NAME=push "GITLEAKS_PUSH_BEFORE=$zero" "GITLEAKS_PUSH_AFTER=$hh"; check "push of a new branch falls back to full" 1 $?
grep -q "new branch" "$work/summary.md" || { echo "  FAIL new-branch fallback not announced"; fail=1; }
run_env "$work/hist" GITLEAKS_SCOPE=range GITLEAKS_EVENT_NAME=schedule; check "range without a range is a scan error" 2 $?
: >"$work/summary.md"
gone="1111111111111111111111111111111111111111"
run_env "$work/hist" GITLEAKS_EVENT_NAME=push "GITLEAKS_PUSH_BEFORE=$gone" "GITLEAKS_PUSH_AFTER=$hh"; check "force push (before not in repo) falls back to full" 1 $?
grep -q "not in this checkout" "$work/summary.md" || { echo "  FAIL force-push fallback not announced"; fail=1; }
: >"$work/summary.md"
run_env "$work/hist" GITLEAKS_SCOPE=bogus "GITLEAKS_BASE=$hb" "GITLEAKS_HEAD=$hh"; check "unknown scope fails" 2 $?
grep -q "unknown scope 'bogus'" "$work/out.log" "$work/summary.md" || { echo "  FAIL unknown scope message"; fail=1; }
run_env "$work/hist" GITLEAKS_SCOPE=full "GITLEAKS_BASE=$zero" "GITLEAKS_HEAD=$hh"; check "full does not need a valid range" 1 $?

# Config, ignore file and baseline, all aimed at the full-history leak. The allowlist
# regex is assembled here so the secret is never committed.
secret="AKIA""QYLPMN5HHHFP""ZAM2"
printf '[extend]\nuseDefault = true\n[[allowlists]]\nregexes = ["%s"]\n' "$secret" >"$work/allow.toml"
run_env "$work/hist" GITLEAKS_SCOPE=full "GITLEAKS_CONFIG_PATH=$work/allow.toml"; check "config-path allowlist passes" 0 $?
cp "$work/allow.toml" "$work/hist/.gitleaks.toml"
run_env "$work/hist" GITLEAKS_SCOPE=full; check "caller .gitleaks.toml is auto-detected" 0 $?
rm "$work/hist/.gitleaks.toml"
run_env "$work/hist" GITLEAKS_SCOPE=full; check "without it the leak is back" 1 $?
"$bin" git --report-format json --report-path "$work/base.json" --redact --no-banner "$work/hist" >/dev/null 2>&1
run_env "$work/hist" GITLEAKS_SCOPE=full "GITLEAKS_BASELINE_PATH=$work/base.json"; check "baseline with the finding passes" 0 $?
fp="$(grep -o '"Fingerprint": *"[^"]*"' "$work/base.json" | head -1 | cut -d'"' -f4)"
printf '%s\n' "$fp" >"$work/hist/.gitleaksignore"
run_env "$work/hist" GITLEAKS_SCOPE=full; check ".gitleaksignore fingerprint passes" 0 $?
rm "$work/hist/.gitleaksignore"

# Logs show where a leak is (rule, file, commit) but never the value.
run_env "$work/hist" GITLEAKS_SCOPE=full
if grep -q "RuleID: *aws-access-token" "$work/out.log" && grep -q "File: *config.env" "$work/out.log" && grep -q "Commit: *[0-9a-f]\{40\}" "$work/out.log"; then
  echo "  ok   log shows rule, file and commit"
else
  echo "  FAIL log lacks rule/file/commit"; fail=1
fi
! grep -q "$secret" "$work/out.log" || { echo "  FAIL secret value in log"; fail=1; }

# Report: always redacted, written on leaks and on clean runs, json by default, sarif on request.
secret="AKIA""QYLPMN5HHHFP""ZAM2"
run_env "$work/hist" GITLEAKS_SCOPE=full "GITLEAKS_REPORT_PATH=$work/r.json"; check "report run on a leak fails" 1 $?
grep -q '"RuleID"' "$work/r.json" || { echo "  FAIL json report has no finding"; fail=1; }
! grep -rq "$secret" "$work/r.json" || { echo "  FAIL secret value in json report"; fail=1; }
run_env "$work/hist" GITLEAKS_SCOPE=full "GITLEAKS_REPORT_PATH=$work/r.sarif" GITLEAKS_REPORT_FORMAT=sarif; check "sarif report run fails on a leak" 1 $?
grep -q '"version"' "$work/r.sarif" || { echo "  FAIL sarif report malformed"; fail=1; }
! grep -rq "$secret" "$work/r.sarif" || { echo "  FAIL secret value in sarif report"; fail=1; }
run_main "$work/clean" "$cb" "$ch" "GITLEAKS_REPORT_PATH='$work/clean.json'"; check "report run on clean passes" 0 $?
test -s "$work/clean.json" || { echo "  FAIL no report on a clean run"; fail=1; }
fi

# Tamper: no test binary, a fake tarball served by an overridden download_asset, and the
# real expected hash: the checksum check must abort before any scan.
unset GITLEAKS_TEST_BIN
echo "not a real gitleaks" >"$work/fake"
tar -czf "$work/fake.tar.gz" -C "$work" fake
: >"$work/summary.md"
run_main "$work/leak" "$lb" "$lh" "download_asset() { cp '$work/fake.tar.gz' \"\$2\"; }; RUNNER_ARCH_NAME=X64"
check "tampered download aborts" 3 $?
grep -q "checksum mismatch" "$work/out.log" || { echo "  FAIL no mismatch message"; fail=1; }
grep -q "not run" "$work/summary.md" || { echo "  FAIL tamper summary"; fail=1; }

exit "$fail"
