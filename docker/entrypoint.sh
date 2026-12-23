#!/bin/bash
set -euo pipefail

APP_HOME="${HOME:-/home/opencode}"
IMAGE_BIN_GZ="/opt/opencode/opencode.gz"
USER_BIN="${APP_HOME}/.opencode/bin/opencode"
IMAGE_VERSION="$(tr -d '\r\n' < /etc/opencode-version 2>/dev/null || echo unknown)"

PUID="${PUID:-1000}"
PGID="${PGID:-1000}"
OPENCODE_MODE="${OPENCODE_MODE:-auto}"
OPENCODE_HOST="${OPENCODE_HOST:-0.0.0.0}"
OPENCODE_PORT="${OPENCODE_PORT:-4096}"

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

ensure_password() {
  if [ -n "${OPENCODE_PASSWORD:-}" ]; then
    return 0
  fi
  local file="${APP_HOME}/.local/state/opencode/server-password"
  mkdir -p "$(dirname "${file}")"
  if [ ! -s "${file}" ]; then
    local generated
    generated="$(dd if=/dev/urandom bs=64 count=1 2>/dev/null | base64 | tr -dc 'A-Za-z0-9' | cut -c1-32)"
    printf '%s\n' "${generated}" > "${file}"
    chmod 600 "${file}"
  fi
  OPENCODE_PASSWORD="$(tr -d '\r\n' < "${file}")"
  export OPENCODE_PASSWORD
  printf 'OpenCode server password: %s\n' "${OPENCODE_PASSWORD}" >&2
}

warn_missing_host() {
  if [ ! -d /host ] || [ -z "$(ls -A /host 2>/dev/null || true)" ]; then
    printf '%s\n' 'Warning: host drives are not mounted. Use docker/OpenCode.cmd or mount -v C:\:/host/c and -v <profile>:/host/home.' >&2
  fi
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
  if [ "$1" = "serve" ]; then
    ensure_password
    warn_missing_host
    if [ "$#" -eq 1 ]; then
      exec "${USER_BIN}" serve --hostname "${OPENCODE_HOST}" --port "${OPENCODE_PORT}"
    fi
  fi
  exec "${USER_BIN}" "$@"
fi

mode="${OPENCODE_MODE}"
if [ "${mode}" = "auto" ]; then
  if [ -t 0 ] && [ -t 1 ]; then
    mode="tui"
  else
    mode="server"
  fi
fi

case "${mode}" in
  tui)
    warn_missing_host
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
    ;;
  server)
    ensure_password
    warn_missing_host
    exec "${USER_BIN}" serve --hostname "${OPENCODE_HOST}" --port "${OPENCODE_PORT}"
    ;;
  *)
    printf 'Invalid OPENCODE_MODE: %s (expected auto, tui or server)\n' "${mode}" >&2
    exit 1
    ;;
esac
