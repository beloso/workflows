#!/usr/bin/env bash
# Tests for .github/actions/gitleaks/gitleaks.sh over generated fixture repos.
# Needs a gitleaks binary: GITLEAKS_TEST_BIN (test-only), else the one on PATH.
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

have_bin=0
[ -x "$bin" ] && have_bin=1
[ "$have_bin" = 1 ] || echo "  note: no gitleaks binary (set GITLEAKS_TEST_BIN): scan cases skipped; CI runs them"

read -r cb ch < <(bash "$make" "$work/clean" clean)
read -r lb lh < <(bash "$make" "$work/leak" leak)
export GITLEAKS_TEST_BIN="$bin"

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
