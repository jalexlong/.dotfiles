# .dotfiles

My personal config for bash, Vim/Neovim, tmux, kitty and the COSMIC desktop,
linked into `$HOME` with [GNU Stow](https://www.gnu.org/software/stow/).
It runs on Pop!_OS and other Debian-based systems, and on macOS.

## Install

```bash
git clone https://github.com/jalexlong/.dotfiles ~/.dotfiles
cd ~/.dotfiles
./install.sh popos
```

| Profile | For | Packages |
|---|---|---|
| `base` | Any machine: shell, editor, tmux | `common` |
| `popos` | Pop!_OS / COSMIC desktop | `common`, `kitty`, `cosmic` |
| `macos` | A Mac (also installs Homebrew, bash 5 and the [Brewfile](Brewfile)) | `common`, `macos` |

To update a machine:

```bash
cd ~/.dotfiles && git pull --ff-only && ./install.sh popos
```

Each profile also installs the tools the config uses: apt packages, plus a few
tools from upstream releases where apt's version is too old
([docs/packages.md](docs/packages.md)). `--no-packages` only links.

Re-running a profile is safe: it links only what changed and installs only what
is missing. On a Mac, read [docs/macos.md](docs/macos.md) first.

## What's inside

| Package | Contents |
|---|---|
| `common` | bash aliases and functions, git, tmux, Vim, Neovim, SSH, `~/.profile.d`, small scripts in `~/.local/bin` |
| `kitty` | kitty config, themed to match COSMIC |
| `cosmic` | COSMIC Terminal settings, shortcuts and window rules |
| `macos` | the shell startup files that macOS doesn't ship, and kitty's icon |
| `local-ai` | Neovim autocomplete and chat through a local Ollama server (no profile; stowed by hand) |
| `android-bridge` | `droid`: text, mirror, type on and copy files to an Android phone over USB (no profile; stowed by hand) |

A few everyday commands it adds:

```text
upall          update everything: apt or pacman, Homebrew, flatpak, tldr
pullall        fetch and fast-forward every git repo in ~/Code
reload         reload the shell config (refresh also clears the screen)
please, pls    re-run the last command with sudo
tlayout        open a saved tmux layout
cacheclean     empty ~/.cache, after showing its size and asking
```

## Docs

- [How the repo works](docs/stow.md): packages, folding, applying by hand, fixing conflicts
- [Packages](docs/packages.md): what `./install.sh` installs, from where, and how downloads are checked
- [Shell startup](docs/shell.md): how `~/.bashrc` and `~/.profile` load this repo, `PATH`, the prompt
- [Vim and Neovim](docs/editors.md): comment toggle, the LSP setup, `local-ai`
- [Android phone over USB](docs/android.md): the `android-bridge` package and `droid`
- [C projects with xmake](docs/c-projects.md)
- [tmux](docs/tmux.md): moving panes, sessions, layouts
- [COSMIC and kitty](docs/desktop.md): the `cosmic` package, fonts, default terminal
- [Git identity](docs/identity.md): `sp3ctr` in Forgejo repos, my name elsewhere
- [Security key](docs/security-key.md): the Ledger Nano S Plus as an OpenPGP card
- [macOS](docs/macos.md)
- [Testing](docs/testing.md): shellcheck, CI and the fresh-install container test
- [History](docs/history.md): how things used to be, and why they changed

## Rules

- **Install only what the config uses.** Each tool in `packages/` is there
  because an alias, function or config file needs it. Desktop and system setup
  belongs elsewhere.
- **Named packages only, never `stow .`.** Stow with `--no-folding`, as
  `./install.sh` does ([why](docs/stow.md#design)).
- **Keep `common` boring.** Machine-specific tweaks get their own package.

## License

MIT. See [LICENSE](LICENSE).
