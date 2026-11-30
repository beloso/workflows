#!/usr/bin/env bash
# Tests for .github/scripts/release/{breaking-guard,rewrite-refs,assert-refs}.sh and
# scripts/release.sh (issue #30, decisions #8 addendum, #6 addendum 2).
# shellcheck disable=SC2015  # `cond && ok || bad`: ok never fails
set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
guard="$here/../.github/scripts/release/breaking-guard.sh"
rewrite="$here/../.github/scripts/release/rewrite-refs.sh"
assert_refs="$here/../.github/scripts/release/assert-refs.sh"
release_sh="$here/../scripts/release.sh"
root="$(cd "$here/.." && pwd)"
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

# --- assert-refs ---
mkdir -p "$tmp/a/.github/workflows"
cat > "$tmp/a/.github/workflows/w.yml" <<'YML'
      - uses: beloso/workflows/.github/actions/gitleaks@v1.2.3
      - uses: beloso/workflows/.github/actions/pin-check@v1.2.3 # ok
      - uses: other/workflows/.github/actions/x@main
      - uses: beloso/workflows/.github/workflows/lint.yml@main
YML
bash "$assert_refs" 1.2.3 "$tmp/a" >/dev/null 2>&1 && ok "assert-refs passes when every ref is rewritten" || bad "assert-refs failed on a clean tree"
for stale in '@main' '@v1.2.30' '@v1.2.2' '@v1x2x3'; do
  cp "$tmp/a/.github/workflows/w.yml" "$tmp/w.bak"
  echo "      - uses: beloso/workflows/.github/actions/gitleaks$stale" >> "$tmp/a/.github/workflows/w.yml"
  out="$(bash "$assert_refs" 1.2.3 "$tmp/a" 2>&1)"; rc=$?
  { [ "$rc" -ne 0 ] && [[ "$out" == *"gitleaks$stale"* ]]; } && ok "assert-refs fails on leftover $stale" || bad "assert-refs missed leftover $stale (rc=$rc): $out"
  cp "$tmp/w.bak" "$tmp/a/.github/workflows/w.yml"
done
# A ref the rewrite pattern does not match (quoted, inside with:) is still caught.
printf '      with:\n        ref: "beloso/workflows/.github/actions/gitleaks@main"\n' >> "$tmp/a/.github/workflows/w.yml"
bash "$assert_refs" 1.2.3 "$tmp/a" >/dev/null 2>&1 && bad "assert-refs missed a quoted leftover" || ok "assert-refs catches a quoted leftover"
bash "$assert_refs" 1.2 "$tmp/a" >/dev/null 2>&1 && bad "assert-refs accepted invalid version" || ok "assert-refs rejects invalid version"
bash "$assert_refs" 1.2.3 "$tmp/none" >/dev/null 2>&1 && bad "assert-refs passed without a workflows dir" || ok "assert-refs fails without a workflows dir"

# --- scripts/release.sh in a temp repo (no network: origin is a local bare repo, gh is a stub) ---
setup_repo() { # <name> -> $tmp/<name>/work (clone of bare origin on main)
  local n="$1" b="$tmp/$1/origin.git" w="$tmp/$1/work"
  mkdir -p "$tmp/$n"
  git init -q --bare -b main "$b"
  git init -q -b main "$w"
  (
    cd "$w" || exit 1
    git config user.email t@t; git config user.name t
    mkdir -p scripts .github/scripts/release .github/workflows
    cp "$release_sh" scripts/; cp "$root"/.github/scripts/release/*.sh .github/scripts/release/
    printf 'jobs:\n  x:\n    steps:\n      - uses: beloso/workflows/.github/actions/gitleaks@main\n' > .github/workflows/w.yml
    git add -A; git commit -q -m init
    git remote add origin "$b"; git push -q origin main
  )
}
mkdir -p "$tmp/rbin"
cat > "$tmp/rbin/gh" <<'SH'
#!/usr/bin/env bash
echo "gh $*" >> "${GH_LOG:?}"
echo "- stub release notes"
SH
chmod +x "$tmp/rbin/gh"
runrel() { # <repo> args... ; runs release.sh in <repo>/work with the stubs
  local w="$tmp/$1/work"; shift
  (cd "$w" && PATH="$tmp/rbin:$PATH" GH_LOG="$tmp/gh.log" GITHUB_REPOSITORY=o/r BREAKING_LOOKUP_CMD="$tmp/stub-none" bash scripts/release.sh "$@" 2>&1)
}

setup_repo dry
before="$(git -C "$tmp/dry/work" rev-parse HEAD)"
out="$(runrel dry 1.0.0 --dry-run)"; rc=$?
[ "$rc" -eq 0 ] && ok "dry-run exits 0" || bad "dry-run failed ($rc): $out"
[[ "$out" == *"+      - uses: beloso/workflows/.github/actions/gitleaks@v1.0.0"* ]] && ok "dry-run prints the rewrite diff" || bad "dry-run diff missing: $out"
[[ "$out" == *"stub release notes"* && "$(cat "$tmp/gh.log")" == *"generate-notes"* ]] && ok "dry-run previews the notes via gh" || bad "dry-run notes missing: $out"
[[ "$out" == *"git push --atomic --force origin refs/tags/v1.0.0 refs/tags/v1"* ]] && ok "dry-run prints the push command" || bad "dry-run push line missing: $out"
{ [ -z "$(git -C "$tmp/dry/work" status --porcelain)" ] && [ "$(git -C "$tmp/dry/work" symbolic-ref --short HEAD)" = main ] \
  && [ "$(git -C "$tmp/dry/work" rev-parse HEAD)" = "$before" ] && [ -z "$(git -C "$tmp/dry/work" tag)" ]; } \
  && ok "dry-run leaves branch, tree and tags untouched" || bad "dry-run changed the repo"
[ -z "$(git -C "$tmp/dry/origin.git" tag)" ] && ok "dry-run pushes nothing" || bad "dry-run pushed tags"

setup_repo real
out="$(runrel real 1.0.0)"; rc=$?
[ "$rc" -eq 0 ] && ok "release exits 0" || bad "release failed ($rc): $out"
o="$tmp/real/origin.git"
[ "$(git -C "$o" tag | sort | tr '\n' ' ')" = "v1 v1.0.0 " ] && ok "origin has v1.0.0 and v1" || bad "origin tags: $(git -C "$o" tag | tr '\n' ' ')"
[ "$(git -C "$o" rev-parse v1)" = "$(git -C "$o" rev-parse v1.0.0)" ] && ok "v1 points at v1.0.0" || bad "v1 != v1.0.0"
git -C "$o" show v1.0.0:.github/workflows/w.yml | grep -q 'gitleaks@v1.0.0$' && ok "tagged commit has the rewritten refs" || bad "tag lacks rewrite"
[ "$(git -C "$o" rev-parse main)" = "$(git -C "$tmp/real/work" rev-parse main)" ] && grep -q 'gitleaks@main$' "$tmp/real/work/.github/workflows/w.yml" && ok "main is untouched" || bad "main changed"
[ "$(git -C "$tmp/real/work" symbolic-ref --short HEAD)" = main ] && ok "back on main" || bad "not back on main"
out="$(runrel real 1.0.0)"; rc=$?
{ [ "$rc" -ne 0 ] && [[ "$out" == *"already exists"* ]]; } && ok "existing tag is refused" || bad "existing tag not refused (rc=$rc): $out"
# Tag only on origin: fetch brings it in, still refused.
setup_repo remote
git -C "$tmp/remote/work" tag v2.0.0 && git -C "$tmp/remote/work" push -q origin v2.0.0 && git -C "$tmp/remote/work" tag -d v2.0.0 >/dev/null
out="$(runrel remote 2.0.0)"; rc=$?
{ [ "$rc" -ne 0 ] && [[ "$out" == *"already exists"* ]]; } && ok "tag present only on origin is refused" || bad "origin-only tag not refused (rc=$rc): $out"

setup_repo guard
git -C "$tmp/guard/work" tag v1.0.0 && git -C "$tmp/guard/work" push -q origin v1.0.0
git -C "$tmp/guard/work" commit -q --allow-empty -m next && git -C "$tmp/guard/work" push -q origin main
out="$(cd "$tmp/guard/work" && PATH="$tmp/rbin:$PATH" GH_LOG="$tmp/gh.log" GITHUB_REPOSITORY=o/r BREAKING_LOOKUP_CMD="$tmp/stub-breaking" bash scripts/release.sh 1.1.0 2>&1)"; rc=$?
{ [ "$rc" -ne 0 ] && [[ "$out" == *"breaking"* ]]; } && ok "release.sh runs the breaking guard" || bad "guard not enforced (rc=$rc): $out"

setup_repo dirty
echo x > "$tmp/dirty/work/untracked"
out="$(runrel dirty 1.0.0)"; rc=$?
{ [ "$rc" -ne 0 ] && [[ "$out" == *"not clean"* ]]; } && ok "dirty tree is refused" || bad "dirty tree not refused: $out"
setup_repo behind
git -C "$tmp/behind/work" commit -q --allow-empty -m local
out="$(runrel behind 1.0.0)"; rc=$?
{ [ "$rc" -ne 0 ] && [[ "$out" == *"origin/main"* ]]; } && ok "main out of sync with origin is refused" || bad "out-of-sync not refused: $out"
setup_repo branch
git -C "$tmp/branch/work" checkout -q -b topic
out="$(runrel branch 1.0.0)"; rc=$?
{ [ "$rc" -ne 0 ] && [[ "$out" == *"main"* ]]; } && ok "non-main branch is refused" || bad "non-main not refused: $out"
# A rewrite leftover aborts the release before any tag exists.
setup_repo stale
printf '      - uses: "beloso/workflows/.github/actions/gitleaks@main"\n' >> "$tmp/stale/work/.github/workflows/w.yml"
git -C "$tmp/stale/work" commit -qam quoted && git -C "$tmp/stale/work" push -q origin main
out="$(runrel stale 1.0.0)"; rc=$?
{ [ "$rc" -ne 0 ] && [[ "$out" == *"not at @v1.0.0"* ]] && [ -z "$(git -C "$tmp/stale/origin.git" tag)" ] && [ -z "$(git -C "$tmp/stale/work" tag)" ]; } \
  && ok "stale ref aborts the release, no tag" || bad "stale ref not caught (rc=$rc): $out"

[ "$fails" -eq 0 ] || { echo "$fails failure(s)"; exit 1; }
echo "all release tests passed"
