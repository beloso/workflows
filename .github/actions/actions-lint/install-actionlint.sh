#!/usr/bin/env bash
# Install actionlint, verified against a pinned sha256, and put it on PATH.
#
# Env: RUNNER_TEMP    download directory (default: a fresh mktemp dir)
#      GITHUB_PATH    file the runner reads to extend PATH (optional; skipped when unset)
set -euo pipefail

version=1.7.12
sha256_amd64=8aca8db96f1b94770f1b0d72b6dddcb1ebb8123cb3712530b08cc387b349a3d8
sha256_arm64=325e971b6ba9bfa504672e29be93c24981eeb1c07576d730e9f7c8805afff0c6

case "$(uname -m)" in
  x86_64)          arch=amd64; expected="$sha256_amd64" ;;
  aarch64 | arm64) arch=arm64; expected="$sha256_arm64" ;;
  *) echo "unsupported architecture: $(uname -m)" >&2; exit 1 ;;
esac

tarball="actionlint_${version}_linux_${arch}.tar.gz"
dir="${RUNNER_TEMP:-$(mktemp -d)}/actionlint"
mkdir -p "$dir"
curl -fsSL -o "$dir/$tarball" \
  "https://github.com/rhysd/actionlint/releases/download/v${version}/${tarball}"
echo "${expected}  $dir/$tarball" | sha256sum --check --strict
tar -xzf "$dir/$tarball" -C "$dir" actionlint
if [ -n "${GITHUB_PATH:-}" ]; then echo "$dir" >> "$GITHUB_PATH"; fi
