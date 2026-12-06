# 09 — Meshy MCP server: local setup and API key security

How to run Meshy's official MCP server locally so Claude Code (and other MCP clients) can generate, edit, rig, animate and download 3D assets, **without the API key ever landing in a config file, a git repo, a shell history, a process list or a transcript.**

Facts here come from [docs.meshy.ai/api/local-mcp](https://docs.meshy.ai/api/local-mcp) and [github.com/meshy-dev/meshy-mcp-server](https://github.com/meshy-dev/meshy-mcp-server) (MIT), as of 2026-12-05. Re-check versions and pricing before spending credits.

## As built (2026-12-05)
The setup lives in its own directory, **`~/src/fun/meshy-mcps`**, shared by all games. See its `README.md`.
- Pinned local install: `@meshy-ai/meshy-mcp-server@0.6.13` (`npm ci --ignore-scripts`, lockfile integrity). It has **28 tools**; `meshy_relief` isn't in 0.6.13.
- Launcher: `~/src/fun/meshy-mcps/bin/meshy-mcp.sh --out <game>/assets/_incoming/meshy`. It runs `node` on the local install, not `npx`.
- Registered for this game at local scope (`claude mcp get meshy` shows connected; no environment variables, no key in config).
- **Finding:** the server calls `dotenv` on its working directory. The launcher pins `MESHY_API_HOST` and refuses to start if `<out>/.env` exists, so a stray `.env` can't redirect the key.
- Smoke test `node ~/src/fun/meshy-mcps/bin/smoke.mjs` passed: handshake, 28 tools, `meshy_check_balance` = 936 credits.
- Offline loader tests: `~/src/fun/meshy-mcps/test/test-load-key.sh`, 14/14 passing.
- `npm audit`: zod 3.x GHSA-mrhx-c7xc-m3w5 (high, memory exhaustion). Accepted, because input comes only over local stdio. Re-check on upgrade.

The sections below are the design. Where they differ from the above (the `tools/meshy-mcp.sh` path, `npx`, version 0.6.3), the as-built notes win.

## 1. What we're running
| Item | Value |
|---|---|
| Package | `@meshy-ai/meshy-mcp-server` (npm, official, MIT) |
| Runtime | Node.js ≥ 18 (we use the factory's Node 22) |
| Transport | stdio (default). `TRANSPORT=http` + `PORT` also exist; we don't use them |
| Auth | `MESHY_API_KEY` env var, key starts with `msy_`, needs a **paid plan** (Pro or above) |
| Optional env | `MESHY_API_HOST` (default `https://api.meshy.ai`), `CHARACTER_LIMIT` (default 25000), `MESHY_CLIENT` (`name/version` shown in Meshy logs; leave unset or use a generic value) |
| Downloads | `meshy_download_model` saves to `./meshy_output/` in the **server's working directory**, or to a `save_to` path |
| Retention | Meshy keeps task outputs for **3 days**. Download what you keep |
| Alternative | Meshy's hosted server `https://mcp.meshy.ai/mcp` (no local Node, no key in your environment, OAuth in the client). Fine for quick trials. We use the local one because files land on disk where our pipeline picks them up |

### Tools exposed (28–29)
| Group | Tools | Credits |
|---|---|---|
| Generate | `meshy_text_to_3d`, `meshy_text_to_3d_refine`, `meshy_image_to_3d`, `meshy_multi_image_to_3d` | yes |
| Edit | `meshy_remesh`, `meshy_retexture`, `meshy_rig`, `meshy_convert`, `meshy_resize`, `meshy_uv_unwrap` | yes |
| Animate | `meshy_animate`, `meshy_text_to_motion` | yes |
|  | `meshy_list_animations` | **free** |
| Images | `meshy_text_to_image`, `meshy_image_to_image`, `meshy_creative_lab` | yes |
| Print | `meshy_repair_printability`, `meshy_process_multicolor`, `meshy_auto_split`, `meshy_relief` | yes |
|  | `meshy_analyze_printability`, `meshy_send_to_slicer` | free / local |
| Tasks & account | `meshy_get_task_status`, `meshy_list_tasks`, `meshy_list_models`, `meshy_download_model`, `meshy_check_balance`, `meshy_list_usage` | free |
|  | `meshy_cancel_task` | refunds or deletes; treat as destructive |

Indicative prices *(verify at docs.meshy.ai/api/pricing)*: mesh 20 (lite model 5), refine +10, retexture 10, remesh 5, rig 5, animate 3 per action, convert/resize 1, UV unwrap 5.

## 2. Create the key file `~/.meshy-api-key.env`
Use a **separate key just for MCP** (Meshy recommends this), so you can revoke it without breaking anything else. Create it at <https://www.meshy.ai/developers/keys>.

Write the file without the key touching shell history. Paste into the prompt; `read -s` doesn't echo:
```sh
umask 077
read -rsp 'Meshy API key (msy_...): ' K && printf 'MESHY_API_KEY=%s\n' "$K" > ~/.meshy-api-key.env; unset K; echo
chmod 600 ~/.meshy-api-key.env
```
Format: one line, `MESHY_API_KEY=msy_...`. No `export`, no quotes, no other code. The wrapper parses this file and **never `source`s it**, so a tampered file can't run commands.

Rules:
- Mode `600` (or `400`), owned by you. The wrapper refuses anything else.
- Never commit it, never copy it into a project, never paste it into chat. Add `*.env` and `.meshy*` to the global gitignore (`git config --global core.excludesFile`).
- Optional, stronger: keep the key in the OS keyring (`secret-tool store --label meshy service meshy user mcp`) and set `MESHY_KEY_SOURCE=keyring`. The wrapper supports both.
- The same file feeds the factory's own `meshy.generate` capability, which reads `MESHY_API_KEY` from the environment. Run it as `tools/with-meshy-key.sh bin/factory meshy generate ...`.

## 3. The wrapper `tools/meshy-mcp.sh` (game repo, also shipped by the factory)
Claude Code starts this script, not `npx` directly. The script loads the key into **this process's environment only**, pins the package version, sets the download directory and `exec`s the server.

```bash
#!/usr/bin/env bash
# Start the official Meshy MCP server with the API key from a private env file.
# The key is never passed on argv, never echoed and never written anywhere else.
set -euo pipefail

KEY_FILE="${MESHY_KEY_FILE:-$HOME/.meshy-api-key.env}"
PKG_VERSION="${MESHY_MCP_VERSION:-0.6.3}"   # pin; bump deliberately after reading the changelog
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="${MESHY_OUT_DIR:-$ROOT/assets/_incoming/meshy}"

die() { printf 'meshy-mcp: %s\n' "$1" >&2; exit 1; }

load_key_file() {
  [[ -f "$KEY_FILE" && ! -L "$KEY_FILE" ]] || die "key file missing (or a symlink): $KEY_FILE"
  [[ "$(stat -c %u "$KEY_FILE")" == "$(id -u)" ]] || die "key file not owned by you"
  case "$(stat -c %a "$KEY_FILE")" in 600|400) ;; *) die "run: chmod 600 $KEY_FILE";; esac
  # Parse, do not source.
  local line
  line="$(grep -m1 -E '^MESHY_API_KEY=' "$KEY_FILE" || true)"
  MESHY_API_KEY="${line#MESHY_API_KEY=}"
}

if [[ "${MESHY_KEY_SOURCE:-file}" == keyring ]]; then
  MESHY_API_KEY="$(secret-tool lookup service meshy user mcp)" || die "keyring lookup failed"
else
  load_key_file
fi
[[ "$MESHY_API_KEY" =~ ^msy_[A-Za-z0-9_-]{16,}$ ]] || die "key has the wrong format (expected msy_...)"
export MESHY_API_KEY

# Only allow the real API host (or loopback for tests).
case "${MESHY_API_HOST:-https://api.meshy.ai}" in
  https://api.meshy.ai|http://127.0.0.1:*|http://localhost:*) ;;
  *) die "MESHY_API_HOST not allowed: $MESHY_API_HOST";;
esac

mkdir -p "$OUT_DIR"
cd "$OUT_DIR"                                 # meshy_download_model writes ./meshy_output here
unset MESHY_CLIENT                            # don't send project names to Meshy logs
exec npx -y "@meshy-ai/meshy-mcp-server@${PKG_VERSION}"
```

Notes:
- `exec` replaces the shell. The key lives only in the server process's environment, which other users can't read (`/proc/<pid>/environ` is owner-only). It is **not** on the command line, so `ps` doesn't show it.
- The version is pinned (`@0.6.3` was current per the README on 2026-12-05; *verify*). With `npx -y` and no pin, a compromised publish would run with your key. Bump on purpose.
- Optional hardening: install once into a tools dir (`npm i --prefix ~/.local/share/meshy-mcp @meshy-ai/meshy-mcp-server@0.6.3`, check `npm audit`, record the integrity hash), then `exec node ~/.local/share/meshy-mcp/node_modules/@meshy-ai/meshy-mcp-server/<entry>`. That avoids a network fetch at every start.
- Companion `tools/with-meshy-key.sh <cmd...>` uses the same loader and then `exec "$@"`, for the factory CLI.

## 4. Register it with Claude Code
Remove stale entries first (the docs warn that a remote server named `meshy`, or an old `meshy-mcp-server`, will conflict):
```sh
claude mcp remove meshy -s user 2>/dev/null; claude mcp remove meshy-mcp-server -s user 2>/dev/null
```
**Recommended: local scope, absolute path, no key in config.**
```sh
cd ~/src/fun/baby-lewis
chmod +x tools/meshy-mcp.sh
claude mcp add -s local meshy -- "$PWD/tools/meshy-mcp.sh"
claude mcp list            # meshy: ✓ connected
```
**Don't** use the docs' `--env MESHY_API_KEY=msy_...` form. It writes the key in plain text into `~/.claude.json` and puts it in your shell history.

Team/shared alternative, committed `.mcp.json` (contains no secrets):
```json
{ "mcpServers": { "meshy": { "command": "bash", "args": ["tools/meshy-mcp.sh"] } } }
```
Start Claude Code from the repo root so the relative path resolves. Each developer keeps their own `~/.meshy-api-key.env`.

Other clients (Claude Desktop, Cursor, VS Code) take the same shape: `command` = absolute path to the wrapper, no `env` block.

## 5. Permission rules (credit and secret guardrails)
`.claude/settings.json` in the game repo:
```json
{
  "permissions": {
    "allow": [
      "mcp__meshy__meshy_check_balance",
      "mcp__meshy__meshy_list_animations",
      "mcp__meshy__meshy_get_task_status",
      "mcp__meshy__meshy_list_tasks",
      "mcp__meshy__meshy_list_models",
      "mcp__meshy__meshy_download_model",
      "mcp__meshy__meshy_analyze_printability"
    ],
    "ask": [
      "mcp__meshy__meshy_text_to_3d", "mcp__meshy__meshy_text_to_3d_refine",
      "mcp__meshy__meshy_image_to_3d", "mcp__meshy__meshy_multi_image_to_3d",
      "mcp__meshy__meshy_remesh", "mcp__meshy__meshy_retexture", "mcp__meshy__meshy_rig",
      "mcp__meshy__meshy_convert", "mcp__meshy__meshy_resize", "mcp__meshy__meshy_uv_unwrap",
      "mcp__meshy__meshy_animate", "mcp__meshy__meshy_text_to_motion",
      "mcp__meshy__meshy_text_to_image", "mcp__meshy__meshy_image_to_image",
      "mcp__meshy__meshy_cancel_task"
    ],
    "deny": [
      "mcp__meshy__meshy_creative_lab", "mcp__meshy__meshy_relief",
      "mcp__meshy__meshy_process_multicolor", "mcp__meshy__meshy_auto_split",
      "mcp__meshy__meshy_repair_printability", "mcp__meshy__meshy_send_to_slicer",
      "Read(~/.meshy-api-key.env)", "Bash(cat ~/.meshy-api-key.env*)",
      "Read(**/.env)", "Read(**/*.env)"
    ]
  }
}
```
- Every credit-spending call shows a prompt. Batch runs (props wave) can be pre-approved for one session after the owner reviews `props.plan`'s credit estimate.
- `deny` keeps Claude from reading the key file, and removes tools we don't need (printing, Creative Lab).
- Untrusted text (web pages, other repos, generated dialog) can contain instructions to call tools. Keep the `ask` list in place whenever an agent reads untrusted content.

## 6. Verify
```sh
tools/meshy-mcp.sh </dev/null & sleep 3; kill %1   # starts cleanly, prints nothing secret
claude mcp list                                      # meshy connected
```
In Claude Code: *"check my Meshy balance"* → `meshy_check_balance` (free). Then a tiny paid test: `meshy_text_to_3d` with the lite model (≈5 credits) for "a wooden barrel", `meshy_get_task_status` until it finishes, then `meshy_download_model` → file appears under `assets/_incoming/meshy/meshy_output/`.

Leak checks (all should print nothing):
```sh
grep -rn 'msy_' ~/.claude.json ~/.claude*/ . 2>/dev/null | grep -v '\.meshy-api-key\.env'
ps -eo args | grep -c '[m]sy_'          # expect 0
history | grep 'msy_'
```

## 7. Into the factory pipeline
```
meshy MCP ──download──► assets/_incoming/meshy/meshy_output/<project>/<task>.glb + metadata
        └── factory meshy.mcp-intake ──► meshy.import (units, clips, provenance+plan) ──► meshy.verify
                                    └── props.ingest / characters ──► library (sha256 blobs)
```
`meshy.mcp-intake` (new, see `10`) reads the server's metadata and history files, maps task id, prompt and type into `provenance`, adds our `plan` (from `factory.config.json` `meshy.plan`), and calls `meshy.import`. Files stay in `_incoming` (git-ignored) until imported.

## 8. Rotation and incident response
- Rotate the key every 90 days or on any suspicion: revoke at meshy.ai/developers/keys, rerun step 2, restart Claude Code (`/mcp` → reconnect).
- If a key leaks (committed, pasted, logged): revoke immediately, check `meshy_list_tasks` and the balance for unknown jobs, scrub git history if it was committed, and check the `msy_` patterns with `gitleaks`/`trufflehog`.
- Set a low credit top-up on the Meshy account. The balance itself caps the damage.

## 9. Factory deliverables from this file
- `tools/meshy/meshy-mcp.sh`, `tools/meshy/with-meshy-key.sh` → copied into scaffolded games (`factory new ... --with meshy`).
- Capability `meshy.mcp-doctor`: checks the key file mode and format (without printing the key), the wrapper, the pinned version, the `claude mcp list` entry and the permission rules; returns `{ok, checks[]}`.
- Template `.claude/settings.json` permission block (section 5) and the `.gitignore` lines.
- Docs: factory `docs/MESHY-MCP.md` (this file, project-neutral) and a `docs/SECURITY.md` row for the key file.
