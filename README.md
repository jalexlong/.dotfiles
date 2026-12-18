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

Re-running a profile is safe. It checks every package for conflicts before it
changes anything. On a Mac, read [docs/macos.md](docs/macos.md) first.

## What's inside

| Package | Contents |
|---|---|
| `common` | bash aliases and functions, git, tmux, Vim, Neovim, SSH, `~/.profile.d`, small scripts in `~/.local/bin` |
| `kitty` | kitty config, themed to match COSMIC |
| `cosmic` | COSMIC Terminal settings, shortcuts and window rules |
| `macos` | the shell startup files that macOS doesn't ship |
| `local-ai` | Neovim autocomplete and chat through a local Ollama server (no profile; stowed by hand) |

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
- [Shell startup](docs/shell.md): how `~/.bashrc` and `~/.profile` load this repo, `PATH`, the prompt
- [Vim and Neovim](docs/editors.md): comment toggle, the LSP setup, `local-ai`
- [C projects with xmake](docs/c-projects.md)
- [tmux](docs/tmux.md): moving panes, sessions, layouts
- [COSMIC and kitty](docs/desktop.md): the `cosmic` package, fonts, default terminal
- [macOS](docs/macos.md)
- [Testing](docs/testing.md): shellcheck and CI
- [History](docs/history.md): how things used to be, and why they changed

## Rules

- **Symlinks only.** Packages are installed by
  [paperweight-os](https://github.com/jalexlong/paperweight-os)
  (`apt install paperweight-desktop`), so no apt logic goes here. The `macos`
  profile is the one exception, because a Mac has no paperweight-os.
- **Named packages only, never `stow .`.** Stow with `--no-folding`, as
  `./install.sh` does ([why](docs/stow.md#design)).
- **Keep `common` boring.** Machine-specific tweaks get their own package.

## License

MIT. See [LICENSE](LICENSE).
