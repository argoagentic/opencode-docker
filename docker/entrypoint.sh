#!/bin/bash
set -euo pipefail

APP_HOME="${HOME:-/home/opencode}"
IMAGE_BIN_GZ="/opt/opencode/opencode.gz"
USER_BIN="${APP_HOME}/.opencode/bin/opencode"
IMAGE_VERSION="$(tr -d '\r\n' < /etc/opencode-version 2>/dev/null || echo unknown)"

PUID="${PUID:-1000}"
PGID="${PGID:-1000}"

case "${PUID}" in ''|*[!0-9]*) echo "Invalid PUID: ${PUID}" >&2; exit 1 ;; esac
case "${PGID}" in ''|*[!0-9]*) echo "Invalid PGID: ${PGID}" >&2; exit 1 ;; esac

if [ "$(id -u)" = "0" ] && [ "${PUID}" != "0" ]; then
  dirs=(
    "${APP_HOME}"
    "${APP_HOME}/.config"
    "${APP_HOME}/.local/share"
    "${APP_HOME}/.local/state"
    "${APP_HOME}/.local/bin"
    "${APP_HOME}/.cache"
    "${APP_HOME}/.opencode/bin"
  )
  mkdir -p "${dirs[@]}"
  if [ "${PUID}" != "1000" ] || [ "${PGID}" != "1000" ]; then
    sed -i "s/^opencode:x:1000:1000:/opencode:x:${PUID}:${PGID}:/" /etc/passwd
    sed -i "s/^opencode:x:1000:/opencode:x:${PGID}:/" /etc/group
  fi
  owner="$(stat -c '%u:%g' "${APP_HOME}")"
  if [ "${owner}" != "${PUID}:${PGID}" ]; then
    chown -R "${PUID}:${PGID}" "${APP_HOME}"
  else
    chown "${PUID}:${PGID}" "${dirs[@]}"
  fi
  export HOME="${APP_HOME}"
  exec su-exec "${PUID}:${PGID}" "$0" "$@"
fi

binary_version() {
  "$1" --version 2>/dev/null | tr -d '\r' | awk '{print $NF}' | sed 's/^v//' | head -n 1
}

version_ge() {
  local left="${1#v}" right="${2#v}"
  local left_core="${left%%-*}" right_core="${right%%-*}"
  local IFS=.
  local -a l r
  read -r -a l <<< "${left_core}"
  read -r -a r <<< "${right_core}"
  local i a b
  for i in 0 1 2; do
    a="${l[i]:-0}"
    b="${r[i]:-0}"
    a="${a//[!0-9]/}"
    b="${b//[!0-9]/}"
    a="${a:-0}"
    b="${b:-0}"
    if (( 10#${a} > 10#${b} )); then return 0; fi
    if (( 10#${a} < 10#${b} )); then return 1; fi
  done
  if [[ "${left}" != *-* && "${right}" == *-* ]]; then return 0; fi
  if [[ "${left}" == *-* && "${right}" != *-* ]]; then return 1; fi
  [[ "${left}" > "${right}" || "${left}" == "${right}" ]]
}

mkdir -p "${APP_HOME}/.opencode/bin"

existing=""
if [ -x "${USER_BIN}" ]; then
  existing="$(binary_version "${USER_BIN}" || true)"
fi

if [ -z "${existing}" ] || ! version_ge "${existing}" "${IMAGE_VERSION}"; then
  tmp="${USER_BIN}.tmp.$$"
  gzip -dc "${IMAGE_BIN_GZ}" > "${tmp}"
  chmod 0755 "${tmp}"
  mv -f "${tmp}" "${USER_BIN}"
fi

if [ "$#" -gt 0 ]; then
  case "$1" in
    sh|bash|/bin/sh|/bin/bash) exec "$@" ;;
  esac
  exec "${USER_BIN}" "$@"
fi

while true; do
  before="$(binary_version "${USER_BIN}" || true)"
  set +e
  "${USER_BIN}"
  code=$?
  set -e
  after="$(binary_version "${USER_BIN}" || true)"
  if [ -n "${after}" ] && [ "${after}" != "${before}" ]; then
    printf 'OpenCode updated %s -> %s, restarting\n' "${before:-unknown}" "${after}" >&2
    continue
  fi
  exit "${code}"
done
