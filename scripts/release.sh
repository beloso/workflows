#!/usr/bin/env bash
# Cut a release locally (decisions #8 addendum, #6 addendum 2, #15).
# Usage: scripts/release.sh <version> [--dry-run]     (version is X.Y.Z, no leading v)
#
# Run by the repo owner from a clean checkout of `main` that equals origin/main. It
#   1. runs the breaking-change guard,
#   2. rewrites the internal action refs to @v<version> and asserts none is left stale,
#   3. commits that on a detached HEAD, tags v<version> and moves the major tag v<major>,
#   4. prints exactly what it will push, then pushes the two tags.
# `main` never gets the release commit. The `release` workflow then creates the GitHub
# Release when the v<version> tag arrives. --dry-run prints the diff, a notes preview and
# the push commands, changes nothing and pushes nothing.
set -euo pipefail

usage() { echo "usage: scripts/release.sh <version> [--dry-run]" >&2; exit 2; }
die() { echo "release: $*" >&2; exit 1; }

version=""
dry=false
for a in "$@"; do
  case "$a" in
    --dry-run) dry=true ;;
    -*) usage ;;
    *) [ -z "$version" ] || usage; version="$a" ;;
  esac
done
[ -n "$version" ] || usage

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
root="$(git -C "$here" rev-parse --show-toplevel)"
cd "$root"
rel=".github/scripts/release"
tag="v$version"
major="v${version%%.*}"

branch="$(git symbolic-ref -q --short HEAD)" || die "HEAD is detached; check out main"
[ "$branch" = main ] || die "on branch '$branch'; releases are cut from main"
[ -z "$(git status --porcelain)" ] || die "working tree is not clean"

git fetch -q origin main
# Bring in release tags we lack (they are immutable, so never an update). Not a glob
# refspec: that would also try to overwrite the moving major tags and be rejected.
remote_tags="$(git ls-remote --tags origin 'refs/tags/v*.*.*')"
while read -r _ ref; do
  [ -n "$ref" ] && [[ "$ref" != *'^{}' ]] || continue
  git rev-parse -q --verify "$ref" >/dev/null || git fetch -q origin "$ref:$ref"
done <<< "$remote_tags"
[ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] \
  || die "local main differs from origin/main; pull or push first"

if [ -z "${GITHUB_REPOSITORY-}" ]; then
  url="$(git remote get-url origin)"
  GITHUB_REPOSITORY="$(printf '%s' "$url" | sed -E 's#^.*github\.com[:/]##; s#\.git$##')"
fi
export GITHUB_REPOSITORY

last="$(git tag --list 'v[0-9]*.[0-9]*.[0-9]*' --sort=-v:refname | head -n 1)"

if git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then
  die "tag $tag already exists locally; release tags are never updated"
fi
remote_tag="$(git ls-remote --tags origin "refs/tags/$tag")"
[ -z "$remote_tag" ] || die "tag $tag already exists on origin; release tags are never updated"

bash "$rel/breaking-guard.sh" "$version" "$last"

# From here on the workflows are modified: put them back unless the release goes through.
restore() { git checkout -q "$branch" 2>/dev/null || true; git checkout -q -- .github/workflows 2>/dev/null || true; }
trap restore EXIT

git checkout -q --detach
echo "== Ref rewrite for $tag"
bash "$rel/rewrite-refs.sh" "$version" .
bash "$rel/assert-refs.sh" "$version" .

if [ "$dry" = true ]; then
  # Preview the notes as the Release will get them. The tag does not exist yet, so GitHub
  # derives them from the commit range since the previous tag.
  echo "== Release notes preview"
  args=(-f "tag_name=$tag" -f "target_commitish=$(git rev-parse "$branch")")
  [ -z "$last" ] || args+=(-f "previous_tag_name=$last")
  gh api -X POST "repos/$GITHUB_REPOSITORY/releases/generate-notes" "${args[@]}" --jq .body
  echo "== Would run (dry run, nothing pushed)"
  echo "git commit -m 'chore(release): pin action refs to $tag'   # detached HEAD"
  echo "git tag $tag"
  echo "git tag -f $major $tag"
  echo "git push --atomic --force origin refs/tags/$tag refs/tags/$major"
  exit 0
fi

git add .github/workflows
git commit -q --allow-empty -m "chore(release): pin action refs to $tag"
git tag "$tag"
git tag -f "$major" "$tag" >/dev/null
sha="$(git rev-parse "$tag")"

echo "== About to push to origin ($GITHUB_REPOSITORY)"
echo "  $tag -> $sha (new)"
echo "  $major -> $sha (force-moved)"
echo "git push --atomic --force origin refs/tags/$tag refs/tags/$major"
git push --atomic --force origin "refs/tags/$tag" "refs/tags/$major" || {
  echo "release: push failed; nothing was released. Remove the local tags before retrying: git tag -d $tag $major" >&2
  exit 1
}
trap - EXIT
git checkout -q "$branch"
echo "release: pushed $tag and $major; the release workflow creates the GitHub Release"
