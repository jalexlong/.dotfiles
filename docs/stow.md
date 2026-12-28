# How the repo works

Stow packages, tree folding, applying by hand, and fixing conflicts.

## Repo layout

Each top-level directory is a Stow package. Its contents mirror `$HOME`.

```text
.dotfiles/
├── install.sh                    # ./install.sh base | popos | macos
├── Brewfile                      # macos: terminal utilities for brew bundle
├── scripts/                      # apply-*.sh per profile, install-packages.sh, _stow-lib.sh,
│                                 #   ensure-shell-loaders.sh, test-fresh-install.sh
├── packages/                     # apt and upstream tool lists (docs/packages.md)
├── docs/
│
├── common/                       # every profile
│   ├── .bash_aliases  .bash_functions  .gitconfig  .tmux.conf  .vimrc
│   ├── .config/btop/  .config/gh/
│   ├── .config/nvim/             # init.vim (sources ~/.vimrc), plugin/*.lua, nvim-pack-lock.json
│   ├── .config/tmux/layouts/     # tlayout layouts
│   ├── .profile.d/*.sh           # POSIX, sourced by ~/.profile
│   ├── .ssh/config  .ssh/config.d/10-github.conf
│   ├── .local/bin/               # border-test, cellsize, qanba-xinput, tmux-move-pane
│   ├── .local/share/backgrounds/
│   └── .xmake/templates/         # C and C++ project templates
│
├── kitty/.config/kitty/          # kitty.conf, cosmic-dark.conf
├── cosmic/.config/cosmic/        # CosmicTerm, Shortcuts, WindowRules (folded on purpose)
├── macos/                        # .bash_profile .bashrc .zprofile .zshrc,
│                                 # kitty's icon (.config/kitty/kitty.app.icns)
├── local-ai/.config/nvim/        # in no profile; stowed by hand
└── android-bridge/.local/bin/    # droid; in no profile; stowed by hand
```

## Design

Each top-level directory such as `common`, `kitty`, and `cosmic` mirrors paths relative to `$HOME`.

For example:

```text
.dotfiles/common/.bash_aliases
```

stows to:

```text
~/.bash_aliases
```

Do not run:

```bash
stow .
```

Use named packages only.

Stow links a whole directory when nothing else is in it yet ("tree folding").
That is wrong for any directory a program also writes its own data into
(`~/.config`, `~/.local`, `~/.ssh`, `~/.xmake`), because the data would land
in this repo. `scripts/_stow-lib.sh` stows with `--no-folding`, so directories
are always real and only the files tracked here are linked inside them. If you
run stow by hand, pass `--no-folding` too.

The one exception is `cosmic`, which must fold (see [The `cosmic` package](desktop.md#the-cosmic-package)).
It is listed in `FOLDING_PACKAGES` in `_stow-lib.sh` and is stowed
without `--no-folding`.

## Applying packages by hand

Dry-run a package:

```bash
stow -n -v -d "$HOME/.dotfiles" -t "$HOME" common
stow -n -v -d "$HOME/.dotfiles" -t "$HOME" kitty
stow -n -v -d "$HOME/.dotfiles" -t "$HOME" cosmic
```

Apply or restow a package manually:

```bash
stow -v -S -d "$HOME/.dotfiles" -t "$HOME" common
stow -v -R -d "$HOME/.dotfiles" -t "$HOME" common
```

Use `-S` for normal installs. Use `-R` when cleaning up and recreating symlinks.

## Troubleshooting

### Stow reports a conflict

```text
existing target is neither a link nor a directory
```

A real file already sits where Stow wants a symlink. Back it up first:

```bash
mv ~/.tmux.conf ~/.tmux.conf.backup
```

Then re-run the apply script.

### Unfolding a machine stowed before `--no-folding`

Needed until every machine is unfolded (see [History](history.md#stow-folded-directories-until-0bd0efa)).
A machine first stowed before commit `0bd0efa` has folded links like
`~/.local -> .dotfiles/common/.local`, and its programs' data is sitting inside
the repo. Restowing fails with `source is an absolute symlink` (pipx's links)
or other conflicts. Fix it once per machine. `cosmic` is left alone: its app
directories are meant to stay folded.

```bash
cd ~/.dotfiles && git pull --ff-only
PKGS="common kitty"    # the packages this machine stows, minus cosmic; add
                       # local-ai if it is stowed here
                       # (on the Mac: PKGS="common macos")

# 1. Look first: local data inside the repo, and the folded links.
git status --porcelain --ignored -- $PKGS
find ~ -maxdepth 4 -type l -lname '*.dotfiles/*' -not -path "$HOME/.config/cosmic/*" \
    -exec test -d {} \; -print

# 2. Move that data out to a holding folder. Sockets (the ssh-agent's) are
#    invisible to git, so their folders are added by hand.
HOLD=~/.dotfiles-unfold-$(date +%Y%m%d-%H%M%S); mkdir -m 700 "$HOLD"
{ git status --porcelain --ignored --untracked-files=normal -- $PKGS \
    | grep -E '^(\?\?|!!) ' | cut -c4- | sed 's|/$||'
  find $PKGS -type d -empty
  find $PKGS -type s -exec dirname {} \;
} | sort -u > "$HOLD/.moved-list"
cat "$HOLD/.moved-list"    # check it before moving
while IFS= read -r p; do
  [ -e "$p" ] || [ -L "$p" ] || continue
  mkdir -p "$HOLD/$(dirname "$p")" && mv "$p" "$HOLD/$p"
done < "$HOLD/.moved-list"

# 3. Remove the folded links (rm on a link leaves the repo alone), then
#    apply as usual.
find ~ -maxdepth 4 -type l -lname '*.dotfiles/*' -not -path "$HOME/.config/cosmic/*" \
    -exec test -d {} \; -print -exec rm {} \;
./install.sh popos
# if local-ai is in PKGS, restow it too (no profile applies it):
# stow --no-folding -R -d ~/.dotfiles -t ~ local-ai

# 4. Move the data back into the now-real folders.
while IFS= read -r p; do
  src="$HOLD/$p"; [ -e "$src" ] || [ -L "$src" ] || continue
  dst="$HOME/${p#*/}"    # strip the package name
  if [ -e "$dst" ] || [ -L "$dst" ]; then echo "SKIP exists: $dst"; continue; fi
  mkdir -p "$(dirname "$dst")" && mv "$src" "$dst"
done < "$HOLD/.moved-list"
chmod 700 ~/.ssh

# 5. Check, then clean up. This only removes empty folders: if anything was
#    skipped above, rmdir refuses and the file stays in $HOLD for you to place.
git status --porcelain --ignored -- $PKGS    # should list nothing
rm "$HOLD/.moved-list"
find "$HOLD" -depth -type d -empty -delete
[ -d "$HOLD" ] && echo "left behind in $HOLD:" && find "$HOLD" -mindepth 1
```
