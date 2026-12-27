#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
TEMPLATE="${REPO_ROOT}/config/config.example.yaml"

if [[ -d "/opt/homebrew/etc/mihomo" ]] || [[ "$(uname -m)" == "arm64" && "$(uname -s)" == "Darwin" ]]; then
  DEFAULT_CONFIG="/opt/homebrew/etc/mihomo/config.yaml"
elif [[ "$(uname -s)" == "Darwin" ]]; then
  DEFAULT_CONFIG="/usr/local/etc/mihomo/config.yaml"
else
  DEFAULT_CONFIG="${HOME}/.config/mihomo/config.yaml"
fi

WG_CONF=""
TARGET_CONFIG="${DEFAULT_CONFIG}"
NO_RESTART=false

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Generate, validate, and apply mihomo split-tunnel config.

Options:
  --wg-conf <path>   Path to a WireGuard .conf file to populate Primary-WG
  --output <path>    Destination config.yaml (default: ${DEFAULT_CONFIG})
  --no-restart       Validate only; do not restart mihomo service
  -h, --help         Show this help
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --wg-conf)
      WG_CONF="$2"
      shift 2
      ;;
    --output)
      TARGET_CONFIG="$2"
      shift 2
      ;;
    --no-restart)
      NO_RESTART=true
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage
      exit 1
      ;;
  esac
done

if ! command -v mihomo >/dev/null 2>&1; then
  echo "Error: mihomo is not installed. On macOS run: brew install mihomo" >&2
  exit 1
fi

mkdir -p "$(dirname "${TARGET_CONFIG}")"

if [[ -n "${WG_CONF}" ]]; then
  if [[ ! -f "${WG_CONF}" ]]; then
    echo "Error: WireGuard config not found: ${WG_CONF}" >&2
    exit 1
  fi

  PRIVATE_KEY="$(awk -F' *= *' '/^PrivateKey/{print $2; exit}' "${WG_CONF}" | tr -d '\r')"
  ADDRESS_RAW="$(awk -F' *= *' '/^Address/{print $2; exit}' "${WG_CONF}" | tr -d '\r')"
  WG_IP="${ADDRESS_RAW%%/*}"
  WG_IP="${WG_IP%%,*}"
  PUBLIC_KEY="$(awk -F' *= *' '/^PublicKey/{print $2; exit}' "${WG_CONF}" | tr -d '\r')"
  ENDPOINT="$(awk -F' *= *' '/^Endpoint/{print $2; exit}' "${WG_CONF}" | tr -d '\r')"
  SERVER_IP="${ENDPOINT%:*}"
  SERVER_PORT="${ENDPOINT##*:}"

  if [[ -z "${PRIVATE_KEY}" || -z "${PUBLIC_KEY}" || -z "${SERVER_IP}" || -z "${SERVER_PORT}" ]]; then
    echo "Error: Failed to parse PrivateKey, PublicKey, or Endpoint from ${WG_CONF}" >&2
    exit 1
  fi

  if [[ -f "${TARGET_CONFIG}" ]]; then
    cp "${TARGET_CONFIG}" "${TARGET_CONFIG}.bak.$(date +%Y%m%d%H%M%S)"
  fi

  sed \
    -e "s|<WIREGUARD_ENDPOINT_IP>|${SERVER_IP}|g" \
    -e "s|port: 51820|port: ${SERVER_PORT}|g" \
    -e "s|ip: 10.2.0.2|ip: ${WG_IP:-10.2.0.2}|g" \
    -e "s|<PEER_PUBLIC_KEY>|${PUBLIC_KEY}|g" \
    -e "s|<YOUR_PRIVATE_KEY>|${PRIVATE_KEY}|g" \
    "${TEMPLATE}" > "${TARGET_CONFIG}"

  echo "Generated ${TARGET_CONFIG} from ${WG_CONF}"
elif [[ ! -f "${TARGET_CONFIG}" ]]; then
  cp "${TEMPLATE}" "${TARGET_CONFIG}"
  echo "Copied template to ${TARGET_CONFIG}. Edit it to add your WireGuard credentials, then re-run."
  exit 0
fi

echo "Validating ${TARGET_CONFIG}..."
mihomo -t -f "${TARGET_CONFIG}"

if [[ "${NO_RESTART}" == false ]] && command -v brew >/dev/null 2>&1 && [[ "$(uname -s)" == "Darwin" ]]; then
  echo "Restarting mihomo via brew services (full restart for WireGuard stability)..."
  brew services restart mihomo
fi
