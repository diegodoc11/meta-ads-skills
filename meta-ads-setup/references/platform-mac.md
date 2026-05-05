# macOS Platform Notes — Meta Ads CLI

macOS is the smoothest platform for this CLI — everything just works.

## Pre-requisites verification

```bash
sw_vers          # confirm macOS version (should be 13+ for fewer surprises)
uname -m         # arm64 = Apple Silicon, x86_64 = Intel
which brew       # Homebrew is the package manager you'll use
python3 --version
```

If `brew` is missing:

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

After installing brew, on Apple Silicon, follow the post-install instructions to add brew to your PATH (it'll print exactly what to add to `~/.zprofile`).

## Python 3.12+

macOS ships with an old `python3` (3.9 typically). To upgrade:

```bash
brew install python@3.12
brew link --overwrite python@3.12
python3 --version  # should now be 3.12+
```

Apple Silicon vs Intel: brew handles this transparently. If you hit a "wrong architecture" error, ensure you're using brew from `/opt/homebrew/bin` (Apple Silicon) or `/usr/local/bin` (Intel).

## uv install

```bash
curl -LsSf https://astral.sh/uv/install.sh | sh
source $HOME/.local/bin/env
```

To persist `uv` in PATH for future shells (default shell on macOS is **zsh**):

```bash
grep -q "\.local/bin/env" ~/.zshrc 2>/dev/null || echo 'source $HOME/.local/bin/env' >> ~/.zshrc
```

## Default shell is zsh

Since macOS Catalina (10.15), the default shell is `zsh`, not `bash`. Auto-load goes in `~/.zshrc`:

```bash
grep -q 'env-meta-ads' ~/.zshrc 2>/dev/null || \
  printf '\n# Meta Ads CLI - auto-load credentials\n[ -f ~/.env-meta-ads ] && set -a && source ~/.env-meta-ads && set +a\n' >> ~/.zshrc
```

If the user explicitly uses bash, use `~/.bash_profile` instead (NOT `~/.bashrc` on macOS — bash on macOS only sources `.bash_profile` for login shells, which is what Terminal.app starts).

## Terminal app choice

- **Terminal.app** (default macOS): works fine, basic.
- **iTerm2**: better, supports better paste (right-click paste, no triplication issues).
- **VS Code integrated terminal**: also fine.

For Phase 6 (token paste in nano), iTerm2 makes things easier because it has clear paste indication.

## File permissions

`chmod 600` works natively on macOS (HFS+, APFS support full POSIX permissions). No quirks like on WSL→Windows-mounted drives.

## Common macOS gotchas

| Symptom | Fix |
|---|---|
| `xcrun: error: invalid active developer path` | Install Xcode Command Line Tools: `xcode-select --install` |
| `meta` not found after install on Apple Silicon | brew installs to `/opt/homebrew/bin`, not `/usr/local/bin`. Check that `/opt/homebrew/bin` is in `$PATH` |
| Permission denied when running scripts | `chmod +x scripts/save-token.sh` first |
| Network errors during `brew install` | Behind a corporate proxy? Set `HTTPS_PROXY` env var |
| zsh complains about insecure directories on first run | `compaudit | xargs chmod g-w,o-w` to fix permissions on completion dirs |
