#!/usr/bin/env bash
# Tests for .github/actions/wiki-check/wiki-check.sh through its CLI (--base) on fixture repos.
set -uo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
script="$root/.github/actions/wiki-check/wiki-check.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
failed=0

check() { # name, command...: passes when the command succeeds
  local name=$1; shift
  if "$@" >/dev/null 2>&1; then echo "  ok   $name"; else echo "  FAIL $name"; failed=$((failed + 1)); fi
}

echo "valid fixture"
bash "$root/tests/lib/fixture-repo.sh" "$root/tests/fixtures/wiki-check/valid" "$tmp/valid"
out="$(bash "$script" --base main "$tmp/valid" 2>&1)"; rc=$?
check "exits 0" test "$rc" -eq 0
check "prints 'wiki OK'" grep -q "wiki OK" <<<"$out"

echo "broken-link fixture"
bash "$root/tests/lib/fixture-repo.sh" "$root/tests/fixtures/wiki-check/broken-link" "$tmp/broken"
out="$(bash "$script" --base main "$tmp/broken" 2>&1)"; rc=$?
check "exits 1" test "$rc" -eq 1
check "names the broken link" grep -q 'broken link: docs/wiki/capabilities/demo.md -> does-not-exist.md' <<<"$out"

echo "drift: specs changed without wiki"
bash "$root/tests/lib/fixture-repo.sh" "$root/tests/fixtures/wiki-check/valid" "$tmp/drift"
git -C "$tmp/drift" checkout -q -b drift main
mkdir -p "$tmp/drift/openspec/specs/other" && echo x > "$tmp/drift/openspec/specs/other/spec.md"
git -C "$tmp/drift" add -A && git -C "$tmp/drift" commit -q -m "spec only"
out="$(bash "$script" --base main "$tmp/drift" 2>&1)"; rc=$?
check "exits 1" test "$rc" -eq 1

[ "$failed" -eq 0 ]
