# Packages

`./install.sh base` and `./install.sh popos` link the config, then install the
tools it uses. The Mac does the same job with Homebrew and the
[Brewfile](../Brewfile) (see [macOS](macos.md)).

```bash
./install.sh popos                 # link, then install what is missing
./install.sh popos --no-packages   # link only
./install.sh popos --no-recommends # lean: apt skips recommended packages
```

## What gets installed

Everything is listed in `packages/`:

| File | Profiles | Installed with |
|---|---|---|
| `apt-base.txt` | base, popos | apt |
| `apt-popos.txt` | popos | apt |
| `upstream.txt` | per line | the project's GitHub releases, or `uv tool install` |

To add a tool, add a line to the right file. An apt package needs nothing
else. An upstream tool also needs a recipe in `scripts/install-packages.sh`
(which release file to pick, and where to unpack it).

## apt

Only packages that are not installed yet are installed, and apt shows the list
and asks before it installs anything. Upgrades stay apt's job (`upall`).

apt installs recommended packages too, which is the default here.
`--no-recommends` passes `--no-install-recommends` to apt for a lean install,
at the cost of optional extras. The difference is large on a bare system:
on a minimal Ubuntu 24.04, `popos` pulls in about 400 packages (1.8 GB), mostly
the LLVM toolchain behind `clangd-19` and the codecs behind `ffmpeg`. A desktop
already has most of them. It only affects what is installed in that run, not
packages already on the machine.

A package this distro does not carry is skipped with a warning, so the lists
can name packages that only Ubuntu or only Debian has (`unrar` is non-free on
Debian, for example).

## Upstream releases

Some tools have no usable apt version:

| Tool | Why not apt | Where it goes |
|---|---|---|
| Neovim | Ubuntu 24.04 has 0.9; `ide.lua` needs 0.11 | `~/.local/nvim`, linked into `~/.local/bin` |
| kitty | apt's 0.32 has no blur on COSMIC (needs 0.46) | `~/.local/kitty.app`, plus desktop entries |
| shellcheck | apt's 0.9 passes code CI rejects | `~/.local/bin`, pinned to CI's version |
| fastfetch | not in Ubuntu 24.04 (apt is used where the distro has it) | the GitHub `.deb`, installed with apt |
| delta | not in Ubuntu 22.04 or Debian 12 (apt is used where the distro has it) | `~/.local/bin/delta` |
| xmake | apt's 2.8 is too old | `~/.local/bin/xmake` (the portable cosmocc build) |
| tealdeer (`tldr`) | old in apt | `~/.local/bin/tldr` |
| JetBrains Mono Nerd Font | not packaged | `~/.local/share/fonts/JetBrainsMonoNerd` |
| uv | not packaged | `~/.local/bin` |
| ruff, basedpyright, yt-dlp | apt's are old (its yt-dlp is from 2024 and breaks) | `uv tool install` |

`./install.sh` installs a tool when it is missing, or older than the `min`
column in `upstream.txt`. A good enough copy from anywhere else (apt, cargo,
a PPA) is left alone.

On a new machine, `~/.local/bin` is not on PATH until you log in again (the
login shell adds it only if it already exists). The installer adds it to its
own PATH, so it finds what it installed; open a new login shell, or log out
and back in, to use the tools.

### Checking downloads

GitHub records a SHA-256 for every release file. The installer downloads the
latest release over HTTPS and checks the file against that hash before it
unpacks anything; a mismatch deletes the file and stops that tool. A release
file without a recorded hash is refused, not installed unverified. A download
that stalls (under 1 KB/s for a minute) is stopped and tried again, up to three
times.

This catches a corrupted or tampered download. It does not protect against a
compromised upstream project; only pinning exact versions and hashes in this
repo would, at the cost of bumping every tool by hand. shellcheck is the one
pinned tool: it reads the version and hash from CI's workflow, so a local run
flags exactly what CI flags.

## Updating

`upall` runs `scripts/install-packages.sh --upgrade`, which updates the upstream
tools this installer put in place (found at the paths above), then runs
`uv tool upgrade --all`. Tools from anywhere else are not touched. shellcheck
moves only when CI's pin moves.

Try it without changing anything:

```bash
~/.dotfiles/scripts/install-packages.sh --upgrade --dry-run
~/.dotfiles/scripts/install-packages.sh popos --dry-run
```

GitHub allows 60 unauthenticated API requests an hour per IP address, and a run
uses about one per tool. A run that hits the limit says so; wait and re-run.

## Not covered

Language toolchains stay per-machine: rustup (`rustup component add
rust-analyzer clippy rustfmt`), cmake and ninja, ESP-IDF. So do `ytfzf`,
`unimatrix` and `tock`: their aliases fall back to what is installed
(`cmatrix`, `tty-clock`).
