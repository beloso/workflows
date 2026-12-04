#!/usr/bin/env bash
# fixture-repo.sh <fixture-dir> <dest>: build a small git repo from a fixture.
# Branch `main` holds a base commit (README only); branch `feature` (checked out) adds the fixture.
# wiki-check.sh needs a git repo with a base ref, so tests and self-test build one with this.
set -euo pipefail
fixture=$1 dest=$2
mkdir -p "$dest"
git -C "$dest" init -q -b main
git -C "$dest" config user.email test@example.com
git -C "$dest" config user.name test
git -C "$dest" config commit.gpgsign false
echo "# fixture repo" > "$dest/README.md"
git -C "$dest" add -A
git -C "$dest" commit -q -m "base"
git -C "$dest" checkout -q -b feature
cp -R "$fixture"/. "$dest"/
git -C "$dest" add -A
git -C "$dest" commit -q -m "head"
