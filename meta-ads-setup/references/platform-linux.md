# Linux Platform Notes — Meta Ads CLI

Native Linux (not WSL) install. Tested on Ubuntu 22.04+, Debian 12+, Fedora 38+, Arch.

## Pre-requisites

```bash
cat /etc/os-release   # confirm distro and version
python3 --version     # need >= 3.12
which curl            # required for uv installer
```

## Python 3.12+ by distro

### Ubuntu 24.04+ / Debian 13+

Already includes Python 3.12 by default. Just confirm:

```bash
python3 --version
```

### Ubuntu 22.04 / Debian 12

Default Python is 3.10/3.11. Add deadsnakes PPA:

```bash
sudo apt update
sudo apt install -y software-properties-common
sudo add-apt-repository ppa:deadsnakes/ppa
sudo apt update
sudo apt install -y python3.12 python3.12-venv
```

Verify:

```bash
python3.12 --version
```

(If `python3` still points to 3.10, that's fine — `uv` will pick up `python3.12` automatically.)

### Fedora / RHEL / CentOS

```bash
sudo dnf install -y python3.12
```

### Arch / Manjaro

```bash
sudo pacman -S python   # already 3.12+ in current Arch
```

## uv install

Same on all distros:

```bash
curl -LsSf https://astral.sh/uv/install.sh | sh
source $HOME/.local/bin/env
```

Persist:

```bash
# bash (most distros default)
grep -q "\.local/bin/env" ~/.bashrc 2>/dev/null || echo 'source $HOME/.local/bin/env' >> ~/.bashrc

# zsh (if user switched)
grep -q "\.local/bin/env" ~/.zshrc 2>/dev/null || echo 'source $HOME/.local/bin/env' >> ~/.zshrc
```

## Default shell

Most Linux distros default to `bash`. Confirm:

```bash
echo $SHELL
```

Auto-load in `~/.bashrc`:

```bash
grep -q 'env-meta-ads' ~/.bashrc 2>/dev/null || \
  printf '\n# Meta Ads CLI - auto-load credentials\n[ -f ~/.env-meta-ads ] && set -a && source ~/.env-meta-ads && set +a\n' >> ~/.bashrc
```

For zsh users, swap `~/.bashrc` for `~/.zshrc`.

## Headless servers (no GUI)

The Meta UI steps (Phase 3, 4, 5) require a browser — Business Suite and developers.facebook.com are not CLI-accessible. The user must do those steps on a machine with a browser, then transfer credentials.

Workflow for headless:

1. Generate token from a workstation with browser.
2. SCP / rsync the `.env-meta-ads` to the headless server: `scp ~/.env-meta-ads user@server:~/.env-meta-ads`
3. SSH to server, run `chmod 600 ~/.env-meta-ads`, add auto-load to `.bashrc`, validate with `meta auth status`.

## Common Linux gotchas

| Symptom | Fix |
|---|---|
| `meta: command not found` after install | `~/.local/bin` not in PATH. Either `uv tool update-shell` or manually `export PATH="$HOME/.local/bin:$PATH"` |
| `python3.12: command not found` after add-apt-repository | `sudo apt update` first, then retry install |
| TLS / certificate errors on `curl install.sh` | Update CA certs: `sudo apt install ca-certificates && sudo update-ca-certificates` |
| `meta` hangs on first run | Possible firewall block to `graph.facebook.com` — confirm with `curl -v https://graph.facebook.com/v18.0/me` |
| nano not installed (minimal Docker images, etc.) | `sudo apt install nano` or use `vim ~/.env-meta-ads` instead (different keystrokes: `i` to insert, `Esc :wq` to save and quit) |
