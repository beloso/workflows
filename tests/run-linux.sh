#!/usr/bin/env bash
# run-linux.sh: run tests/run.sh in an Ubuntu container, like the `scripts` job of self-test.
#
#   tests/run-linux.sh
#
# Complements `bash tests/run.sh`, it does not replace it: scripts that also run on a developer's Mac
# (wiki-check.sh, release.sh) need the native run too. The repo is mounted read-only and tested from a
# copy; gitleaks is installed by the action's own pinned, sha256-verified installer. Needs: docker
# (daemon running) and network access.
set -euo pipefail

# Official Ubuntu 24.04 image with bash, git and curl. To bump: docker buildx imagetools inspect <tag>.
image="buildpack-deps:24.04-scm@sha256:5b71bf69b492407ad75b076a70b036e6ae8f02db947afc4879ae13943c68dd20"
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

die() { echo "run-linux: $*" >&2; exit 2; }
command -v docker >/dev/null || die "docker is not installed"
docker info >/dev/null 2>&1 || die "the docker daemon is not running"

# shellcheck disable=SC2016 # expands inside the container
exec docker run --rm -v "$root:/src:ro" "$image" bash -c '
  set -euo pipefail
  cp -a /src /tmp/repo
  cd /tmp/repo
  bin="$(
    source .github/actions/gitleaks/gitleaks.sh
    mkdir -p /tmp/gitleaks
    install_gitleaks "$(asset_arch "$(uname -m)")" /tmp/gitleaks
  )"
  CI=true GITLEAKS_TEST_BIN="$bin" bash tests/run.sh
'
