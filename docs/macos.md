# macOS

The `macos` profile sets up both shells on a Mac:

- **bash 5** from Homebrew, the login shell. `/bin/bash` 3.2 is not supported.
- **zsh**, the macOS default, kept at parity

## Install

```bash
git clone https://github.com/jalexlong/.dotfiles "$HOME/.dotfiles"
cd "$HOME/.dotfiles"
./install.sh macos
```

In order, and only what is missing:

1. **Homebrew**, with its official installer. It asks for your password,
   waits for RETURN, and installs the Xcode Command Line Tools if needed.
2. **bash 5**. The installer then restarts itself in bash 5.
3. **The [Brewfile](../Brewfile)**: your terminal utilities (neovim, tmux, eza,
   fzf, zoxide, btop, gh and the rest), plus `stow` and `iproute2mac`, the
   macOS `ip` and `ss` (see below). It runs `brew bundle --no-upgrade`, so it
   installs only what is missing and upgrades nothing; `upall` upgrades.

Then it links the dotfiles, installs **tldr** with pipx, adds bash 5 to
`/etc/shells` (sudo), and makes it your login shell with `chsh`. Pass `--login-shell zsh` to make `/bin/zsh` the
login shell instead; both shells are configured either way. Re-running is
idempotent.

The Brewfile holds terminal tools only. Apps (casks) and build toolchains
(cmake, ninja, rustup, xmake, clangd, ESP-IDF's tools) stay per-machine
installs. The one cask is the terminal font, JetBrains Mono Nerd Font, the
family kitty and cosmic-term use on Linux; eza's icons need a Nerd Font.
The installer also sets Terminal.app's default profile to
**JetBrainsMonoNL Nerd Font Mono** at size 12, but only when that profile
uses a different font, so a second run keeps a size you changed. From
another terminal app, macOS asks once to let it control Terminal. Other
terminals (kitty, iTerm2) need the font picked in their own settings. Add a
line to the Brewfile to make a tool part of every Mac.

### tldr and `pipx ensurepath`

tldr is installed with `pipx install tldr`, after linking. pipx puts its
command links in `~/.local/bin`, which has to be the repo's linked folder by
then; if pipx created a real directory there first, stow would refuse to link
over it.

The installer puts `~/.local/bin` on PATH and then runs `pipx ensurepath`,
which finds it there and edits nothing. Run without that, ensurepath appends
an `export PATH=...` line to `~/.bashrc` and `~/.bash_profile`, which are
files in this repo on a Mac. `~/.profile.d/user-env.sh` adds `~/.local/bin`
at every login anyway.

## What goes where

| File | Owned by | Does |
|---|---|---|
| `~/.bash_profile` | `macos` | bash login: loads `~/.profile`, then `~/.bashrc` |
| `~/.bashrc` | `macos` | history, bash-completion (bash 5 only), aliases, functions, zoxide |
| `~/.zprofile` | `macos` | zsh login: runs `~/.profile` in sh emulation |
| `~/.zshrc` | `macos` | completion, the same aliases and functions, a matching prompt |
| `~/.profile` | patched | loads `~/.profile.d/*.sh` (same as Linux) |
| `~/.profile.d/homebrew.sh` | `common` | what `brew shellenv` sets: PATH, `HOMEBREW_PREFIX`, MANPATH |
| `~/.config/kitty/kitty.app.icns` | `macos` | kitty's icon, [whiskers](https://github.com/igrmk/whiskers) (see below) |

On Linux `~/.bashrc` is distro-owned and only patched. macOS ships no
`~/.bashrc`, so on a Mac the repo owns it.

Homebrew reaches both shells through one file. `~/.profile.d/homebrew.sh` runs
from `~/.profile`, which bash's login shell sources directly and zsh's login
shell sources from `~/.zprofile`. `~/.local/bin` still comes ahead of brew on
PATH.

Existing real files in those places are moved to
`~/.dotfiles-backup/<timestamp>/` before linking, not deleted.

### kitty's icon

The macos profile does not install kitty or link its config, but it links
the whiskers icon to `~/.config/kitty/kitty.app.icns`, so a kitty installed
by hand uses the same icon as on Linux (the license is in
`kitty.app.icns.LICENSE` next to it). kitty applies it at startup. The Dock
keeps its cached icon after kitty quits; to refresh that cache once:

```bash
rm /var/folders/*/*/*/com.apple.dock.iconcache; killall Dock
```

## zsh and the bash files

`~/.zshrc` sources `~/.bash_aliases` and `~/.bash_functions` as they are, then
redoes the parts that are bash-only:

- the prompt, which `.bash_aliases` writes with bash escapes
- `reload` and `refresh`, which source `~/.bashrc`
- `tlayout` completion, which zsh does natively instead

It also sets `no_nomatch`, because the shared functions expect bash's handling
of a glob that matches nothing.

## Network aliases

[iproute2mac](https://github.com/brona/iproute2mac) gives macOS an `ip` that
takes the same flags as Linux iproute2 (`-c`, `-br`, `-4`) and prints the same
layout, so the aliases are shared:

| Alias | Linux | macOS |
|---|---|---|
| `ip` | `ip -c` | same, via iproute2mac |
| `ipa` | `ip -br -4 addr` | same |
| `ipl` | `ip -br link` | same |
| `ipr` | `ip route` | same |
| `ports` | `ss -tulpn` | `lsof -nP -iTCP -sTCP:LISTEN` |
| `flushdns` | `sudo resolvectl flush-caches` | `dscacheutil` + `killall -HUP mDNSResponder` |
| `myip` | public IP from icanhazip.com | same |

Without iproute2mac, `ipa` and `ipl` fall back to functions that read
`ifconfig` and print the same brief layout, and `ipr` becomes
`netstat -rn -f inet`.

## No bash 3.2

`/bin/bash` on macOS is 3.2, from 2007, and SIP keeps it there. Nothing here
targets it:

- `./install.sh macos` starts under it on a fresh Mac, installs bash 5, and
  re-execs itself in bash 5 straight away.
- `~/.bash_profile` replaces any interactive `/bin/bash` login with Homebrew's
  bash before loading anything, for terminals or apps that hardcode `/bin/bash`.
- The shared files use bash 4+ features freely (`mapfile` in the completers).

bash-completion loads when `brew install bash-completion@2` is present.
