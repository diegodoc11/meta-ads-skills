# Troubleshooting — Meta Ads CLI Setup

Comprehensive table of errors and fixes encountered during setup. Use the "Phase" column to navigate back to the corresponding setup step in SKILL.md.

## Quick lookup by error message

| Error message | Phase | Likely cause | Fix |
|---|---|---|---|
| `meta: command not found` | 2 | `~/.local/bin` not in PATH | `uv tool update-shell` or `export PATH="$HOME/.local/bin:$PATH"` in rc file |
| `pip3: command not found` | 1 | Python install incomplete | Reinstall Python; confirm with `which python3 && python3 -m pip --version` |
| "Choose a valid system user name" / "Elegiste un nombre de usuario del sistema no válido" | 3.2 | Name has spaces or special chars | Use kebab-case `ads-cli` |
| "Esta empresa alcanzó el número máximo del límite de usuarios administradores del sistema" | 3.2 | Already 1 Admin system user (Meta limit = 1) | Use Path A (rename existing) — see SKILL.md Phase 3.2 decision tree |
| "No tienes permisos para crear cuentas publicitarias" | 3.3 | Business Portfolio not verified, or no payment history | Verify portfolio in Información del negocio; or use existing ad account |
| Page asignada con "Acceso parcial" no funciona para crear ads | 3.5 | Page assignment downgraded by Meta auto-attach | Click "Administrar" on the Page → enable "Administrar página" (Control total) |
| "Otro" deprecation warning when creating app | 4.1 | Using legacy app creation flow | Use "Crear y administrar anuncios con la API de marketing" directly |
| Can't find ads-cli when clicking "Asignar acceso" on app | 4.3 | Old skill instructions; UI changed | Use "Asignar personas" instead — system users now appear there |
| Token displayed once and accidentally closed | 5 | Lost the token | Just regenerate — not a problem, system user can have multiple tokens |
| `(#190) Invalid OAuth access token` | 6 | Token malformed (often: pasted multiple times) or revoked | Run `bash scripts/check-env.sh` to diagnose; if multiplication, rerun Phase 6 |
| Token works but `campaign list` returns `(#100)` | 5 | Missing scope (`ads_management` or `ads_read`) | Regenerate token with full scope set |
| `(#200) The user must be a system user...` | 4.3 | App not assigned to system user | Phase 4.3 — use "Asignar personas" |
| `(#200) Permissions error` on Page operations | 3.5 | Page in "Acceso parcial" mode | Upgrade to Control total |
| `act_XXX not found` / "permission denied on ad account" | 3.4 | System user not assigned to Ad Account, OR `act_` prefix missing in env file | Verify Phase 3.4 assignment; verify env file format |
| AD_ACCOUNT_ID truncated (e.g., shows `act_337304664...` in env) | 6 | Copied from a truncated screenshot | Use `meta ads adaccount list` to get full ID |
| `meta auth status` says "Not authenticated" but file exists | 7 | Shell didn't auto-load env | `source ~/.env-meta-ads` manual; verify auto-load line in rc file (Phase 7) |
| `wsl: command not found` on Windows | 0 | WSL not installed | See `platform-windows.md` for `wsl --install` |
| WSL prompt appears but `python3 --version` fails | 1 | Distro is older Ubuntu without Python 3.12 | Install via deadsnakes PPA or upgrade distro |
| `nano: command not found` on minimal Linux | 6 | nano not installed | `sudo apt install nano` or use `vim` |
| `chmod: cannot access`: `/mnt/c/Users/.../.env-meta-ads` | 6 | Trying to chmod on Windows filesystem mount | File should be in WSL home (`~`), not `/mnt/c/...` |
| `curl: not found` on minimal install | 1 | Need to install curl first | `sudo apt install curl` |

## Token-specific issues (Phase 6 deep dive)

### Symptom: Triplicated token

```
ACCESS_TOKEN=EAAW48...ZDZDEAAW48...ZDZDEAAW48...ZDZD
AD_ACCOUNT_ID=act_3373046646080988
```

**Cause**: When using `read -s` for hidden paste, the user pasted multiple times because no visual feedback confirmed the paste worked.

**Fix**: Re-do Phase 6 using `nano` (visible paste). Run `bash scripts/check-env.sh` to confirm the file is now well-formed.

**Prevention**: The save-token.sh script uses `nano` precisely to avoid this.

### Symptom: Token leaked in API error output

When the token is malformed (e.g., triplicated), Meta API returns an error like:

```
Error: API error (190): Malformed access token EAAW48...ZDZDEAAW48...ZDZD
```

The valid token is now visible in stdout, terminal scrollback, logs, and any chat where this output was shared.

**Treatment**: Compromise — revoke and regenerate (Phase 6.3 in SKILL.md).

### Symptom: Token works on first run, fails after `source ~/.bashrc`

**Cause**: blank line or syntax error in the env file is breaking the `source` parse.

**Diagnose**:

```bash
bash -n ~/.env-meta-ads   # syntax check
wc -l ~/.env-meta-ads     # should be 2 (or 3 with trailing blank — also fine)
```

**Fix**: re-edit with nano, ensure exactly two `KEY=value` lines.

## Permissions / asset issues (Phase 3 deep dive)

### Symptom: System user can authenticate but `meta ads campaign list` returns 0 results despite known campaigns

Possible causes:

1. Wrong AD_ACCOUNT_ID in env file → switch to the right one with `meta ads adaccount list` and update `~/.env-meta-ads`.
2. System user assigned to the wrong account → re-check Phase 3.4.
3. Real: the account just has no campaigns yet (use `--limit 100` to confirm).

### Symptom: Can list ad accounts but creating ads fails with `(#200)`

The Page is the problem. Phase 3.5: confirm Page is in **Control total**, not Acceso parcial.

### Symptom: Pixel events don't show despite system user having ads-management

`ads_read` and `ads_management` don't include Pixel access. If the user wants Pixel/dataset operations, they need to:

1. Add `ads_management` and **`business_management`** scopes (most pixels live under business assets).
2. Assign the specific Pixel/Dataset to the system user (Phase 3.6).

## Platform-specific (cross-reference)

- Windows: see [`platform-windows.md`](platform-windows.md)
- macOS: see [`platform-mac.md`](platform-mac.md)
- Linux: see [`platform-linux.md`](platform-linux.md)

## When to suggest a clean reinstall

Rare, but if the user's setup is so tangled that troubleshooting takes >30 min:

1. Revoke all tokens for `ads-cli`.
2. `rm ~/.env-meta-ads`.
3. Remove the auto-load line from `~/.bashrc` / `~/.zshrc`.
4. Optionally: `uv tool uninstall meta-ads && uv tool install meta-ads`.
5. Restart from Phase 5 (token regeneration).

This typically resolves any state drift.
