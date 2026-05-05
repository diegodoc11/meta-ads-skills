---
name: meta-ads-setup
description: Cross-platform installation guide for Meta Ads CLI (`meta-ads`, `pip install meta-ads`, `uv tool install meta-ads`). Use when the user wants to install, configure, or "set up" the Meta Ads CLI from scratch on macOS, Linux, or Windows (via WSL2). Covers platform detection, Python/uv prerequisites, WSL2 install on Windows, package installation, full Meta Business Suite setup (Business Portfolio, System User including the 1-admin-max gotcha, Ad Account, Page assignment), App creation in developers.facebook.com using the modern direct-Marketing-API flow, secure token generation and storage with `nano` (avoiding the `read -s` paste-multiplication bug), shell persistence, and validation. Designed for users with zero prior experience with developers.facebook.com — expects screenshots at every Meta UI step and includes troubleshooting for all common gotchas. Triggers: "instalar meta ads", "configurar meta-ads cli", "setup meta ads cli", "how to install meta-ads", "instalar cli meta en windows", "instalar cli meta en mac", "tutorial meta ads cli", "configurar ads cli desde cero", "set up meta marketing api cli".
---

# Meta Ads CLI — Cross-Platform Installation Guide

This skill guides the user step by step from zero to a fully authenticated `meta` CLI ready to operate Meta campaigns. It works on **macOS**, **Linux**, and **Windows (via WSL2)**.

> **Critical**: Don't skip ahead. Verify each step before moving on. Ask for screenshots whenever the user navigates Meta's UI — layouts change frequently and labels differ between Spanish/English.

## Operating principles

- **Friendly, patient tone in Spanish by default** (audience may have never opened developers.facebook.com). Switch to English/other if user does.
- **One instruction at a time**, not lists of 10 steps.
- **Verify with screenshots** at every Meta UI step.
- **Never let the access token enter the chat** after generation. Use the bundled `scripts/save-token.sh` which uses `nano` (visible paste, error correction).
- **Detect platform before suggesting commands** — `uname` won't help on Windows; ask the user explicitly if unclear.

---

## Phase 0 — Detect platform first (NEW, critical)

Before any command, identify the user's OS. This determines the entire flow:

| Platform | How to detect | Path forward |
|---|---|---|
| **macOS** | `uname -s` returns `Darwin` | Native install, follow [`references/platform-mac.md`](references/platform-mac.md) for specifics |
| **Linux** | `uname -s` returns `Linux` and not running inside WSL | Native install, follow [`references/platform-linux.md`](references/platform-linux.md) |
| **Windows** | User says "Windows" or you can't `uname` | **MUST install WSL2** first. Follow [`references/platform-windows.md`](references/platform-windows.md) |
| **WSL** (already installed) | `uname -r` includes `microsoft` | Treat as Linux from inside WSL |

**Quick check command** (works on Mac/Linux/WSL):

```bash
uname -srm 2>/dev/null && echo "---" && (grep -qi microsoft /proc/version 2>/dev/null && echo "WSL detected" || echo "Native shell")
```

**On Windows host** (PowerShell), you can't `uname`. Ask the user:

> "¿Estás en Mac, Linux, o Windows? Si Windows, ¿ya tienes WSL instalado?"

If Windows without WSL → load [`references/platform-windows.md`](references/platform-windows.md) and walk through WSL2 install before continuing. **Do not attempt native Windows install** — Meta CLI scripts assume Unix paths, `chmod`, and shell rc files that don't exist natively on Windows.

---

## Phase 1 — Pre-flight check

After the platform is settled (and WSL is up if Windows), verify Python and uv:

```bash
python3 --version    # need >= 3.12
which uv             # ideally uv installed
```

**If Python < 3.12**:
- macOS: `brew install python@3.12`
- Linux/WSL Ubuntu 24.04+: usually already 3.12+
- Linux/WSL Ubuntu 22.04 or older: `sudo apt install python3.12` or use deadsnakes PPA

**If `uv` is missing**:

```bash
curl -LsSf https://astral.sh/uv/install.sh | sh
# Then either restart shell or:
source $HOME/.local/bin/env
```

`uv` is preferred because it isolates the CLI cleanly. `pip3 install meta-ads` works as fallback but pollutes the global Python environment.

**Persist `uv` in PATH** for future shell sessions:

```bash
grep -q "\.local/bin/env" ~/.bashrc 2>/dev/null || echo 'source $HOME/.local/bin/env' >> ~/.bashrc
# (use ~/.zshrc on macOS default shell)
```

---

## Phase 2 — Install the CLI

```bash
uv tool install meta-ads
# Fallback if no uv:
pip3 install meta-ads
```

**Verify**:

```bash
meta --version    # expect "meta, version 1.x.x"
meta --help       # expect commands `ads` and `auth`
```

If `meta: command not found` after install with `uv`, then `~/.local/bin` is missing from PATH. Fix with `uv tool update-shell` or by manually appending `export PATH="$HOME/.local/bin:$PATH"` to the relevant shell rc file.

---

## Phase 3 — Meta Business Suite (browser UI)

> Each sub-step here requires a screenshot from the user to verify before advancing.

### 3.1 — Access the Business Portfolio

Direct user to [business.facebook.com](https://business.facebook.com) → **Configuración → Información del negocio**.

- **No portfolio yet**: click "Crear negocio" in the selector. Use the real commercial name (e.g., domain without `.com`, brand name). Email = business contact email.
- **Multiple portfolios**: pick the one with the user's Facebook Page already assigned.

### 3.2 — Create System User (HANDLES 1-admin-max gotcha)

Path: **Usuarios → Usuarios del sistema → + Agregar**.

**⚠️ Meta enforces a hard limit of 1 Admin system user per Business Portfolio.** This trips up most users. Before creating, ask the user to **screenshot the existing list** of system users.

**Decision tree based on what they have:**

| State | Action |
|---|---|
| **No system users at all** | Create fresh: name `ads-cli` (no spaces — Meta rejects), role **Admin**. |
| **Exists 1 Admin you don't recognize** | Investigate first (see below). |
| **Exists 1 Admin you actively use** (e.g., for a WhatsApp bot, ManyChat integration, etc.) | **Reuse it** — don't fight Meta. The same system user can have multiple tokens for different apps. |
| **Multiple Employees but no Admin** | Create fresh `ads-cli` as Admin (rare case). |

**Investigating an unfamiliar existing Admin** (ask user to click on it and check):
1. **"Activos asignados" tab** — what assets does it manage? WhatsApp Business Accounts? Pages? Pixels?
2. **"Apps instaladas" tab** — does it have apps connected? Note their names.
3. **External integrations** — does the user use ManyChat / Make / n8n / etc.? Those typically use their own auto-created system users; if the unfamiliar admin doesn't show in their integrations panels, it's likely abandoned.

**Three resolution paths**, in order of safety:

#### Path A — Rename existing Admin to `ads-cli` (SAFEST, recommended)

Discovered during real setup: Meta lets you rename system users via "..." → **"Editar información"**.

1. Click the existing Admin → "..." (top right) → **"Editar información"**
2. Change the name to `ads-cli`
3. Leave "Rol de finanzas" as **Ninguno** (this is for billing access, NOT Admin/Employee role — that one cannot be changed)
4. Save

This is reversible in 30 seconds and preserves all existing apps/assets/tokens.

#### Path B — Demote (NOT POSSIBLE in current Meta UI)

Meta does **not** allow changing Admin → Employee via the UI. If the user asks "can't I just demote it?", explain that this isn't an available option and offer Path A or C instead.

#### Path C — Delete existing & create fresh (LAST RESORT)

Only if the existing Admin is confirmed unused:

1. Click existing Admin → **"Revocar tokens"** (red button) — kills all tokens. **Warn the user**: any active integration using this user breaks immediately.
2. Click each asset under "Activos asignados" → trash icon → confirm removal
3. Click "..." → look for **"Eliminar usuario del sistema"**. **In some Meta UI versions this option doesn't appear** — only "Editar información" and "Asignar activos" are visible. If delete is missing, fall back to Path A (rename to `ads-cli`).
4. If delete worked: + Agregar → name `ads-cli`, role Admin.

> **Key insight**: when in doubt, Path A (rename) is almost always the right move. Path C trips on Meta's UI inconsistencies.

After resolution, take note of the system user ID (e.g., `61573085939873`).

### 3.3 — Verify/Create Ad Account

**Cuentas → Cuentas publicitarias**.

- **Empty**: + Agregar → Crear cuenta nueva. Pick name, timezone (user's), currency (USD recommended for international clients; local currency if domestic-only).
  - ⚠️ Once created in this portfolio, **it can't be removed** — permanent association. Confirm name before clicking create.
  - No payment method needed yet — campaigns can be created in PAUSED without a card.
- **Has accounts**: list them and ask the user which one to wire up. If unsure, recommend the one without a numerical suffix (usually the original).

### 3.4 — Assign Ad Account to system user

From the system user side:

1. **Usuarios del sistema → ads-cli** (or whatever name you used)
2. Click **"Asignar activos"** (or "+ Agregar activos")
3. Select asset type: **"Cuentas publicitarias"**
4. Check the Ad Account
5. Permissions: enable **"Administrar cuentas publicitarias"** under Control total. The "Acceso parcial" toggles will gray out — that's expected (Control total includes them all).
6. **"Asignar activos"** (blue button)

> **Note on the new UI**: in some Meta versions, related assets (Page, Instagram) may auto-attach. Verify each one's permission level — auto-attach often defaults to "Acceso parcial" which is **insufficient** for the Page (CLI needs full Page permissions to create ad creatives). Click "Administrar" on each asset and upgrade to Control total.

### 3.5 — Assign Page to system user

If the Page didn't auto-attach in 3.4, do it explicitly:

Same flow as 3.4 but select asset type **"Páginas de Facebook"** → check the Page → enable **"Administrar página"** under Control total.

If user has no Page yet: pause setup. Page must be created on Facebook first (outside Business Suite).

### 3.6 — (Optional) Pixel/Dataset and Catalog

Only if the user plans conversion tracking or catalog ads:
- **Orígenes de datos → Conjuntos de datos / Píxeles** → assign to system user
- **Cuentas → Catálogos** → assign to system user

Skip if user doesn't know what these are.

---

## Phase 4 — Meta for Developers (App)

### 4.1 — Create App with Marketing API directly (UPDATED)

> **Old flow (deprecated)**: select "Other" → create → then add Marketing API use case. Meta is sunsetting "Other" — there's a warning **"This option is going away soon"**.
>
> **New flow (current as of 2026)**: select Marketing API directly during creation.

Direct user to [developers.facebook.com/apps](https://developers.facebook.com/apps) → **"Create App"**.

Walk through screens:

1. **Use cases** screen → **"Crear y administrar anuncios con la API de marketing"** (the FIRST option in "Destacados") → Next.
   - DO NOT pick: WhatsApp Business, Threads, Facebook Login, Instant Games — these are presets that add complexity.
   - DO NOT pick: "Otro" / "Other" — deprecating.
   - DO NOT pick: "Crear y administrar anuncios sobre apps" — that's for promoting mobile apps, different API.
2. **App type**: **Business**.
3. **Details**:
   - Name: e.g., `<Brand> Ads CLI` (internal-only, not visible in ads).
   - Email: user's email (usually pre-filled).
   - **Business portfolio**: must select the SAME portfolio where `ads-cli` lives. Critical — otherwise the system user can't be assigned to the app.
4. Confirm. May ask for password re-entry / captcha (standard).

User lands on the app dashboard. **Note the App ID** (e.g., `1610720130160703`) — visible at top or under "Configuración → Básica". Not secret, but useful for token generation.

### 4.2 — Skip in new flow

The use case is already configured from step 4.1. No additional action needed.

### 4.3 — Assign app to system user (UPDATED with new UI path)

> **Old skill said**: Business Suite → Cuentas → Apps → "Asignar acceso". This button no longer exists in current UI.
>
> **New UI as of 2026**: use **"Asignar personas"** which now includes both personal users AND system users.

Path:

1. Business Suite → **Configuración → Cuentas → Apps** (sidebar)
2. The app should appear in the list (Meta auto-links apps from the same portfolio). If not, click **"+ Agregar"** → "Conectar app existente" and search by App ID.
3. Click the app → **"Asignar personas"** (NOT "Roles de la app" in developer panel — that's for personal users only, not system users).
4. In the dialog, search for `ads-cli`.
5. Select it → enable **Control total** → confirm.

After this, the app's "Personas con control total" list should show `ads-cli` alongside the user.

> **If `ads-cli` doesn't appear in "Asignar personas"**: this is a UI version edge case. Fall back to: **Usuarios del sistema → ads-cli → "Asignar activos" → Apps** (or "Apps instaladas" tab → install). Try this only if the primary path fails.

---

## Phase 5 — Generate the token

**Configuración → Usuarios del sistema → ads-cli → "Generar token"**.

| Field | Value |
|---|---|
| **App** | The Marketing API app from Phase 4 |
| **Caducidad** | **Nunca** ⚠️ — system user tokens shouldn't rotate; if rotation kicks in, the CLI breaks silently |
| **Scopes** | See below |

**Required scopes**:

- ✅ `business_management`
- ✅ `ads_management`
- ✅ `ads_read`
- ✅ `pages_show_list`
- ✅ `pages_read_engagement`
- ✅ `pages_manage_ads`

**Optional**:

- `catalog_management` — only if doing catalog ads
- `read_insights` — if it appears (older API levels expose this; on newer ones `ads_read` covers insights)

Click **"Generar token"**. **The token displays once.** Copy via the copy icon (single click — don't double-click or click multiple times).

> **Critical security warning to convey to user**: do NOT paste the token into the chat. Do NOT take a full-screen screenshot showing the generation dialog. The token is bearer credential — anyone with it can spend ad budget.

---

## Phase 6 — Save credentials safely (CRITICAL — major rewrite)

> **Why this phase changed**: in the original skill we used `read -s` for hidden paste, but discovered a real-world bug: because `read -s` shows nothing while pasting, users naturally paste multiple times thinking it didn't work. The token ends up triplicated in the file. Then Meta API rejects it AND echoes the malformed token back in the error message — exposing the token in stdout/logs.
>
> **Solution**: use `nano` (paste is visible — user can verify and correct), plus a validation script that confirms structure WITHOUT printing the token, plus a final auth check.

### Step 6.1 — Use the bundled save-token script

Run from the skill directory:

```bash
# macOS / Linux native:
bash <skill-base-dir>/scripts/save-token.sh

# Windows (run from PowerShell or cmd):
wsl -- bash /mnt/c/Users/<USERNAME>/.claude/skills/meta-ads-setup/scripts/save-token.sh
```

The script:
1. Asks the user for the AD_ACCOUNT_ID interactively (prefixed with `act_` automatically if missing).
2. Opens `~/.env-meta-ads` in `nano` with the structure pre-written (`ACCESS_TOKEN=` and `AD_ACCOUNT_ID=` lines).
3. Tells the user to paste the token after `ACCESS_TOKEN=` — paste is visible, so they can spot duplicates.
4. After save, runs `chmod 600`.
5. Validates:
   - File has exactly 2 non-blank lines.
   - Token line length is between 100 and 400 chars (single token range).
   - AD_ACCOUNT_ID has the `act_` prefix.
6. Reports OK / FAIL without printing the token.

### Step 6.2 — Manual fallback (if user can't run scripts)

```bash
nano ~/.env-meta-ads
```

In nano, type these literally (using keyboard, NOT pasting):

```
ACCESS_TOKEN=
AD_ACCOUNT_ID=act_<numeric-ad-account-id>
```

Then position cursor after `ACCESS_TOKEN=` and paste **once** (right-click in WSL terminal, or `Ctrl+Shift+V` on most Linux terminals, or `Cmd+V` on Mac Terminal).

**Verify visually that only one copy of the token is present** (it ends with `ZD` typically). If you see `...ZDZDEAA...`, that's a doubled token — backspace the duplicate.

Save: `Ctrl+O` → Enter → `Ctrl+X`.

Then:

```bash
chmod 600 ~/.env-meta-ads
bash <skill-base-dir>/scripts/check-env.sh   # diagnostic without exposing token
```

### Step 6.3 — If the token leaked (compromise recovery)

If at any point the token became visible (in chat, in API error output, in a screenshot, in shell scrollback when the user pasted outside `read -s`, etc.), treat it as compromised:

1. Business Suite → ads-cli → **"Revocar tokens"** (revokes ALL tokens for this user, but in our case there should only be the one we just made).
2. Generate a new token (Phase 5).
3. Re-run save-token (Phase 6.1).
4. Clear shell history: `history -c && history -w`.
5. Clear terminal scrollback: `clear` (or close and reopen terminal).

**Tell the user this is normal during initial setup** — better to revoke proactively than to ship with an exposed credential.

---

## Phase 7 — Shell persistence

Auto-load credentials on every new terminal. Detect the active shell:

```bash
echo $SHELL
# /bin/zsh on modern macOS (default)
# /bin/bash on most Linux distros and WSL Ubuntu
```

**Append the auto-load line** to the appropriate rc file:

| Shell | File |
|---|---|
| zsh | `~/.zshrc` |
| bash | `~/.bashrc` (or `~/.bash_profile` on macOS if using bash) |
| fish | `~/.config/fish/config.fish` (different syntax — see below) |

**For zsh/bash** (append, don't overwrite):

```bash
RC_FILE=~/.zshrc   # or ~/.bashrc on bash systems
grep -q 'env-meta-ads' "$RC_FILE" || \
  printf '\n# Meta Ads CLI - auto-load credentials\n[ -f ~/.env-meta-ads ] && set -a && source ~/.env-meta-ads && set +a\n' >> "$RC_FILE"
```

**For fish** (different syntax):

```fish
echo '
# Meta Ads CLI - auto-load credentials
if test -f ~/.env-meta-ads
    while read -l line
        set -gx (string split "=" $line)
    end < ~/.env-meta-ads
end
' >> ~/.config/fish/config.fish
```

> **Privacy advisory** — convey to user: auto-load means credentials are available in any shell on the system. If they share the machine or run subagents that spawn shells with environment access, recommend manual `source ~/.env-meta-ads` instead.

---

## Phase 8 — Final validation

Open a fresh terminal (or `source ~/.zshrc` / `~/.bashrc` to reload) and run:

```bash
meta auth status
# Expected: "Authenticated (token: EAA...XXXX)" — only first/last chars shown, the rest masked

meta ads adaccount list
# Expected: table with the ad account from Phase 3.3

meta ads page list
# Expected: table with assigned Page(s)

meta ads campaign list
# Expected: "No results." for new accounts (OK) — or list of campaigns if it's an existing account
```

If all four respond cleanly, setup is complete. Summarize to user:

- ✅ CLI: `meta` v1.x
- ✅ Credentials: `~/.env-meta-ads` (chmod 600)
- ✅ Auto-load in `~/.zshrc` / `~/.bashrc`
- ✅ Ad Account: `act_xxxxx`
- ✅ Page: name + ID

Suggest next step: **"if you want to generate reports or create campaigns now, invoke the `meta-ads` skill."**

---

## Troubleshooting

For the full table of errors and fixes, see [`references/troubleshooting.md`](references/troubleshooting.md).

Common quick fixes:

| Symptom | Quick fix |
|---|---|
| `meta: command not found` after install | `uv tool update-shell`, or add `~/.local/bin` to PATH manually |
| "Choose a valid system user name" | Remove spaces from name; use kebab-case `ads-cli` |
| `(#190) Invalid OAuth access token` | Token revoked or malformed — see Phase 6.3 (compromise recovery), regenerate |
| `(#200) Permissions error` on Page | Page assigned with "Acceso parcial" instead of Control total — fix in Phase 3.5 |
| `act_XXX not found` | Verify `act_` prefix in env file; verify Ad Account assignment in Phase 3.4 |
| `meta auth status` says "Not authenticated" with file present | Shell didn't load env — `source ~/.env-meta-ads` manually, or check rc file from Phase 7 |
| Triplicated token detected by `check-env.sh` | Token was pasted multiple times — re-do Phase 6 with the script |
| Windows: "wsl: command not found" | WSL not installed — see [`references/platform-windows.md`](references/platform-windows.md) |
| Bot WhatsApp / existing Admin blocking creation | See Phase 3.2 decision tree — Path A (rename) is the safest |

---

## When to consult reference files

- **Windows-specific issues** (WSL install, path translation, file system performance) → [`references/platform-windows.md`](references/platform-windows.md)
- **macOS-specific** (Apple Silicon vs Intel, brew issues, default shell zsh) → [`references/platform-mac.md`](references/platform-mac.md)
- **Linux-specific** (apt vs pacman, headless servers) → [`references/platform-linux.md`](references/platform-linux.md)
- **Full troubleshooting table** → [`references/troubleshooting.md`](references/troubleshooting.md)

Read these only when relevant — keeps the main flow lean.

---

## End-of-setup recap to give the user

1. **CLI works**: `meta ads <subcommand>` from any terminal.
2. **Token is permanent**: doesn't expire, but can be revoked from Business Suite anytime if compromised.
3. **Scoped permissions**: the system user has access ONLY to the assets you assigned — not to the rest of your Facebook account.
4. **Next step**: invoke the **`meta-ads`** skill for daily operations (reporting, campaign creation, A/B tests).
