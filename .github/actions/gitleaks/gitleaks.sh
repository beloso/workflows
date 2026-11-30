#!/usr/bin/env bash
# Download a pinned gitleaks, verify its sha256, scan base..head, write a step summary.
#
# Run directly (the action does) it calls `main`. Sourced (tests do), it only defines
# functions, so a test can replace `expected_sha256` or `download_asset` after sourcing
# and then call `main`: that is the seam for the tamper test, there is no user-facing
# way to change the expected hash.
#
# Inputs (env): GITLEAKS_BASE, GITLEAKS_HEAD, GITLEAKS_REPO_PATH (default .),
#   RUNNER_ARCH_NAME (X64 or ARM64, from runner.arch).
# TEST-ONLY env: GITLEAKS_TEST_BIN, path of an installed gitleaks to use instead of
#   downloading (skips download and checksum; for local tests, never set in CI).
# Exit codes: 0 clean, 1 leaks found, 2 scan error, 3 checksum mismatch or download failure.
set -uo pipefail

GITLEAKS_VERSION="8.30.1"

# Fixed sha256 of the release tarballs (linux). Bumping the version needs new hashes.
expected_sha256() {
  case "$1" in
    x64) echo "551f6fc83ea457d62a0d98237cbad105af8d557003051f41f3e7ca7b3f2470eb" ;;
    arm64) echo "e4a487ee7ccd7d3a7f7ec08657610aa3606637dab924210b3aee62570fb4b080" ;;
    *) return 1 ;;
  esac
}

asset_arch() {
  case "${1,,}" in
    x64 | amd64 | x86_64) echo x64 ;;
    arm64 | aarch64) echo arm64 ;;
    *) return 1 ;;
  esac
}

# download_asset <arch> <dest-file>
download_asset() {
  curl -fsSL --retry 3 -o "$2" \
    "https://github.com/gitleaks/gitleaks/releases/download/v${GITLEAKS_VERSION}/gitleaks_${GITLEAKS_VERSION}_linux_$1.tar.gz"
}

# verify_sha256 <file> <expected>; returns non-zero on mismatch
verify_sha256() {
  local actual
  actual="$(sha256sum "$1" | cut -d' ' -f1)"
  [ "$actual" = "$2" ]
}

# install_gitleaks <arch> <dir>: download, verify, extract; prints the binary path
install_gitleaks() {
  local arch="$1" dir="$2" tarball expected
  tarball="$dir/gitleaks.tar.gz"
  expected="$(expected_sha256 "$arch")" || return 3
  download_asset "$arch" "$tarball" || { echo "download failed" >&2; return 3; }
  if ! verify_sha256 "$tarball" "$expected"; then
    echo "checksum mismatch: refusing to use the downloaded gitleaks" >&2
    return 3
  fi
  tar -xzf "$tarball" -C "$dir" gitleaks || return 3
  echo "$dir/gitleaks"
}

summary() {
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    printf '%s\n' "$*" >>"$GITHUB_STEP_SUMMARY"
  else
    printf '%s\n' "$*"
  fi
}

main() {
  local base="${GITLEAKS_BASE:?base is required}" head="${GITLEAKS_HEAD:?head is required}"
  local repo="${GITLEAKS_REPO_PATH:-.}" tmp bin arch log rc
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' RETURN

  if [ -n "${GITLEAKS_TEST_BIN:-}" ]; then
    bin="$GITLEAKS_TEST_BIN"
  else
    arch="$(asset_arch "${RUNNER_ARCH_NAME:-$(uname -m)}")" || {
      summary "### gitleaks: unsupported architecture"
      echo "unsupported architecture '${RUNNER_ARCH_NAME:-$(uname -m)}'" >&2
      return 3
    }
    if ! bin="$(install_gitleaks "$arch" "$tmp")"; then
      summary "### gitleaks: not run"
      summary "The gitleaks download failed its checksum check or could not be fetched. Nothing was scanned."
      return 3
    fi
  fi

  # gitleaks 8.30.1 exits 0 ("no leaks found", 0 commits) when git rejects the range, so
  # an unreachable base would pass silently. Validate the range ourselves first.
  if ! git -C "$repo" rev-list "${base}..${head}" >/dev/null 2>"$tmp/range.err"; then
    cat "$tmp/range.err" >&2
    summary "### gitleaks: scan error"
    summary "The range \`${base}..${head}\` is not valid in this checkout, so nothing was scanned. This is not a leak result (missing commits need \`fetch-depth: 0\`)."
    return 2
  fi

  log="$tmp/scan.log"
  "$bin" git --log-opts="${base}..${head}" --redact --exit-code=2 --no-banner "$repo" >"$log" 2>&1
  rc=$?
  cat "$log"

  case "$rc" in
    0)
      summary "### gitleaks: no leaks found"
      summary "Scanned \`${base}..${head}\`."
      return 0
      ;;
    2)
      summary "### gitleaks: leaks found"
      summary "Scanned \`${base}..${head}\`. Secret values are redacted; see the step log for rule, file and commit. Rotate any real secret: removing it from a later commit does not remove it from history."
      return 1
      ;;
    *)
      summary "### gitleaks: scan error"
      summary "gitleaks exited with code ${rc} on \`${base}..${head}\`, so the range was not fully scanned. This is not a leak result: check the step log (missing commits need \`fetch-depth: 0\`)."
      return 2
      ;;
  esac
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  main "$@"
fi
