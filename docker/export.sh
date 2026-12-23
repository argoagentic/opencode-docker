#!/usr/bin/env bash
set -euo pipefail

OUTPUT=""
IMAGE="${OPENCODE_IMAGE:-opencode-docker:slim}"
VOLUME="${OPENCODE_VOLUME:-opencode-home}"
CONTAINER="${OPENCODE_CONTAINER:-opencode}"
COMMIT=0
COMMIT_TAG="opencode-docker:snapshot"

while [ "$#" -gt 0 ]; do
  case "$1" in
    --output) OUTPUT="$2"; shift 2 ;;
    --image) IMAGE="$2"; shift 2 ;;
    --volume) VOLUME="$2"; shift 2 ;;
    --container) CONTAINER="$2"; shift 2 ;;
    --commit) COMMIT=1; shift ;;
    --commit-tag) COMMIT_TAG="$2"; shift 2 ;;
    -h|--help)
      echo "Usage: $0 [--output DIR] [--image REF] [--volume NAME] [--commit [--container NAME] [--commit-tag TAG]]"
      exit 0
      ;;
    *) echo "Unknown argument: $1" >&2; exit 2 ;;
  esac
done

if [ -z "${OUTPUT}" ]; then
  OUTPUT="opencode-backup-$(date +%Y%m%d-%H%M%S)"
fi

if [ "${COMMIT}" = "1" ]; then
  if ! docker ps -a --format '{{.Names}}' | grep -Fxq "${CONTAINER}"; then
    echo "Container '${CONTAINER}' not found" >&2
    exit 1
  fi
  echo "Committing container ${CONTAINER} to ${COMMIT_TAG}"
  docker commit "${CONTAINER}" "${COMMIT_TAG}" >/dev/null
  IMAGE="${COMMIT_TAG}"
else
  if ! docker image inspect "${IMAGE}" >/dev/null 2>&1; then
    echo "Image '${IMAGE}' not found. Build it first with build.sh" >&2
    exit 1
  fi
fi

if ! docker volume inspect "${VOLUME}" >/dev/null 2>&1; then
  echo "Volume '${VOLUME}' not found" >&2
  exit 1
fi

mkdir -p "${OUTPUT}"
OUT_FULL="$(cd "${OUTPUT}" && pwd)"

echo "Saving image ${IMAGE}"
docker save -o "${OUT_FULL}/image.tar" "${IMAGE}"

echo "Saving volume ${VOLUME}"
docker run --rm --user 0:0 --entrypoint sh \
  -v "${VOLUME}:/data:ro" \
  -v "${OUT_FULL}:/backup" \
  "${IMAGE}" -c "tar -czf /backup/home.tar.gz -C /data ."

{
  echo "image=${IMAGE}"
  echo "volume=${VOLUME}"
  echo "created=$(date -Iseconds)"
} > "${OUT_FULL}/manifest.txt"

echo "Backup directory: ${OUT_FULL}"
