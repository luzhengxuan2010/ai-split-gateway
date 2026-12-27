#!/usr/bin/env bash
set -euo pipefail

PROXY_HOST="127.0.0.1"
PROXY_PORT="7897"

BYPASS_DOMAINS=(
  "127.0.0.1"
  "localhost"
  "*.local"
  "192.168.0.0/16"
  "10.0.0.0/8"
  "172.16.0.0/12"
  "*.icloud.com"
  "*.icloud.com.cn"
  "*.apple.com"
  "*.mzstatic.com"
)

if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "This helper is for macOS (networksetup). On Linux/Windows, point your browser/system HTTP proxy to ${PROXY_HOST}:${PROXY_PORT}."
  exit 1
fi

get_services() {
  networksetup -listallnetworkservices | tail -n +2 | grep -v '^\*'
}

usage() {
  cat <<EOF
Usage: $(basename "$0") <enable|disable|status>

Manage macOS system HTTP/HTTPS proxy (${PROXY_HOST}:${PROXY_PORT}) across active network services.
Note: SOCKS proxy is explicitly kept OFF so Mail/IMAP and non-HTTP daemons are not hijacked.
EOF
}

ACTION="${1:-status}"

case "${ACTION}" in
  enable)
    while IFS= read -r svc; do
      [[ -z "${svc}" ]] && continue
      networksetup -setwebproxy "${svc}" "${PROXY_HOST}" "${PROXY_PORT}"
      networksetup -setsecurewebproxy "${svc}" "${PROXY_HOST}" "${PROXY_PORT}"
      networksetup -setwebproxystate "${svc}" on
      networksetup -setsecurewebproxystate "${svc}" on
      networksetup -setsocksfirewallproxystate "${svc}" off
      networksetup -setproxybypassdomains "${svc}" "${BYPASS_DOMAINS[@]}"
      echo "Enabled HTTP/HTTPS proxy (SOCKS off) on: ${svc}"
    done < <(get_services)
    ;;
  disable)
    while IFS= read -r svc; do
      [[ -z "${svc}" ]] && continue
      networksetup -setwebproxystate "${svc}" off
      networksetup -setsecurewebproxystate "${svc}" off
      networksetup -setsocksfirewallproxystate "${svc}" off
      echo "Disabled system proxy on: ${svc}"
    done < <(get_services)
    ;;
  status)
    while IFS= read -r svc; do
      [[ -z "${svc}" ]] && continue
      echo "=== ${svc} ==="
      networksetup -getwebproxy "${svc}" | grep -E 'Enabled|Server|Port'
      networksetup -getsecurewebproxy "${svc}" | grep -E 'Enabled|Server|Port'
      networksetup -getsocksfirewallproxy "${svc}" | grep -E 'Enabled'
    done < <(get_services)
    ;;
  -h|--help)
    usage
    ;;
  *)
    usage
    exit 1
    ;;
esac
