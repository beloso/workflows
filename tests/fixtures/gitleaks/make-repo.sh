#!/usr/bin/env bash
# Build a throwaway git repo for the gitleaks tests. Nothing secret-looking is committed
# to THIS repo: the fake AWS access key is assembled here at runtime from pieces so that
# this file never matches gitleaks' rules itself.
#
# Usage: make-repo.sh <dir> <leak|clean|history>
# Prints "<base> <head>": the range holds one extra commit, with the fake key for `leak`.
# `history` buries the key in an old commit, then adds a clean commit: the printed range
# (the leak commit .. tip) is clean, a full-history scan is not.
set -euo pipefail

dir="${1:?dir}" kind="${2:?leak|clean|history}"
mkdir -p "$dir"
git -C "$dir" init -q
git -C "$dir" config user.email "fixture@example.invalid"
git -C "$dir" config user.name "fixture"
git -C "$dir" config commit.gpgsign false

echo "hello" >"$dir/README.md"
git -C "$dir" add README.md
git -C "$dir" commit -q -m "base"
base="$(git -C "$dir" rev-parse HEAD)"

if [ "$kind" = leak ] || [ "$kind" = history ]; then
  p1="AKIA" p2="QYLPMN5HHHFP" p3="ZAM2"
  printf 'aws_access_key_id = "%s%s%s"\n' "$p1" "$p2" "$p3" >"$dir/config.env"
  git -C "$dir" add config.env
  git -C "$dir" commit -q -m "add config"
  if [ "$kind" = history ]; then
    base="$(git -C "$dir" rev-parse HEAD)"
    echo "more docs" >>"$dir/README.md"
    git -C "$dir" commit -q -am "docs"
  fi
else
  echo "more docs" >>"$dir/README.md"
  git -C "$dir" commit -q -am "docs"
fi
echo "$base $(git -C "$dir" rev-parse HEAD)"
