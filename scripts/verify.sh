#!/usr/bin/env bash
set -euo pipefail

PROXY_URL="${PROXY_URL:-http://127.0.0.1:7897}"

check_url() {
  local name="$1"
  local url="$2"
  local tmp_headers
  tmp_headers="$(mktemp)"

  if curl -sS -I -L --max-redirs 5 -m 15 -x "${PROXY_URL}" -o /dev/null -D "${tmp_headers}" "${url}"; then
    local status final_loc
    status="$(grep -i '^HTTP/' "${tmp_headers}" | tail -n 1 | tr -d '\r')"
    final_loc="$(grep -i '^location:' "${tmp_headers}" | tail -n 1 | tr -d '\r' || true)"
    if [[ "${final_loc}" == *"location=unsupported"* ]]; then
      echo "[FAIL] ${name} (${url}) redirected to unsupported location: ${final_loc}"
      rm -f "${tmp_headers}"
      return 1
    fi
    echo "[OK]   ${name} (${url}) -> ${status}"
  else
    echo "[FAIL] ${name} (${url}) connection failed via ${PROXY_URL}"
    rm -f "${tmp_headers}"
    return 1
  fi
  rm -f "${tmp_headers}"
}

echo "Verifying AI Split Gateway via ${PROXY_URL}..."
FAILED=0

check_url "ChatGPT" "https://chatgpt.com" || FAILED=1
check_url "Google AI Studio" "https://aistudio.google.com" || FAILED=1
check_url "Gemini Notebook (root)" "https://notebook.google" || FAILED=1
check_url "Gemini Notebook (com)" "https://notebook.google.com" || FAILED=1

if [[ "${FAILED}" -ne 0 ]]; then
  echo "One or more checks failed. If you recently edited config.yaml, run: brew services restart mihomo"
  exit 1
fi

echo "All checks passed."
