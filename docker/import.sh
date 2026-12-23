#!/usr/bin/env bash
set -euo pipefail

BACKUP=""
VOLUME=""
FORCE=0

while [ "$#" -gt 0 ]; do
  case "$1" in
    --volume) VOLUME="$2"; shift 2 ;;
    --force) FORCE=1; shift ;;
    -h|--help)
      echo "Usage: $0 BACKUP_DIR [--volume NAME] [--force]"
      exit 0
      ;;
    *) BACKUP="$1"; shift ;;
  esac
done

if [ -z "${BACKUP}" ] || [ ! -d "${BACKUP}" ]; then
  echo "Backup directory not found: ${BACKUP:-<empty>}" >&2
  exit 1
fi

IN_FULL="$(cd "${BACKUP}" && pwd)"
if [ ! -f "${IN_FULL}/image.tar" ] || [ ! -f "${IN_FULL}/home.tar.gz" ]; then
  echo "Backup is missing image.tar or home.tar.gz: ${IN_FULL}" >&2
  exit 1
fi

manifest_value() {
  local key="$1"
  if [ -f "${IN_FULL}/manifest.txt" ]; then
    sed -n "s/^${key}=//p" "${IN_FULL}/manifest.txt" | head -n 1
  fi
}

IMAGE="$(manifest_value image)"
if [ -z "${IMAGE}" ]; then
  echo "manifest.txt does not name the image" >&2
  exit 1
fi
if [ -z "${VOLUME}" ]; then
  VOLUME="$(manifest_value volume)"
  if [ -z "${VOLUME}" ]; then VOLUME="opencode-home"; fi
fi

echo "Loading image from ${IN_FULL}/image.tar"
LOADED="$(docker load -i "${IN_FULL}/image.tar")"
echo "${LOADED}"
if ! docker image inspect "${IMAGE}" >/dev/null 2>&1; then
  IMAGE="$(echo "${LOADED}" | sed -n 's/^Loaded image:[[:space:]]*//p' | tail -n 1)"
  if [ -z "${IMAGE}" ]; then
    echo "Loaded image '${IMAGE}' is not available" >&2
    exit 1
  fi
fi

if docker volume inspect "${VOLUME}" >/dev/null 2>&1; then
  if [ "${FORCE}" != "1" ]; then
    echo "Volume '${VOLUME}' already exists. Pass --force to replace it." >&2
    exit 1
  fi
  docker volume rm "${VOLUME}" >/dev/null
fi

docker volume create "${VOLUME}" >/dev/null

echo "Restoring data into volume ${VOLUME}"
docker run --rm --user 0:0 --entrypoint sh \
  -v "${VOLUME}:/data" \
  -v "${IN_FULL}:/backup:ro" \
  "${IMAGE}" -c "tar -xzf /backup/home.tar.gz -C /data && chown -R 1000:1000 /data"

echo "Restored image ${IMAGE} and volume ${VOLUME}"
echo "Start it with: ./run.sh --image ${IMAGE}"
