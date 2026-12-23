#!/usr/bin/env bash
set -euo pipefail

TAG="slim"
IMAGE=""
WORKDIR="$(pwd)"
SERVE=0
PORT="4096"
NO_BUILD=0
EXTRA=()

while [ "$#" -gt 0 ]; do
  case "$1" in
    --full) TAG="full"; shift ;;
    --image) IMAGE="$2"; shift 2 ;;
    --workdir) WORKDIR="$2"; shift 2 ;;
    --serve) SERVE=1; shift ;;
    --port) PORT="$2"; shift 2 ;;
    --no-build) NO_BUILD=1; shift ;;
    --) shift; EXTRA+=("$@"); break ;;
    -h|--help)
      echo "Usage: $0 [--full] [--serve] [--port N] [--workdir DIR] [--image REF] [--no-build] [-- opencode args]"
      exit 0
      ;;
    *) EXTRA+=("$1"); shift ;;
  esac
done

DOCKER_DIR="$(cd "$(dirname "$0")" && pwd)"
if [ -z "${IMAGE}" ]; then
  IMAGE="opencode-docker:${TAG}"
fi

if ! docker image inspect "${IMAGE}" >/dev/null 2>&1; then
  if [ "${NO_BUILD}" = "1" ]; then
    echo "Image '${IMAGE}' not found. Run build.sh first." >&2
    exit 1
  fi
  OPENCODE_IMAGE="opencode-docker" "${DOCKER_DIR}/build.sh" "${TAG}"
fi

VOLUME="${OPENCODE_VOLUME:-opencode-home}"
docker volume inspect "${VOLUME}" >/dev/null 2>&1 || docker volume create "${VOLUME}" >/dev/null

WORKDIR="$(cd "${WORKDIR}" && pwd)"
NAME="opencode"
MODE="tui"
if [ "${SERVE}" = "1" ]; then NAME="opencode-server"; MODE="server"; fi

if docker container inspect "${NAME}" >/dev/null 2>&1; then
  if [ "$(docker inspect -f '{{.State.Running}}' "${NAME}" 2>/dev/null || true)" = "true" ]; then
    echo "Container '${NAME}' is already running. Stop it first: docker stop ${NAME}" >&2
    exit 1
  fi
  docker rm "${NAME}" >/dev/null
fi

ARGS=(
  run --rm
  --name "${NAME}"
  --hostname opencode
  --add-host host.docker.internal:host-gateway
  -e "TERM=${TERM:-xterm-256color}"
  -e "PUID=$(id -u)"
  -e "PGID=$(id -g)"
  -e "OPENCODE_MODE=${MODE}"
  -e "OPENCODE_HOST=0.0.0.0"
  -e "OPENCODE_PORT=4096"
  -v "${VOLUME}:/home/opencode"
  -v "${WORKDIR}:/workspace"
  -w /workspace
)

if [ "${SERVE}" != "1" ] && [ -t 0 ] && [ -t 1 ]; then
  ARGS+=(-it)
fi

if [ -n "${COLORTERM:-}" ]; then
  ARGS+=(-e "COLORTERM=${COLORTERM}")
fi

if [ -d / ]; then
  ARGS+=(-v "/:/host/root")
fi
if [ -n "${HOME:-}" ] && [ -d "${HOME}" ]; then
  ARGS+=(-v "${HOME}:/host/home")
fi

if [ "${SERVE}" = "1" ]; then
  ARGS+=(-p "127.0.0.1:${PORT}:4096")
  echo "Web UI: http://127.0.0.1:${PORT}"
  ARGS+=("${IMAGE}" serve --hostname 0.0.0.0 --port 4096)
else
  ARGS+=("${IMAGE}")
fi

if [ "${#EXTRA[@]}" -gt 0 ]; then
  ARGS+=("${EXTRA[@]}")
fi

echo "Workspace: ${WORKDIR} -> /workspace"
echo "State: volume ${VOLUME} -> /home/opencode"

exec docker "${ARGS[@]}"
