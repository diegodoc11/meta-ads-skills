# Windows Platform Notes — Meta Ads CLI

The Meta Ads CLI requires a Unix-like environment. On Windows, **WSL2 (Windows Subsystem for Linux) is the only supported path** — native Windows install is not viable because the CLI uses `chmod`, shell rc files, and POSIX paths that don't have native Windows equivalents.

## Why WSL2 and not Git Bash / MSYS2 / Cygwin

- **Git Bash** doesn't have `apt` or a real Linux filesystem; package management is awkward.
- **Cygwin** lacks `chmod 600` semantics that map to `~/.env-meta-ads` security.
- **WSL2** is Microsoft's official, full Linux kernel running on Windows. Everything in the skill works exactly as on Linux.

## Installing WSL2

### Pre-requisites

- Windows 10 build 19041+ or any Windows 11
- Admin rights
- ~2 GB free disk
- One reboot tolerance

### Install command (run as Administrator)

```powershell
wsl --install
```

This single command:

1. Enables "Virtual Machine Platform" Windows feature
2. Enables "Windows Subsystem for Linux" Windows feature
3. Downloads the WSL2 kernel
4. Installs Ubuntu (default distro)

**Reboot is required** after the command completes.

### First boot of Ubuntu

After reboot, Ubuntu launches automatically and prompts:

- **Username**: lowercase, no spaces (e.g., `simon`, `diego`). This is your Linux user, separate from your Windows user.
- **Password**: required for `sudo` operations. Save it.

The shell prompt looks like:

```
diego@DESKTOP-XXXX:/mnt/c/Users/<WindowsUser>$
```

`/mnt/c/Users/<WindowsUser>` is the Windows home folder, mounted inside Linux. Use this path **only** for files you need to access from Windows; native Linux work should be in `~` (which maps to `/home/<linux-user>`).

## Path translation (Windows ↔ WSL)

| Windows path | WSL path |
|---|---|
| `C:\Users\LAPTOP\.claude\skills\meta-ads-setup` | `/mnt/c/Users/LAPTOP/.claude/skills/meta-ads-setup` |
| `~/.env-meta-ads` (run inside WSL) | `/home/<linux-user>/.env-meta-ads` (lives in WSL's filesystem, not visible to Windows by default) |

When the skill says "run this in your terminal", the user runs it inside the **WSL Ubuntu terminal**, not PowerShell or cmd.

**For the AI agent**: when you need to run a command from a Windows host (PowerShell), wrap with `wsl -- bash -c "..."`:

```powershell
wsl -- bash -c "set -a && source ~/.env-meta-ads && set +a && source ~/.local/bin/env && meta auth status"
```

Note the explicit `source ~/.local/bin/env` — non-interactive WSL invocations don't load `~/.bashrc` automatically.

## Where should the user actually run commands?

For this setup, **always inside WSL Ubuntu**. Two ways to get there:

1. Open the **Ubuntu** app from Start menu (gives a dedicated terminal window)
2. Open Windows Terminal → click the dropdown → select Ubuntu

PowerShell `wsl` command also works but is awkward for interactive sessions like `nano`.

## File system performance gotcha

WSL2 access to Windows files (`/mnt/c/...`) is **slow** (cross-filesystem, no native I/O). For development, prefer the WSL home `~` (`/home/<user>`).

For the `~/.env-meta-ads` file specifically: keep it inside WSL home (the default in this skill). The skill scripts assume `$HOME` is the WSL home.

## WSL not installed yet — the script can't install it

The agent (Claude) cannot run `wsl --install` autonomously because it needs admin rights and a reboot. The agent's job is to:

1. Detect WSL is missing (e.g., `wsl --status` returns error in PowerShell).
2. Tell the user the exact command to run as admin.
3. Wait for the user to confirm install completed and they're at the Ubuntu prompt.
4. Resume from Phase 1.

Sample Spanish-language guidance to give the user:

> "Para instalar WSL: abre PowerShell **como administrador** (click derecho → 'Ejecutar como administrador'), pega `wsl --install` y dale Enter. Reinicia cuando te lo pida. Después abre la app **Ubuntu** del menú inicio, configura usuario/password, y vuelve a este chat. Yo tomo desde ahí."

## Common WSL gotchas

| Symptom | Fix |
|---|---|
| `wsl: command not found` in PowerShell | Windows version too old, or virtualization disabled in BIOS. Check Windows version (`winver`); if 10 < build 19041, update Windows first |
| `WslRegisterDistribution failed with error: 0x80370102` | Virtualization (VT-x/AMD-V) not enabled in BIOS — user must enable it in BIOS settings |
| Token saved in WSL but Claude Code can't find it | Path mismatch — Claude Code on Windows doesn't see WSL's `/home/<user>` directly. The skill's auto-load handles this, but for manual checks, always run `wsl -- bash -c "..."` from PowerShell |
| Ubuntu boot extremely slow | First boot post-install can take 1-2 min; subsequent boots are fast |
| User accidentally installs WSL1 instead of WSL2 | Run `wsl --set-default-version 2` and reinstall the distro: `wsl --unregister Ubuntu && wsl --install -d Ubuntu` |
