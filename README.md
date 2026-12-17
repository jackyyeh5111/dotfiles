# dotfiles

Personal dotfiles + provisioning scripts for a brand new machine:

- `setup.sh` — Debian/Ubuntu (apt)
- `setup.mac.sh` — macOS (Homebrew)

## Quickstart

```bash
git clone <this-repo-url> ~/dotfiles
cd ~/dotfiles

./setup.sh        # Debian/Ubuntu
./setup.mac.sh    # macOS
```

Both scripts are organized into one section per tool, check whether each tool
is already installed before doing work again (safe to re-run), and back up
(never delete) any existing config file before replacing it with a symlink.
If any step fails, the script prints exactly which step, command, and line
failed and stops — fix the issue and re-run it; completed steps are skipped
automatically.

## What `setup.sh` installs

- Base packages: python3/pip, vim, htop, tmux, git, openssh-server, build tools
- ripgrep, neofetch, fzf, bat, fd, xclip, astyle, eza
- zsh + oh-my-zsh + zsh-autosuggestions + fzf-tab
- starship prompt, zoxide
- Rust (rustup)
- virtualenvwrapper
- uv (official install script)
- just
- delta (release binary into `~/.local/bin`)
- ccache (apt) and mold (release build into `~/.local`); `.zshrc.linux`
  points CMake at ccache and sets `LDFLAGS=-fuse-ld=mold`
- Docker (official convenience script)
- Neovim (latest official release build, not the apt package)
- yazi (latest official release build)
- herdr
- Claude Code
- Symlinks all dotfiles into place (`.zshrc`, `.vimrc`, `.tmux.conf`,
  `starship.toml`, `ghostty.config`, `herdr_config.toml`, `nvim/`, `yazi/*`,
  `just/justfile` as `~/.justfile`)
- `git config --global core.editor nvim`, plus delta as git's pager
- Best-effort bootstrap of nvim plugins (`lazy.nvim`) and yazi plugins
  (`ya pkg install`)
- Claude Code config via `claude/skills/claude-setup/install.sh`: links
  settings, `CLAUDE.md`, keybindings, hooks, skills and mods into `~/.claude`,
  installs every enabled plugin, then checks it all. Re-run it (or ask Claude
  to use the `claude-setup` skill) after adding a skill or mod
- Codex config via `codex/install.sh`: links `config.toml`, `AGENTS.md`,
  `hooks.json`, hooks and command rules into `~/.codex`, plus shared skills
  into `~/.agents/skills`. Existing files are saved under `~/.codex/backups`.
  Both setup scripts and the post-merge hook run it; to run it yourself:
  `bash codex/install.sh`
- pi config via `pi/install.sh`: links `settings.json`, `open-tui.json`, `keybindings.json`,
  `codex/AGENTS.md` (shared with Codex), and any `AGENTS.md`,
  skills, prompts, extensions or themes added to `pi/` into `~/.pi/agent`.
  Pi also loads Codex's skills from `~/.agents/skills`.
  Existing files are saved under `~/.pi/agent/backups`. It then installs any
  missing `packages` from `settings.json` (never upgrades them), applies
  `pi/patches`, and ends with a check. It also sets a git filter that hides
  the machine state pi writes into `settings.json` (`deviceId`, changelog
  versions), so the file only shows as changed when the config does. Auth and sessions stay local: run
  `/login` in pi once per machine. Re-run it (or ask pi to use the `pi-setup`
  skill) after `pi update --extensions`, which drops the patches.
  pi itself is installed by hand: `curl -fsSL https://pi.dev/install.sh | sh`.
  The installer also installs the local highlight extension's dependencies.
  The `codex-soft` dark theme uses green inline code/paths, pink bold text,
  and blue headings/links. Run `/reload`, select `codex-soft` in `/settings`
  if needed, then use `/color-preview` to check the palette.
  Bold highlighting is display-only and only active with `codex-soft`.

Codex's shared settings live in `codex/`. Edit `codex/config.toml` for defaults,
then run `bash codex/install.sh` to apply them. The installer resolves the checkout
path and generates an ignored `codex/.local/config.toml`, which `~/.codex/config.toml`
links to. Project trust, hook trust and new command approvals stay in `.local/`
on each machine. Shared command rules live in `codex/rules/default.rules`.
Instructions and hooks remain direct links to the checked-in files.
Authentication, sessions, caches, installed plugins and synced skills stay local.
Plugin selections are saved in `config.toml`; use Codex's `/plugins` to install
them on a new machine. Linux and macOS can use different home and checkout paths.

## Image paste from Mac to Linux

Start the Herdr client on the Mac, using the Linux host from your SSH config:

```zsh
herdr --remote memryx-jacky
# After loading .zshrc.mac, the shortcut is: hrr memryx-jacky
```

Copy a screenshot, focus the remote Codex prompt, and press **Ctrl+V**.
Herdr reads the Mac clipboard and transfers the image to the Linux pane on
demand. This avoids waiting for `ssh-clipboard` to synchronize the image before
Codex can paste it. An SSH session that launches `herdr` on Linux still depends
on that background clipboard sync. Use `--session <name>` for a named session.

## What `setup.mac.sh` installs

Same set, via Homebrew, minus what macOS already provides:

- Homebrew itself (and the Xcode Command Line Tools check that precedes it)
- Base packages: python3, git, tmux, vim, htop, wget
- ripgrep, fastfetch, fzf, bat, fd, astyle, eza
- oh-my-zsh + `zsh-autosuggestions` (the brew formula, which is what
  `.zshrc.mac` sources), plus `fzf-tab` as an oh-my-zsh custom plugin
- starship prompt, zoxide
- Rust (rustup, so `~/.cargo/env` exists for `.zshrc.mac`)
- virtualenvwrapper (brew formula, so it lands in `$(brew --prefix)/bin`)
- uv (official install script)
- just
- delta (`git-delta`)
- ccache, used by CMake via `.zshrc.mac` (no mold; it has no macOS build)
- Docker Desktop (cask)
- Neovim, yazi, herdr (brew), Claude Code (install script)
- Ghostty (cask — unlike Linux, it's automated here)
- VS Code (cask), plus the extensions listed in `vscode/extensions.txt`.
  Refresh the list with `code --list-extensions > vscode/extensions.txt`
- Symlinks all dotfiles into place, with `.zshrc.mac` as `~/.zshrc`
- Symlinks VS Code's `settings.json` and `keybindings.json` from `vscode/`
- `git config --global core.editor nvim`, plus delta as git's pager
- Best-effort bootstrap of nvim and yazi plugins

Differences from the Linux script, all deliberate:

- No zsh, build tools, curl/unzip/gpg or xclip — macOS ships zsh and the
  clipboard is `pbcopy`; compilers come from the Command Line Tools.
- No openssh-server — macOS has sshd built in, just toggled off.
- No `bat`→`batcat` / `fd`→`fdfind` renames, so no `~/.local/bin` shims.
- neofetch is gone from homebrew-core (archived upstream); `fastfetch`
  takes its place.
- The script warns at the end if `.zshrc.mac`'s hardcoded `/usr/local` paths
  or `/Users/jackyyeh` home directory don't match this machine (they don't on
  Apple Silicon).

## Manual steps

A few things are deliberately **not** automated because they're either
interactive, machine/version-specific, or risky to guess at:

- **Default shell** — if `chsh` didn't run automatically (e.g. non-interactive
  session), run:
  ```bash
  chsh -s $(command -v zsh)
  ```
  then log out and back in.

- **Docker group** (Linux) — `setup.sh` adds you to the `docker` group, but
  that only takes effect after you log out/in (or run `newgrp docker`).

- **Docker Desktop** (macOS) — `setup.mac.sh` installs the cask, but you must
  launch it once from `/Applications` before the `docker` CLI exists.

- **Remote Login** (macOS) — macOS ships sshd but leaves it off; enable it in
  System Settings → General → Sharing → Remote Login.

- **Go** — install from https://go.dev/dl/ (download the linux tarball and
  extract to `/usr/local/go`, matching the `PATH` entry already in
  `.zshrc.linux`).

- **Node.js** — install [nvm](https://github.com/nvm-sh/nvm), then:
  ```bash
  nvm install --lts
  ```
  Note: `.zshrc.linux` also has a hardcoded `PATH` entry pointing at a
  specific past node version directory — harmless if it doesn't exist, just
  update it to match whatever `nvm` installs if you want `node`/`npm` always
  on `PATH` without loading nvm.

- **Codex CLI** — install per OpenAI's current instructions for the Codex
  CLI; left out here since the install method changes independently of this
  repo.

- **Ghostty (terminal app)** — Linux only: install via your distro's package
  manager, snap, or from https://ghostty.org/download; `setup.sh` only
  symlinks `ghostty.config` into `~/.config/ghostty/config`. On macOS
  `setup.mac.sh` installs the cask for you.

- **SSH key for GitHub** — generate one and add it to your GitHub account if
  you'll be pushing over SSH:
  ```bash
  ssh-keygen -t ed25519 -C "your_email@example.com"
  ```

- **First nvim launch** — `setup.sh` best-effort bootstraps plugins headlessly;
  if that step warned, just open `nvim` once and let `lazy.nvim` finish, then
  Mason will install LSP servers as configured in `nvim/lua/plugins.lua`.
