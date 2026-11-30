#!/usr/bin/env bash
# Tests for .github/scripts/release/{breaking-guard,rewrite-refs}.sh (issue #30).
# shellcheck disable=SC2015  # `cond && ok || bad`: ok never fails
set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
guard="$here/../.github/scripts/release/breaking-guard.sh"
rewrite="$here/../.github/scripts/release/rewrite-refs.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
fails=0

ok()  { echo "ok: $1"; }
bad() { echo "FAIL: $1"; fails=$((fails + 1)); }

# Stubs for the PR lookup seam: a command that receives the last tag and prints the
# numbers of PRs labelled `breaking` merged since it, one per line.
printf '#!/usr/bin/env bash\necho 17\n' > "$tmp/stub-breaking"
printf '#!/usr/bin/env bash\nexit 0\n' > "$tmp/stub-none"
printf '#!/usr/bin/env bash\necho "lookup must not run" >&2; exit 99\n' > "$tmp/stub-boom"
chmod +x "$tmp"/stub-*

# guard <pass|fail> <fragment> <stub> <version> [last-tag]
guard_case() {
  local want="$1" frag="$2" stub="$3" version="$4" last="${5-}" out rc
  out="$(BREAKING_LOOKUP_CMD="$tmp/$stub" bash "$guard" "$version" "$last" 2>&1)"; rc=$?
  if [ "$want" = pass ] && [ "$rc" -ne 0 ]; then bad "expected pass: $version after '$last': $out"; return; fi
  if [ "$want" = fail ]; then
    if [ "$rc" -eq 0 ]; then bad "expected failure: $version after '$last'"; return; fi
    if [ -n "$frag" ] && [[ "$out" != *"$frag"* ]]; then bad "$version after '$last': message lacks '$frag': $out"; return; fi
  fi
  ok "$want $version after '${last:-none}' ($stub)"
}

# Invalid versions
guard_case fail "X.Y.Z" stub-none "1.2"
guard_case fail "X.Y.Z" stub-none "v1.2.3"
guard_case fail "X.Y.Z" stub-none "1.2.3-rc1"
guard_case fail "X.Y.Z" stub-none "01.2.3"
guard_case fail "X.Y.Z" stub-none ""
# Not greater than the last tag
guard_case fail "greater" stub-none "1.2.3" "v1.2.3"
guard_case fail "greater" stub-none "1.2.2" "v1.2.3"
guard_case fail "greater" stub-none "0.9.9" "v1.0.0"
guard_case pass "" stub-none "1.2.4" "v1.2.3"
guard_case pass "" stub-none "1.10.0" "v1.9.0"
# Breaking guard
guard_case fail "breaking" stub-breaking "1.1.0" "v1.0.0"
guard_case fail "breaking" stub-breaking "1.0.1" "v1.0.0"
guard_case pass "" stub-breaking "2.0.0" "v1.0.0"
guard_case pass "" stub-none "1.1.0" "v1.0.0"
# First release: any valid version, no lookup
guard_case pass "" stub-boom "0.1.0"
guard_case pass "" stub-boom "1.0.0"

# Production lookup with a failing `gh`: the guard must fail, not pass silently.
mkdir -p "$tmp/bin" "$tmp/repo"
printf '#!/usr/bin/env bash\necho "gh: HTTP 500" >&2; exit 1\n' > "$tmp/bin/gh"
chmod +x "$tmp/bin/gh"
(
  cd "$tmp/repo" && git init -q . && git config user.email t@t && git config user.name t \
    && git commit -q --allow-empty -m one && git tag v1.0.0 && git commit -q --allow-empty -m two
)
out="$(cd "$tmp/repo" && PATH="$tmp/bin:$PATH" GITHUB_REPOSITORY=o/r bash "$guard" 1.1.0 v1.0.0 2>&1)"; rc=$?
{ [ "$rc" -ne 0 ] && [[ "$out" == *"PR lookup failed"* ]]; } && ok "failing gh lookup fails the guard" || bad "failing gh lookup passed (rc=$rc): $out"
printf '#!/usr/bin/env bash\necho 7\n' > "$tmp/bin/gh"
out="$(cd "$tmp/repo" && PATH="$tmp/bin:$PATH" GITHUB_REPOSITORY=o/r bash "$guard" 1.1.0 v1.0.0 2>&1)"; rc=$?
{ [ "$rc" -ne 0 ] && [[ "$out" == *"#7"* ]]; } && ok "gh-reported breaking PR fails the guard" || bad "gh breaking PR not reported (rc=$rc): $out"
printf '#!/usr/bin/env bash\nexit 0\n' > "$tmp/bin/gh"
out="$(cd "$tmp/repo" && PATH="$tmp/bin:$PATH" GITHUB_REPOSITORY=o/r bash "$guard" 1.1.0 v1.0.0 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && ok "gh with no breaking PRs passes" || bad "clean gh lookup failed: $out"

# --- rewrite-refs ---
mkdir -p "$tmp/r/.github/workflows"
cat > "$tmp/r/.github/workflows/a.yml" <<'YML'
jobs:
  x:
    steps:
      - uses: beloso/workflows/.github/actions/gitleaks@main
        with:
          a: beloso/workflows/.github/actions/gitleaks@main
      - uses: beloso/workflows/.github/actions/pin-check@v0.9.0 # keep this comment
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
      - uses: other/workflows/.github/actions/gitleaks@main
      - uses: ./.github/actions/gitleaks
      - uses: beloso/workflows/.github/workflows/lint.yml@main
YML
cp -r "$tmp/r" "$tmp/orig"

out="$(bash "$rewrite" 1.2.3 "$tmp/r")"; rc=$?
[ "$rc" -eq 0 ] && ok "rewrite exits 0" || bad "rewrite exit $rc"
f="$tmp/r/.github/workflows/a.yml"
grep -q 'actions/gitleaks@v1.2.3$' "$f" && ok "main ref rewritten" || bad "main ref not rewritten"
grep -q 'actions/pin-check@v1.2.3 # keep this comment' "$f" && ok "old tag rewritten, comment kept" || bad "pin-check ref wrong"
grep -q 'a: beloso/workflows/.github/actions/gitleaks@main' "$f" && ok "non-uses mention untouched" || bad "non-uses line changed"
grep -q 'other/workflows/.github/actions/gitleaks@main' "$f" && ok "other owner untouched" || bad "other owner changed"
grep -q 'beloso/workflows/.github/workflows/lint.yml@main' "$f" && ok "workflow ref untouched" || bad "workflow ref changed"
grep -q 'actions/checkout@3d3c42e5' "$f" && grep -q 'uses: ./.github/actions/gitleaks$' "$f" && ok "third-party and local refs untouched" || bad "other refs changed"
[[ "$out" == *"-      - uses: beloso/workflows/.github/actions/gitleaks@main"* && "$out" == *"+      - uses: beloso/workflows/.github/actions/gitleaks@v1.2.3"* ]] && ok "diff printed" || bad "diff missing: $out"
changed="$(diff -ru "$tmp/orig" "$tmp/r" | grep -c '^[-+] ' || true)"
[ "$changed" -eq 4 ] && ok "exactly 2 lines changed" || bad "changed lines: $changed"

out2="$(bash "$rewrite" 1.2.3 "$tmp/r")"
[ -z "$out2" ] && ok "second run prints no diff (idempotent)" || bad "second run diff: $out2"
cp "$f" "$tmp/once"
bash "$rewrite" 1.2.3 "$tmp/r" >/dev/null
cmp -s "$f" "$tmp/once" && ok "file stable after second run" || bad "file changed on second run"

bash "$rewrite" 1.2 "$tmp/r" >/dev/null 2>&1 && bad "rewrite accepted invalid version" || ok "rewrite rejects invalid version"

[ "$fails" -eq 0 ] || { echo "$fails failure(s)"; exit 1; }
echo "all release tests passed"
