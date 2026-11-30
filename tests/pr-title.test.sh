#!/usr/bin/env bash
# Table-driven tests for .github/scripts/pr-title.sh (issue #20).
set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
script="$here/../.github/scripts/pr-title.sh"
fails=0

# expect <pass|fail> <title> <labels> [expected-message-fragment]
expect() {
  local want="$1" title="$2" labels="$3" frag="${4:-}" out rc
  out="$(bash "$script" "$title" "$labels" 2>&1)"; rc=$?
  if [ "$want" = pass ] && [ "$rc" -ne 0 ]; then
    echo "FAIL: expected pass: '$title' [$labels] -> $out"; fails=$((fails+1)); return
  fi
  if [ "$want" = fail ]; then
    if [ "$rc" -eq 0 ]; then
      echo "FAIL: expected failure: '$title' [$labels]"; fails=$((fails+1)); return
    fi
    if [ -n "$frag" ] && [[ "$out" != *"$frag"* ]]; then
      echo "FAIL: '$title' [$labels]: message lacks '$frag': $out"; fails=$((fails+1)); return
    fi
  fi
  echo "ok: $want '$title' [$labels]"
}

# Valid
expect pass 'feat(gitleaks): add sarif-upload input' 'feature'
expect pass 'fix: handle empty title' 'fix'
expect pass 'docs: explain caller permissions' 'docs'
expect pass 'ci(lint): pin actionlint by checksum' 'ci,other'
expect pass 'chore: bump checkout' 'chore'
expect pass 'refactor: split script' 'refactor'
expect pass 'test: cover edge cases' 'test'
expect pass 'feat!: drop input x' 'feature,breaking'
expect pass 'feat(api)!: drop input x' 'feature,breaking'
expect pass 'fix: bypass cache' 'fix'
expect pass 'fix: process events' 'fix'
expect pass 'feat: embed version' 'feature'
expect pass 'fix: reset focus' ' fix '
expect pass "fix: $(printf 'x%.0s' {1..67})" 'fix'   # exactly 72
expect pass 'fix: typos in the docs' 'fix'
expect pass 'docs: tests for x' 'docs'
expect pass 'feat: alias v1 to latest' 'feature'
expect pass 'Revert "feat: add sarif input"' 'feature'
expect pass 'Revert "fix(a)!: drop x"' 'fix'
expect pass 'Revert "fix(a)!: drop x"' 'fix,breaking'
expect pass 'Revert "Revert "fix: handle empty title""' 'fix'
expect pass "Revert \"fix: $(printf 'x%.0s' {1..67})\"" 'fix'   # original at the limit, wrapper longer

# Invalid: format
expect fail 'added stuff' 'fix' 'type(scope)'
expect fail 'feature: add x' '' 'type'
expect fail 'feat add x' '' 'type(scope)'
expect fail 'feat:add x' '' 'type(scope)'
expect fail 'feat(): add x' '' 'type(scope)'
expect fail 'Feat: add x' '' 'type'
expect fail '' '' 'type(scope)'
# Invalid: length and full stop
expect fail "fix: $(printf 'x%.0s' {1..68})" '' '72'   # 73 chars
expect fail 'fix: add x.' '' 'full stop'
# Invalid: imperative
expect fail 'feat: added sarif input' '' 'imperative'
expect fail 'fix: adds sarif input' '' 'imperative'
expect fail 'fix: fixes the bug' '' 'imperative'
expect fail 'fix: removed old input' '' 'imperative'
expect fail 'feat: adds x' '' 'imperative'
expect fail 'fix: updates the docs' '' 'imperative'
expect fail 'fix: makes x work' '' 'imperative'
expect fail 'Revert "feat: added x"' '' 'imperative'
expect fail 'Revert "added stuff"' '' 'type(scope)'
expect fail 'Revert ""' '' 'type(scope)'
expect fail 'Revert fix: x' '' 'type(scope)'
# Breaking marker <=> label
expect fail 'feat!: drop input x' 'feature' 'breaking'
expect fail 'fix: y' 'fix,breaking' 'breaking'
expect fail 'fix(a): y' 'fix,breaking' 'no '"'"'!'"'"''
# Type labels
expect fail 'fix: y' '' 'no type label'
expect fail 'fix: y' 'breaking' 'no type label'
expect fail 'fix: y' 'other' 'no type label'
expect fail 'feat: y' 'fix' 'does not match'
expect fail 'feat: y' 'feat' 'no type label'
expect fail 'docs: y' 'fix' 'does not match'
expect fail 'fix: y' 'fix,docs' 'type labels'
expect fail 'fix: y' 'fix,fix' 'type labels'
expect fail 'feat!: y' 'breaking' 'no type label'
expect fail 'Revert "feat: add x"' '' 'no type label'
expect fail 'Revert "feat: add x"' 'fix' 'does not match'
expect fail 'Revert "fix: add x"' 'fix,test' 'type labels'

if [ "$fails" -ne 0 ]; then echo "$fails test(s) failed"; exit 1; fi
echo "all pr-title tests passed"
