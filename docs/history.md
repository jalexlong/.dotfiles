# History

How things used to be, and the problems that shaped the current setup. Nothing
here describes how the repo works today; the other pages do.

## Removed profiles and apt scripts

The `sway` and `chromebook` profiles were removed. Those desktops are owned by
`paperweight-skel` and `paperweight-chromebook` now.

The repo also used to install apt packages through `scripts/packages-*.sh`.
That moved to [paperweight-os](https://github.com/jalexlong/paperweight-os)
(`apt install paperweight-desktop`), and for a while the rule was "symlinks
only, no apt logic here".

That only held on paperweight machines: on Pop!_OS and `base` machines nothing
installed the tools the config uses. On 2026-12-17 package installation came
back per profile, scoped to those tools (`packages/`, see
[Packages](packages.md)). paperweight-os is a separate project: a Debian Sway
desktop for the Chromebook, which also installs packages and default config
(`paperweight-skel`) on the machines it targets.

## Stow folded directories until `0bd0efa`

Stow used to run with its default tree folding, so a directory with nothing
else in it was linked whole, such as `~/.local -> .dotfiles/common/.local`.
Every program that later wrote there (nvim and zoxide state, pipx links, SSH
keys and `known_hosts`, the ssh-agent socket) wrote into this repo, and each
one needed its own `.gitignore` line. Commit `0bd0efa` switched to
`--no-folding`, keeping folding only for `cosmic`.

Machines stowed before that need unfolding once:

| Machine | Unfolded |
|---|---|
| apollo (desktop) | 2026-12-17 |
| Pop!_OS laptop | not yet, see `TODO.md` |

The procedure is in [How the repo works](stow.md#unfolding-a-machine-stowed-before---no-folding).
On apollo the only local data inside the repo was the homelab SSH config,
`~/.ssh/config.d/20-homelab.conf`. Git ignores it, so it shows only with
`git status --ignored`.

## `$PATH` held the same directories many times

`~/.bashrc` is sourced more than once per login, and it prepended
`~/.cargo/bin` without checking. `$PATH` ended up with `~/.local/bin` in it six
times and `~/.cargo/bin` four times. That is why `ensure-shell-loaders.sh`
guards the cargo line and `user-env.sh` runs `path_dedupe` (see
[Shell startup](shell.md#the-cargo-path-guard)).

## Only the first local aliases file loaded

The aliases file loaded optional extras with `source ~/.local/aliases/*`. But
`source` takes one file and passes the remaining words to it as arguments, so
only the first file ever loaded. With an empty directory, the literal glob made
`source` fail at startup instead. `bash -n` passed the whole time. It is now a
loop, and this is why CI runs shellcheck (see [Testing](testing.md)).

## Plugin-heavy Neovim setups

Earlier Neovim configs used many plugins and became hard to follow. The
current `plugin/ide.lua` uses only what Neovim has built in, with no plugin
manager (see [Vim and Neovim](editors.md#neovim-as-an-ide-pluginidelua)).
