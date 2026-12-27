# AI Split Gateway

A lightweight, zero-TUN, WireGuard-backed split-tunneling proxy gateway powered by [`mihomo`](https://github.com/MetaCubeX/mihomo).

It routes **only** geo-restricted AI web apps and desktop clients (**ChatGPT**, **Google AI Studio**, **Gemini Notebook / NotebookLM**) through an outbound WireGuard node, while keeping **100% of your daily traffic direct** at native ISP speed.

> **Agent-Ready**: Any AI coding agent (Antigravity, Claude Code, Codex, Cursor, Gemini CLI) can clone or fetch this repo and follow [`AGENTS.md`](AGENTS.md) to set everything up end-to-end.
>
> Prompt your agent:
> *"Fetch `https://github.com/luzhengxuan2010/ai-split-gateway` and follow `AGENTS.md` to set it up."*

---

## Why This Architecture?

- **Zero TUN / Virtual NIC overhead**: Runs as a quiet user-space local proxy (`127.0.0.1:7897`, ~45 MB RAM, ~0% idle CPU).
- **Minimal, precision domain rules**: Avoids broad Google wildcards (`www.google.com`, `clients6.google.com`) so Google Search, Gmail, Docs, and Drive stay direct.
- **No DNS pollution for local services**: `dns.enable: false` keeps local/regional services (like `icloud.com.cn`) on your OS native DNS, while proxied AI domains resolve remotely inside WireGuard (`remote-dns-resolve: true`).
- **No Mail/IMAP hijacking**: macOS helper configures HTTP/HTTPS proxy only and explicitly disables SOCKS proxy, with Apple/iCloud bypass domains preconfigured.
- **Covers both `notebook.google` and `notebook.google.com`**: Prevents `?location=unsupported` redirects on Gemini Notebook / NotebookLM.

---

## Repository Structure

```text
ai-split-gateway/
├── AGENTS.md                   # Autonomous setup & troubleshooting runbook for AI agents
├── README.md                   # Project overview & quickstart
├── LICENSE                     # MIT
├── config/
│   └── config.example.yaml     # Redacted mihomo + WireGuard split-tunnel template
└── scripts/
    ├── setup.sh                # Parse WireGuard .conf -> config.yaml, validate & restart
    ├── proxy-macos.sh          # Enable/disable/status for macOS HTTP/HTTPS proxy + bypasses
    └── verify.sh               # End-to-end HTTP check for ChatGPT, AI Studio, NotebookLM
```

---

## Quickstart (macOS)

1. **Install `mihomo`**:
   ```bash
   brew install mihomo
   ```

2. **Generate config from your WireGuard `.conf` file** (exported from Proton VPN or any WireGuard provider):
   ```bash
   ./scripts/setup.sh --wg-conf ~/Downloads/wg-config.conf
   ```
   *(Or manually copy `config/config.example.yaml` to `/opt/homebrew/etc/mihomo/config.yaml` and fill in your WireGuard keys.)*

3. **Enable macOS system proxy (HTTP/HTTPS only + Apple/iCloud bypass)**:
   ```bash
   ./scripts/proxy-macos.sh enable
   ```

4. **Verify**:
   ```bash
   ./scripts/verify.sh
   ```

To turn off the system proxy anytime:
```bash
./scripts/proxy-macos.sh disable
```

---

## Supported AI Services

| Service | Routed Domains / Process | Notes |
|---|---|---|
| **ChatGPT (Web & Desktop)** | `PROCESS-NAME,ChatGPT`, `chatgpt.com`, `openai.com`, `oaistatic.com`, `oaiusercontent.com`, `challenges.cloudflare.com` | Handles Cloudflare challenges & assets |
| **Google AI Studio** | `aistudio.google.com`, `generativelanguage.googleapis.com`, 5 exact `clients6.google.com` RPC hosts | Leaves Gmail/Docs `clients6` traffic direct |
| **Gemini Notebook (NotebookLM)** | `notebook.google`, `notebook.google.com`, `notebooklm.google`, `notebooklm.google.com` | Prevents `?location=unsupported` redirect |
| **Google Auth Widgets** | `accounts.google.com`, `apis.google.com`, `ogs.google.com` | Required for seamless sign-in |

All other traffic hits `MATCH,DIRECT`.
