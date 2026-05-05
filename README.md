# Meta Ads CLI — Claude Code Skills (Cross-Platform)

Two [Claude Code](https://claude.com/claude-code) skills for working with the [Meta Ads CLI](https://developers.facebook.com/docs/marketing-api/ads-cli) directly from Claude. Works on **macOS**, **Linux**, and **Windows (via WSL2)**.

This is a **fork/improvement** of the original [`santmun/meta-ads-skills`](https://github.com/santmun/meta-ads-skills) with cross-platform support, real-world gotchas fixed (the 1-admin-max system user limit, the `read -s` paste-multiplication token-leak bug, the new Meta Business Suite UI flow), and bundled validation scripts that keep your access token safe.

> 🎥 **Companion YouTube tutorial**: [link to your video] — a full walk-through of installing and using these skills end-to-end.

## What's included

### [`meta-ads-setup`](./meta-ads-setup/SKILL.md)

Interactive end-to-end installation guide. Designed for users with **zero** prior experience with `developers.facebook.com`.

Covers:

- **Platform detection** (Mac / Linux / Windows-via-WSL) and per-platform pre-flight checks
- **Python 3.12+ and `uv`** verification & install
- **WSL2 install on Windows** (with admin-rights handoff to the user)
- **`meta-ads` package install** via `uv tool` or `pip3` fallback
- **Full Meta Business Suite setup**: Business Portfolio, System User (with the 1-admin-max gotcha decision tree), Ad Account, Page assignment
- **App creation** in `developers.facebook.com` via the modern direct-Marketing-API flow (skips the deprecated "Other" path)
- **Asset assignment via "Asignar personas"** (the new UI path; the old "Asignar acceso" no longer exists for system users)
- **Secure token generation and storage** using bundled `nano`-based script (avoids the `read -s` paste-multiplication bug that triplicates tokens and leaks them via API error messages)
- **Shell persistence** auto-detected for zsh / bash / fish
- **Final validation** with `meta auth status` and `meta ads adaccount list`
- **Compromise recovery procedure** if a token leaks during setup
- **Comprehensive troubleshooting** for every common error

Bundled scripts:

- `scripts/save-token.sh` — Interactive token saver. Uses `nano` (visible paste, easy correction) + post-save validation (line count, length range, prefix, duplication detection) — never prints the token.
- `scripts/check-env.sh` — Diagnostic tool. Checks `~/.env-meta-ads` structure without printing the token. Use when `meta auth status` fails to debug without exposing credentials.

Reference files (loaded on demand by Claude):

- `references/platform-windows.md` — WSL2 install, path translation, performance notes
- `references/platform-mac.md` — Apple Silicon vs Intel, brew, default zsh behavior
- `references/platform-linux.md` — Ubuntu/Debian/Fedora/Arch, headless server transfer flow
- `references/troubleshooting.md` — Full error-cause-fix table for every phase

**Skill triggers**: "instalar meta ads", "configurar meta-ads cli", "set up meta ads cli", "tutorial meta ads", "instalar cli meta en windows", "configurar ads cli desde cero".

### [`meta-ads`](./meta-ads/SKILL.md)

Day-to-day operation of the CLI. Assumes setup is already complete and the system user is authenticated.

Covers:

- Cheatsheet of all commands (`auth`, listing, insights, CRUD of campaigns/adsets/ads/creatives)
- 6 operational recipes: 7-day account report, ROAS by campaign, full A/B test in PAUSED, low-CTR audit, demographic breakdowns, pause campaigns
- Tables of valid `objective`s, `optimization-goal`s, and `call-to-action` values
- Output formats (`table` / `json` / `plain`) with `jq` integration tips
- Automation patterns (cron, idempotency, exit codes)
- Common gotchas

**Skill triggers**: "meta ads campaign list", "insights de mi cuenta", "crear campaña meta", "reporte de mis ads".

## Installation

### Option 1 — Clone directly into your Claude skills folder

```bash
cd ~/.claude/skills
git clone https://github.com/diegodoc11/meta-ads-skills.git temp-clone
mv temp-clone/meta-ads-setup ./meta-ads-setup
mv temp-clone/meta-ads ./meta-ads
rm -rf temp-clone
chmod +x meta-ads-setup/scripts/*.sh
```

Then **restart Claude Code** so it picks up the skills. They should appear in the skills list.

### Option 2 — On Windows specifically

If you don't have WSL2 yet, **install it first** (the skill will guide you through this, but here's the heads-up):

```powershell
# Run PowerShell as Administrator
wsl --install
# Reboot when prompted
# Open the Ubuntu app from Start menu and set up your Linux user
```

After WSL is up, the skills can live in either:

- **Windows side**: `C:\Users\<YourUser>\.claude\skills\` — Claude Code on Windows reads from here
- **WSL side**: `/home/<linux-user>/.claude/skills/` — only if you run Claude Code from inside WSL

For most users on Windows, **install on the Windows side** (Claude Code's default skills location). The skill will route shell commands through WSL automatically.

### Option 3 — Manual download

1. Download this repo as ZIP
2. Extract to a temp location
3. Copy `meta-ads-setup/` and `meta-ads/` into `~/.claude/skills/` (Mac/Linux) or `C:\Users\<You>\.claude\skills\` (Windows)
4. On Mac/Linux: `chmod +x meta-ads-setup/scripts/*.sh`
5. Restart Claude Code

## Recommended workflow

1. **First time**: invoke `meta-ads-setup` and let Claude guide you. Allow ~15-20 min, with both this terminal and a browser open. Have your Facebook account credentials ready.
2. **Afterwards**: use `meta-ads` for listing campaigns, generating reports, creating campaigns in PAUSED, A/B tests, etc.

You don't usually need to "invoke" the skills explicitly by name — Claude detects intent. Examples that trigger them:

- *"Quiero instalar el CLI de Meta Ads"* → `meta-ads-setup`
- *"Instalar meta ads en mi Windows"* → `meta-ads-setup` (with Windows-specific path)
- *"Listame mis campañas activas"* → `meta-ads`
- *"Dame un reporte de los últimos 7 días con ROAS por campaña"* → `meta-ads`
- *"Crea una campaña de tráfico en PAUSED"* → `meta-ads`

## Pre-requisites (what you need before starting)

- A Facebook account with admin permissions over a **Business Portfolio** (or willingness to create one)
- A Facebook **Page** for your business (or willingness to create one — needed for ad creatives)
- ~15-20 minutes of attention for the initial setup
- Python 3.12+ (the skill installs it if missing)
- For Windows: admin rights to install WSL2 (one reboot required)

You do **NOT** need:

- A payment method on Meta (you can create campaigns in PAUSED without billing)
- Prior experience with `developers.facebook.com`
- Any specific OS — works on Mac, Linux, and Windows

## Security model

This skill set is built around the principle that **your access token never leaves your machine** and **never appears in chat or screenshots**.

What that means concretely:

- Token is captured in `nano` (visible paste — you can verify it's a single copy)
- Token is saved directly to `~/.env-meta-ads` with `chmod 600` (owner read-only)
- The bundled scripts validate the file structure WITHOUT printing the token's value
- If a token does leak (e.g., you accidentally screenshot it, or paste it into chat, or Meta API echoes it in an error message), the skill's `Phase 6.3 — Compromise Recovery` walks you through rotation in <5 min

The original skill used `read -s` for hidden paste — but that has a real-world bug where users paste multiple times (no visual feedback) and the token gets triplicated, then Meta API echoes the malformed token in error responses. **This skill fixes that.**

## What's different from the original `santmun/meta-ads-skills`

| Improvement | Why |
|---|---|
| Windows / WSL2 support | Original assumed Mac/Linux only |
| 1-admin-max system user gotcha + decision tree | Real-world blocker: Meta limits 1 Admin per portfolio. Most users hit this and get stuck |
| "Editar información" rename trick | Discovered during real setup — lets you reuse an existing system user without breaking integrations |
| Updated Meta UI flow (no more "Other") | Meta started deprecating the legacy "Other" use case; new path is direct Marketing API |
| `Asignar personas` for app-system-user link | The old "Asignar acceso" button is gone in current UI |
| `nano`-based token save | Avoids the `read -s` paste-multiplication bug |
| Validation scripts that don't expose the token | Lets you debug without leaking credentials |
| Compromise recovery procedure | What to do when (not if) a token gets exposed during setup |
| Expanded troubleshooting table | Covers all gotchas observed across multiple installs |

## Related skills (in their own repos)

- [`meta-ads-launch`](https://github.com/santmun/meta-ads-launch) — Launches a full Meta Ads campaign from a brief (manager → employee style). Generates campaign + 9 hand-drawn ads (3 styles × 3 angles) + audience, all in PAUSED.

## Contributing

PRs welcome. If you found a Meta UI quirk this skill doesn't handle, open an issue with a screenshot — UI changes are the #1 source of friction.

## Credits

Forked and significantly improved from [`santmun/meta-ads-skills`](https://github.com/santmun/meta-ads-skills). Original concept and skill structure by santmun. Cross-platform expansion, security hardening, and troubleshooting additions by [@diegodoc11](https://github.com/diegodoc11).

## License

MIT.
