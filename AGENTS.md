# AGENTS.md — Autonomous Setup & Operations Runbook

This repository is designed so any AI coding agent (Antigravity, Claude Code, Codex, Cursor, Gemini CLI) can fetch it and configure a lightweight, zero-TUN WireGuard split-tunneling gateway on the user's machine.

## Architecture Principles (Do Not Violate)
1. **No TUN / Virtual NIC**: Run `mihomo` strictly as a user-space local proxy (`127.0.0.1:7897`). Never enable `tun:` mode unless the user explicitly asks for it.
2. **Local DNS Disabled (`dns.enable: false`)**: Keep `dns.enable: false` so `DIRECT` traffic uses the host's native ISP DNS. Outbound WireGuard nodes resolve proxied AI domains remotely via `remote-dns-resolve: true`.
3. **Minimal Exact Domain Set**: Never add broad wildcards like `clients6.google.com`, `google.com`, or `googleapis.com` to the proxy group—doing so degrades Search, Gmail, Docs, and Drive latency. Keep `MATCH,DIRECT` at the bottom.
4. **No OS SOCKS Proxy**: When configuring macOS system proxy, enable **HTTP** and **HTTPS** proxies only, and explicitly turn **SOCKS** proxy `off` so background daemons (`Mail` IMAP, `dataaccessd`, etc.) are not hijacked.
5. **Full Restart for WireGuard Changes**: `mihomo` hot-reload (`PUT /configs?force=true`) can stall active WireGuard UDP tunnels. Always validate with `mihomo -t` and perform a full service restart (`brew services restart mihomo` on macOS).
6. **Never Commit Secrets**: WireGuard `private-key` and endpoint details belong only in the local runtime config (e.g., `/opt/homebrew/etc/mihomo/config.yaml`) and never in git.

---

## Step-by-Step Execution Plan for Agents

### Step 1: Check Environment & Prerequisites
Run:
```bash
uname -s && which mihomo brew curl
```
- On macOS, if `mihomo` is missing, install it:
  ```bash
  brew install mihomo
  ```
- Determine the active config path:
  - macOS (Apple Silicon Homebrew): `/opt/homebrew/etc/mihomo/config.yaml`
  - macOS (Intel Homebrew): `/usr/local/etc/mihomo/config.yaml`
  - Linux: `/etc/mihomo/config.yaml` or `~/.config/mihomo/config.yaml`

### Step 2: Obtain WireGuard Credentials
Ask the user for **either**:
- A WireGuard `.conf` file exported from their VPN provider (e.g., Proton VPN free/paid WireGuard config), **OR**
- The 4 fields: `Endpoint` (`IP:Port`), `Address` (`10.x.x.x`), `PublicKey`, and `PrivateKey`.

If the user provides a `.conf` file, generate the config automatically with:
```bash
./scripts/setup.sh --wg-conf /path/to/wireguard.conf
```
Or copy `config/config.example.yaml` to the target `config.yaml` path and replace the `<...>` placeholders.

### Step 3: Validate & Start/Restart `mihomo`
Always validate syntax before starting:
```bash
mihomo -t -f /opt/homebrew/etc/mihomo/config.yaml
```
Then start or restart the service (do **not** use hot-reload):
```bash
brew services restart mihomo
```
(On Linux, use `systemctl --user restart mihomo` or run `mihomo -f <config.yaml>` as a background service.)

### Step 4: Configure System Proxy (macOS) or Browser Proxy
- **Option A — macOS System Proxy (covers Safari, Chrome, and ChatGPT Desktop App)**:
  ```bash
  ./scripts/proxy-macos.sh enable
  ```
  This sets HTTP & HTTPS proxy to `127.0.0.1:7897`, disables SOCKS proxy, and bypasses LAN + Apple/iCloud domains (`*.icloud.com`, `*.icloud.com.cn`, `*.apple.com`, `*.mzstatic.com`).
- **Option B — Browser Extension Only (zero OS proxy impact)**:
  Leave OS proxy off and configure SwitchyOmega / ZeroOmega in Chrome/Edge to route only the target AI domains via `HTTP 127.0.0.1:7897`.

### Step 5: Verify Connectivity
Run:
```bash
./scripts/verify.sh
```
Expected result:
- `https://chatgpt.com` -> `HTTP/2 200` (or `307`/`200`)
- `https://aistudio.google.com` -> `HTTP/2 200` (or `302` to Google auth, not region-blocked)
- `https://notebook.google` -> `HTTP/2 200` (**must NOT** redirect to `?location=unsupported`)

---

## Troubleshooting Playbook

| Symptom | Root Cause | Fix |
|---|---|---|
| `Safari can't establish a secure connection` or `context deadline exceeded` after config edit | WireGuard UDP tunnel stalled after hot-reload | Run `brew services restart mihomo` (full restart) |
| `notebook.google/?location=unsupported` | Top-level `notebook.google` domain fell through to `DIRECT` | Ensure both `DOMAIN-SUFFIX,notebook.google` and `DOMAIN-SUFFIX,notebook.google.com` are in `rules:` |
| Apple `Mail` / `dataaccessd` timeouts or iCloud errors | OS SOCKS proxy enabled or `dns.enable: true` overriding local DNS | Run `./scripts/proxy-macos.sh enable` (disables SOCKS + adds iCloud bypass) and ensure `dns.enable: false` |
| Log file growing rapidly (`mihomo.log`) | `log-level: info` or noisy loopback retries (`127.0.0.1:443`) | Set `log-level: error` and add `DOMAIN-SUFFIX,<noisy-domain>,REJECT-DROP` at top of `rules:` |
| Connection resets when switching Wi-Fi / sleep | Competing VPN app (e.g. ProtonVPN app) with Kill Switch / Transparent Proxy active | Disconnect the standalone VPN app and disable its Kill Switch / auto-connect while `mihomo` is active |
