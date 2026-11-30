#!/usr/bin/env bash
# Tests for .github/actions/pin-check/pin-check.sh through its CLI, using fixtures.
set -uo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
script="$root/.github/actions/pin-check/pin-check.sh"
fx="$root/tests/fixtures/pin-check"
fails=0

nonzero() { if [ "$1" -ne 0 ]; then echo 0; else echo 1; fi; } # 0 when rc was non-zero

check() { # name, condition result (0 = ok)
  if [ "$2" -eq 0 ]; then echo "  ok   $1"; else echo "  FAIL $1"; fails=$((fails + 1)); fi
}

out="$(bash "$script" "$fx/pinned" 2>&1)"; rc=$?
check "pinned fixture passes" "$rc"
[ -z "$out" ] || echo "$out"

out="$(bash "$script" "$fx/local" 2>&1)"; rc=$?
check "local refs and run text are ignored" "$rc"

out="$(bash "$script" "$fx/unpinned" 2>&1)"; rc=$?
check "unpinned fixture fails" "$(nonzero "$rc")"
for want in \
  "workflows/ci.yml:7:" "workflows/ci.yml:9:" "workflows/ci.yml:11:" \
  "actions/y/action.yml:6:" "actions/y/action.yml:7:" "actions/y/action.yml:8:"; do
  case "$out" in *"$want"*) r=0 ;; *) r=1 ;; esac
  check "failure names $want" "$r"
done
case "$out" in *"ci.yml:8:"*) r=1 ;; *) r=0 ;; esac
check "pinned line 8 not reported" "$r"

out="$(SELF_REPO=other/repo bash "$script" "$fx/pinned" 2>&1)"; rc=$?
check "self-repo override makes beloso/workflows@main fail" "$(nonzero "$rc")"

out="$(bash "$script" "$fx/does-not-exist" 2>&1)"; rc=$?
check "missing dir is an error" "$(nonzero "$rc")"

# Default dir is .github/: the real tree must pass.
out="$(cd "$root" && bash "$script" 2>&1)"; rc=$?
check "real repo tree passes (default dir)" "$rc"
[ "$rc" -eq 0 ] || echo "$out"

[ "$fails" -eq 0 ]
