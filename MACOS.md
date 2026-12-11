# macOS

The `macos` profile sets up both shells on a Mac:

- **bash 5** from Homebrew, the login shell. `/bin/bash` 3.2 is not supported.
- **zsh**, the macOS default, kept at parity

## Install

```bash
# 1. Homebrew, if it is not there yet (the installer will not do this for you)
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# 2. dotfiles
git clone https://github.com/jalexlong/.dotfiles "$HOME/.dotfiles"
cd "$HOME/.dotfiles"
./install.sh macos
```

This installs Homebrew's bash 5 and `stow` if they are missing, adds bash 5 to
`/etc/shells` (sudo), and makes it your login shell with `chsh`. Pass
`--login-shell zsh` to make `/bin/zsh` the login shell instead; both shells are
configured either way. Re-running is idempotent.

Apart from `bash` and `stow`, the installer installs no packages.

## What goes where

| File | Owned by | Does |
|---|---|---|
| `~/.bash_profile` | `macos` | bash login: loads `~/.profile`, then `~/.bashrc` |
| `~/.bashrc` | `macos` | history, bash-completion (bash 5 only), aliases, functions, zoxide |
| `~/.zprofile` | `macos` | zsh login: runs `~/.profile` in sh emulation |
| `~/.zshrc` | `macos` | completion, the same aliases and functions, a matching prompt |
| `~/.profile` | patched | loads `~/.profile.d/*.sh` (same as Linux) |
| `~/.profile.d/homebrew.sh` | `common` | `brew shellenv`: PATH, `HOMEBREW_PREFIX`, MANPATH |

On Linux `~/.bashrc` is distro-owned and only patched. macOS ships no
`~/.bashrc`, so on a Mac the repo owns it.

Homebrew reaches both shells through one file. `~/.profile.d/homebrew.sh` runs
from `~/.profile`, which bash's login shell sources directly and zsh's login
shell sources from `~/.zprofile`. `~/.local/bin` still comes ahead of brew on
PATH.

Existing real files in those four places are moved to
`~/.dotfiles-backup/<timestamp>/` before linking, not deleted.

## zsh and the bash files

`~/.zshrc` sources `~/.bash_aliases` and `~/.bash_functions` as they are, then
redoes the parts that are bash-only:

- the prompt, which `.bash_aliases` writes with bash escapes
- `reload` and `refresh`, which source `~/.bashrc`
- `tlayout` completion, which zsh does natively instead

It also sets `no_nomatch`, because the shared functions expect bash's handling
of a glob that matches nothing.

## No bash 3.2

`/bin/bash` on macOS is 3.2, from 2007, and SIP keeps it there. Nothing here
targets it:

- `./install.sh macos` starts under it on a fresh Mac, installs bash 5, and
  re-execs itself in bash 5 straight away.
- `~/.bash_profile` replaces any interactive `/bin/bash` login with Homebrew's
  bash before loading anything, for terminals or apps that hardcode `/bin/bash`.
- The shared files use bash 4+ features freely (`mapfile` in the completers).

bash-completion loads when `brew install bash-completion@2` is present.
