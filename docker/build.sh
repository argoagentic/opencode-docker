#!/usr/bin/env bash
set -euo pipefail

TARGET="${1:-all}"
VERSION="${OPENCODE_VERSION:-latest}"
IMAGE="${OPENCODE_IMAGE:-opencode-docker}"
CONTEXT="$(cd "$(dirname "$0")" && pwd)"

if [ "${VERSION}" = "latest" ]; then
  VERSION="$(curl -fsSL -H 'User-Agent: opencode-docker-build' \
    https://api.github.com/repos/anomalyco/opencode/releases/latest \
    | sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"v\{0,1\}\([^"]*\)".*/\1/p' | head -n 1)"
  if [ -z "${VERSION}" ]; then
    echo "Could not determine the latest OpenCode release" >&2
    exit 1
  fi
fi

echo "Building OpenCode ${VERSION}"

case "${TARGET}" in
  all|slim|full) ;;
  *) echo "Usage: $0 [all|slim|full]" >&2; exit 2 ;;
esac

build_target() {
  local name="$1"
  local tags=(-t "${IMAGE}:${name}")
  if [ "${name}" = "slim" ]; then
    tags+=(-t "${IMAGE}:latest")
  fi
  echo "Building ${IMAGE}:${name}"
  docker build \
    --progress=plain \
    --build-arg "OPENCODE_VERSION=${VERSION}" \
    --target "${name}" \
    "${tags[@]}" \
    -f "${CONTEXT}/Dockerfile" \
    "${CONTEXT}"
}

if [ "${TARGET}" = "all" ]; then
  build_target slim
  build_target full
else
  build_target "${TARGET}"
fi
