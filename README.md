# .dotfiles

Personal dotfiles managed with GNU Stow.

This repo is organized around small, composable packages instead of one giant machine-specific setup. The goal is to keep a clean base configuration that works across Debian-based systems and macOS, then layer optional profiles on top.

## Scope

This repo installs **symlinks only**.

Package installation and system-wide config deployment moved to [paperweight-os](https://github.com/jalexlong/paperweight-os) and are handled by `apt install paperweight-desktop`. The `scripts/packages-*.sh` files that used to live here are gone and are not coming back. Do not re-add apt logic to `install.sh`.

What stays here is per-user configuration that Stow links into `$HOME`.

The one exception is the `macos` profile. A Mac has no paperweight-os, so it installs Homebrew if it is missing, then bash 5 and the terminal utilities in the [Brewfile](Brewfile), and tldr through pipx. See [MACOS.md](MACOS.md).

## Current profiles

| Profile | Purpose | Applies |
|---|---|---|
| `base` | Minimal shell/editor/tmux setup | `common` |
| `popos` | Pop!_OS / COSMIC laptop | `common`, `kitty`, `cosmic` |
| `macos` | Mac: bash 5 as login shell, zsh at parity, Homebrew in both | `common`, `macos` |

The `sway` and `chromebook` profiles were removed. Those desktops are owned by `paperweight-skel` and `paperweight-chromebook` now.

## Repo layout

```text
.dotfiles/
├── README.md
├── MACOS.md                      # the macos profile
├── Brewfile                      # macos: terminal utilities for brew bundle
├── LICENSE
├── .gitignore
├── install.sh
├── .github/workflows/
│   └── shellcheck.yml
├── scripts/
│   ├── _stow-lib.sh
│   ├── apply-base.sh
│   ├── apply-macos.sh
│   ├── apply-popos.sh
│   └── ensure-shell-loaders.sh
│
├── common/
│   ├── .bash_aliases
│   ├── .bash_functions
│   ├── .gitconfig
│   ├── .tmux.conf
│   ├── .vimrc
│   ├── .config/nvim/
│   │   ├── init.vim                # sources ~/.vimrc
│   │   └── plugin/ide.lua          # language servers, completion, format on save
│   ├── .config/tmux/layouts/dash.tmux
│   ├── .xmake/templates/           # xmake project templates (C, C++)
│   ├── .profile.d/
│   │   ├── astro-env.sh
│   │   ├── homebrew.sh             # brew shellenv, wherever brew is installed
│   │   ├── npm-env.sh
│   │   ├── rust.sh
│   │   ├── user-env.sh
│   │   └── wayland.sh              # Linux only
│   ├── .ssh/config
│   └── .local/bin/
│       ├── border-test
│       ├── cellsize
│       ├── qanba-xinput
│       └── tmux-move-pane
│
├── kitty/
│   └── .config/kitty/
│       ├── kitty.conf
│       └── cosmic-dark.conf      # colors and blur to match cosmic-term
│
├── cosmic/
│   └── .config/cosmic/
│       ├── com.system76.CosmicTerm/v1/
│       └── com.system76.CosmicSettings.Shortcuts/v1/
│
├── macos/                        # shell startup files macOS does not ship
│   ├── .bash_profile
│   ├── .bashrc
│   ├── .zprofile
│   └── .zshrc
│
└── local-ai/                     # in no profile; stowed by hand
    └── .config/nvim/
        ├── plugin/local_ai.lua
        └── lua/local_complete.lua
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

The one exception is `cosmic`, which must fold (see "The `cosmic` package"
below). It is listed in `FOLDING_PACKAGES` in `_stow-lib.sh` and is stowed
without `--no-folding`.

## Install

```bash
git clone https://github.com/jalexlong/.dotfiles "$HOME/.dotfiles"
cd "$HOME/.dotfiles"
./install.sh popos
```

If the repo already exists:

```bash
cd "$HOME/.dotfiles"
git pull --ff-only
./install.sh popos
```

On a Mac (it installs Homebrew first if it is missing):

```bash
git clone https://github.com/jalexlong/.dotfiles "$HOME/.dotfiles"
cd "$HOME/.dotfiles"
./install.sh macos    # asks for your password for Homebrew, /etc/shells and chsh
```

Applying a profile is idempotent. Re-run it after a pull to pick up newly added packages.

The apply scripts dry-run every package before touching anything, so a conflict in the last package will not leave the first few half-applied.

## The `cosmic` package

This package tracks COSMIC Terminal's settings and the COSMIC shortcut that decides which terminal `Super+T` opens.

COSMIC stores config as one file per key under a versioned directory:

```text
~/.config/cosmic/com.system76.CosmicTerm/v1/font_name
~/.config/cosmic/com.system76.CosmicTerm/v1/font_size
```

Stow folds each app directory into a **single directory symlink**, not per-file symlinks:

```text
~/.config/cosmic/com.system76.CosmicTerm -> ../../.dotfiles/cosmic/.config/cosmic/com.system76.CosmicTerm
```

That is deliberate. `cosmic-config` saves a setting by writing a temp file and renaming it over the old one. A rename over a *per-file* symlink replaces the link with a regular file and silently detaches that key from this repo. With the directory linked instead, the rename lands inside the repo, so changes made in COSMIC Settings show up as an ordinary `git diff`.

Check for detachment with:

```bash
ls -la ~/.config/cosmic/ | grep -i cosmic
```

Both entries must be symlinks. If one became a real directory, re-link it:

```bash
rm -rf ~/.config/cosmic/com.system76.CosmicTerm
stow -v -R -d "$HOME/.dotfiles" -t "$HOME" cosmic
```

### Font choice is load-bearing

`font_name` is `JetBrainsMonoNL Nerd Font Mono` rather than a Meslo variant for a specific reason.

cosmic-term renders box-drawing characters from the font. It does not synthesize them. Its line box measures 1.600 em, and no installed Nerd Font ships a `U+2502` glyph that tall, so tmux pane borders always show a sub-pixel seam:

| font | `│` glyph height | gap in a 16 px cell |
|---|---|---|
| MesloLGS NFM | 1.274 em | 3.26 px per row |
| JetBrainsMonoNL NFM | 1.520 em | 0.80 px per row |

JetBrains Mono is the least-bad option there. It is not a fix; the deficit is a fixed 5% of the line box, so no font size scales it away.

kitty draws box-drawing characters itself (`kitty/fonts/box_drawing.py` fills rows `0..cell_height` at full opacity), so its borders are seamless at any font and size. That is why kitty is the default terminal.

Two tools in `common/.local/bin` exist for diagnosing this:

```bash
border-test    # renders what tmux draws borders with; look for a seam
cellsize       # reports cell geometry and which fonts seam, in pixels
```

Run `cellsize` outside tmux. Inside tmux you measure tmux's grid, not the terminal's, and tmux reports no pixel dimensions.

## The `local-ai` package

Neovim autocomplete and chat backed by a local Ollama server. It only works on
a machine with the GPU and the models, so it belongs to **no profile** and
`./install.sh` never applies it. Stow it by hand on that machine:

```bash
# --no-folding, like ./install.sh: otherwise ~/.config/nvim/lua becomes a
# directory link and nvim state written there lands in this repo
stow -v -S --no-folding -d "$HOME/.dotfiles" -t "$HOME" local-ai
```

Nothing in `common` refers to it. Neovim loads `plugin/local_ai.lua` on its
own, so on a machine without the package there is no plugin, no mapping and no
request going out.

Stowing it next to `common` makes Stow unfold `~/.config/nvim` and
`~/.config/nvim/plugin`: they become real directories holding per-file links
from both packages (`plugin/ide.lua` from `common`, `plugin/local_ai.lua`
from here). That is expected. Re-running `./install.sh popos` afterwards keeps
both sets of links.

What it expects on the machine:

| | |
|---|---|
| Ollama on `127.0.0.1:11434` | not reachable from the network |
| `qwen2.5-coder:3b-base` | fill-in-the-middle model for suggestions |
| `defiant-fable-8k` | chat model, an 8K-context copy of `defiant-fable` so it shares the GPU with the one above |

Keys and commands, in insert mode unless noted:

```text
Tab                    pick the completion-menu item if the menu is open, else
                       accept the grey suggestion, else a plain Tab
M-]                    ask for a suggestion now
M-e                    dismiss it
:LocalCompleteToggle   turn suggestions on or off
:LocalChat [model]     chat in a side split
```

It is a small local plugin rather than minuet-ai.nvim or llama.vim because it
was written for Neovim 0.9, which those do not support, and it talks to Ollama
rather than a llama.cpp server. It runs on 0.9 and 0.13.

To remove it from a machine:

```bash
stow -v -D -d "$HOME/.dotfiles" -t "$HOME" local-ai
```

## Vim and Neovim

`common/.vimrc` is shared: Neovim's `init.vim` sources it, so everything in it
works in both editors. Neovim-only features live in `.config/nvim/plugin/`,
which Vim never reads.

### Ctrl+/ toggles comments (both editors)

Works like VS Code's "Toggle Line Comment", in normal mode (`3 Ctrl+/` for
three lines), visual mode and insert mode, or as `:'<,'>ToggleComment`.

- Uses VS Code's comment marker for the language, from a table of about 100
  filetypes in `.vimrc` (`//` for C, C++, Rust, Go, Java, JS/TS; `#` for
  Python, shell, Ruby, YAML; `--` for Lua and SQL; and so on). Vim's own
  `'commentstring'` is only the fallback, because Vim 9.1 uses `/* */` for C.
- Uncomments when every non-blank line is already commented, otherwise
  comments them all.
- Puts the marker at the block's indentation plus one space, skips blank
  lines, keeps the cursor on the same character, undoes in one step.
- CSS and HTML have no line comments, so each line is wrapped in
  `/* */` or `<!-- -->`.

Terminals and tmux send Ctrl+/ as Ctrl+_ (the same byte), so `<C-_>` is the
mapping that does the work; `<C-/>` is mapped too for Neovim in kitty.

To add or change a language, edit the table at the top of that section of
`.vimrc`.

### Neovim as an IDE: `plugin/ide.lua`

Completion as you type, errors inline, go-to-definition, rename, quick fixes
and format on save, through language servers. It uses only what Neovim has
built in (0.11 or newer: `vim.lsp.config`, `vim.lsp.completion`,
`vim.diagnostic`), so there is **no plugin manager and no plugins** to update.
That is deliberate, after earlier setups with many plugins became hard to
follow. LazyVim and Mason were considered and skipped: LazyVim replaces the
config with its own, and Mason installs a second copy of every tool.

Each language's tools come from that language's own installer, so the
terminal and Neovim use the same `ruff`, `cargo` and `clangd`. The file skips
any server that is not installed, so it is safe on a machine without them.
These are per-machine installs, not done by `install.sh`:

| Language | Server | Install |
|---|---|---|
| Python | `ruff` (lint, format, imports) + `basedpyright` (completion, types) | [uv](https://docs.astral.sh/uv/), then `uv tool install ruff basedpyright` |
| Rust | `rust-analyzer`, clippy on save | `rustup component add rust-analyzer clippy rustfmt` |
| C / C++ | `clangd` with clang-tidy | `sudo apt install clangd-19 clang-format-19 clang-tidy-19` |

Notes on the choices:

- Python formatting goes through ruff only, so saving gives the same result
  as `ruff format`. basedpyright runs at `standard` type checking rather than
  its stricter default, and leaves import sorting to ruff.
- clangd is found as `clangd`, `clangd-19` or `clangd-18`, since Debian adds
  the version suffix. It needs `compile_commands.json` in the project root to
  know include paths and flags; the xmake templates below write it.
- Formatting support is checked at save time, not when a server attaches,
  because ruff announces it only after it starts.

Keys (Neovim defaults unless marked `*`):

```text
completion menu   opens as you type; Tab or Enter picks, C-e closes,
                  C-n / C-p move, * C-Space opens it by hand
K                 hover docs                 * gd    go to definition
grr               references                   gri   go to implementation
grn               rename                       gra   code actions (quick fixes)
gO                symbols in this file         C-s   signature help (insert)
]d / [d           next / previous error      * Space e   show the error in a float
* :Format         format now                 * :FormatOnSaveToggle
```

`:checkhealth vim.lsp` shows which servers are running for the current file.

Keeping the tools current:

```bash
uv self update && uv tool upgrade --all
rustup update
```

clangd updates with apt.

## C projects with xmake

[xmake](https://xmake.io) is a build tool for C and C++ that works like cargo
or uv: one tool to create, build, run and pull in libraries. It also writes
`compile_commands.json`, which clangd needs.

```bash
xmake create -l c hello      # -l c++ for C++
cd hello
xmake                        # build
xmake run                    # run
xmake f -m debug && xmake    # debug build
```

`common/.xmake/templates/{c,c++}/console` replaces xmake's built-in `console`
template, because xmake looks in `~/.xmake/templates` before its own. So the
command above needs no `-t` flag and every new project gets:

- `add_rules("plugin.compile_commands.autoupdate", {outputdir = "."})`, which
  rewrites `compile_commands.json` on every build, so clangd in Neovim always
  matches the project's flags
- `set_warnings("all", "extra")` (`-Wall -Wextra`)
- a short cheat sheet of commands at the top of `xmake.lua`
- a `.gitignore` for `build/`, `.xmake/` and `compile_commands.json`

Using a library, for example zlib:

```lua
add_requires("zlib")          -- top of xmake.lua

target("hello")
    add_packages("zlib")      -- inside the target
```

To use xmake's built-in template for one project, temporarily rename
`~/.dotfiles/common/.xmake/templates/c/console`.

xmake is a per-machine install too. On Pop!_OS 24.04, apt's xmake is 2.8.7
and the regular 3.x Linux build needs a newer glibc than 24.04 has, so use
the portable `xmake-bundle-*.cosmocc` build from the
[releases page](https://github.com/xmake-io/xmake/releases) as
`~/.local/bin/xmake`.

## Default terminal

Three separate mechanisms decide which terminal opens. Two are user-level and tracked or scripted; one needs root.

| Mechanism | Used by | Set by |
|---|---|---|
| `CosmicSettings.Shortcuts/v1/system_actions` | COSMIC `Super+T` | the `cosmic` package |
| `x-scheme-handler/terminal`, `application/x-terminal-emulator` | XDG apps, "Open in terminal" | `xdg-mime` (see below) |
| `update-alternatives x-terminal-emulator` | Debian scripts, some apps | root, once per machine |

The XDG handlers live in `~/.config/mimeapps.list`, which is not tracked because it also carries unrelated per-machine associations:

```bash
xdg-mime default kitty.desktop x-scheme-handler/terminal
xdg-mime default kitty.desktop application/x-terminal-emulator
```

The Debian alternative needs root and is intentionally not done by `install.sh`:

kitty here is the upstream binary in `~/.local/kitty.app` (linked into
`~/.local/bin`), not apt's: apt's 0.32 has no blur on COSMIC, which needs kitty
0.46 or newer for the `background_blur` in `cosmic-dark.conf`. So the
alternative has to be registered before it can be set:

```bash
sudo update-alternatives --install /usr/bin/x-terminal-emulator x-terminal-emulator "$HOME/.local/kitty.app/bin/kitty" 60
sudo update-alternatives --set x-terminal-emulator "$HOME/.local/kitty.app/bin/kitty"
```

Verify all three:

```bash
cat ~/.config/cosmic/com.system76.CosmicSettings.Shortcuts/v1/system_actions
xdg-mime query default x-scheme-handler/terminal
update-alternatives --query x-terminal-emulator | grep '^Value'
```

## Moving tmux panes

`common/.local/bin/tmux-move-pane` moves the focused pane the way a tiling WM
moves a window. It is bound in `.tmux.conf` to **`C-S-hjkl`** — no prefix, and
Shift on the same keys that move the focus with `C-hjkl`. The Meta set does
the same and is kept as a fallback:

```text
C-h / C-S-h   M-h / M-H     focus left  / move left
C-j / C-S-j   M-j / M-J     focus down  / move down
C-k / C-S-k   M-k / M-K     focus up    / move up
C-l / C-S-l   M-l / M-L     focus right / move right
```

`C-hjkl` in the root table takes those keys from every program in a pane:
clear-screen, newline, readline kill-line, and fzf's up/down. That is
deliberate — they were mostly pressed by accident.

`C-S-hjkl` only exists with tmux's extended keys, which the outer terminal has
to support. foot and kitty do; kitty's own `ctrl+shift+hjkl` shortcuts are
unmapped in `kitty.conf` so the keys reach tmux. In a terminal without extended
keys (cosmic-term is unconfirmed, so not enabled) `C-S-h` arrives as plain `^H`
and focuses instead of moving — use `M-HJKL` there.

Each press is one step through tmux's layout tree. The first of these that
applies wins, so the smallest change that means anything is the one that
happens:

| | when | result |
|---|---|---|
| swap | a pane alongside in a slot the same shape | the two trade places, no cell moves |
| pair | in a row, moving across it | split just the slot shared with the neighbour |
| reorder | a sibling in the same row | they change order, sizes travelling with them |
| descend | a container that way | join it, beside the child it is nearest |
| pop out | a plain pane that way, one level up | leave the container, land beside it |
| band | nothing runs that way | full-width band, everything else beside it |

`pair` sits that high deliberately: `descend` and `pop out` both cross a whole
row in one press, and pairing first is what makes leaving a row gradual. It
never competes with `reorder` — a pane is either stacked the way it is moving
or across it, not both.

So in `[A|B|C]`, moving C down gives `[A | B/C]` — C stacks under B alone and
A is not touched. Pressing again gives `[[A|B]/C]`, under both. Crossing a row
deliberately costs an extra press so that each one stays local.

Why a layout tree and not `swap-pane` and `join-pane`: `join-pane` merges when
it splits a cell whose parent already runs that way, so layouts flatten as
panes move, and once a window is all columns nothing is above or below
anything and vertical moves stop working entirely. Rewriting the layout string
has no such bias. The reasoning, and the three tmux behaviours that shape the
implementation, are in the script's docstring.

The script is stowed as a symlink into this repo, so editing it takes effect
on the next keypress. Changing the *bindings* needs `prefix + r`, since tmux
only reads `.tmux.conf` at server start or on `source-file`. If `C-S-hjkl`
still focuses after a reload, detach and reattach: tmux asks the outer terminal
for extended keys when a client attaches.

## tmux sessions and layouts

Aliases in `common/.bash_aliases`:

```text
tmls            tmux ls                    list sessions
tmn             tmux new                   new session
tma             tmux attach                attach to a session
tmrm <name>     tmux kill-session -t       kill one session; Tab completes names
tmrmd           tmux kill-server           kill every session, no confirmation
```

`tmrmd` run from inside tmux also takes down the session it is typed in.

Saved layouts live in `common/.config/tmux/layouts/<name>.tmux`, opened with
`tlayout` from `common/.bash_functions`:

```text
tlayout         list layouts
tlayout <name>  open one: a new window inside tmux, a new session outside it
```

A layout file is plain tmux commands that split one fresh pane — `split-window`
with percentage sizes, `send-keys '<cmd>' Enter`, `select-pane`. Adding a
`<name>.tmux` there is all it takes; `tlayout` and its completion find it.
Nothing runs unless `tlayout` is called, so ordinary sessions are untouched.

## Shell startup files

This repo does not replace Debian or Pop!_OS default shell startup files.

macOS ships none, so there the `macos` package owns `~/.bash_profile`, `~/.bashrc`, `~/.zprofile` and `~/.zshrc` outright. `~/.profile` is still patched as below. See [MACOS.md](MACOS.md).

`scripts/ensure-shell-loaders.sh` patches the existing ones idempotently so distro updates to `~/.bashrc` and `~/.profile` keep flowing. It appends the loaders that are missing:

```text
~/.bashrc   ->  ~/.bash_aliases, ~/.bash_functions
~/.profile  ->  ~/.profile.d/*.sh
```

Environment variables live in `common/.profile.d/user-env.sh`.

### The cargo PATH guard

The same script rewrites one line of `~/.bashrc` in place, the only case where it edits rather than appends:

```bash
[ -d "$HOME/.cargo/bin" ] && export PATH="$HOME/.cargo/bin:$PATH"
```

`~/.bashrc` is sourced more than once per login — `~/.profile` sources it, and the `reload` alias sources `~/.profile` and `~/.bashrc` back to back — so an unguarded prepend adds another copy of the same directory every time. That is how `$PATH` ended up with `~/.local/bin` in it six times and `~/.cargo/bin` four times. The script wraps it in a membership test.

It has to rewrite rather than append, because by the time an appended block would run the duplicate is already in `$PATH`.

Between them, two mechanisms cover both shell types:

| | login shells | non-login shells |
|---|---|---|
| reads `~/.profile` | yes | no |
| fixed by | `path_dedupe` in `common/.profile.d/user-env.sh` | the `~/.bashrc` guard above |

The rewrite is conservative. It skips a commented-out line, skips a file that has already been guarded, runs `bash -n` on the result and refuses to install a `~/.bashrc` that would not parse, and leaves a `~/.bashrc.dotfiles-backup` behind.

Check for duplicates at any time with:

```bash
echo "$PATH" | tr ':' '\n' | sort | uniq -d
```

### Prompt color

The prompt is set in `common/.bash_aliases`, not in `~/.bashrc`.

Stock Ubuntu gates the color prompt on a TERM *name* whitelist:

```bash
case "$TERM" in xterm-color|*-256color) color_prompt=yes;; esac
```

cosmic-term sets `TERM=xterm-256color` and matches. kitty sets `TERM=xterm-kitty` and matches neither pattern, so the prompt silently falls back to plain white outside tmux. `.bash_aliases` is sourced after `~/.bashrc` sets `PS1`, so it redefines the prompt based on actual `tput setaf` capability instead of the terminal's name.

That block also re-adds the `user@host: dir` window title escape, which `~/.bashrc` sets before `.bash_aliases` runs and which redefining `PS1` would otherwise drop.

## Testing

CI runs the same checks on every push (`.github/workflows/shellcheck.yml`), against a **pinned** shellcheck rather than `apt install shellcheck`, so a GitHub runner-image bump cannot silently change what is enforced. The version and its SHA256 live in the workflow's `env:` block; bumping is a deliberate commit that changes both together.

The tarball is checksum-verified before it is extracted — the step downloads and then executes a binary, so an unverified download would be arbitrary code execution in CI.

Note apt on Ubuntu 24.04 ships 0.9.0 while CI pins 0.10.0, so a local `apt install shellcheck` is one version behind. Both were run against this repo and both pass; for an exact match, install the same tarball the workflow does.

To run the checks locally:

```bash
cd "$HOME/.dotfiles"

bash -n install.sh scripts/*.sh                                    # syntax only
shellcheck -x -S style install.sh scripts/*.sh                     # installer
shellcheck -s bash -S style common/.bash_aliases common/.bash_functions
shellcheck -s sh   -S style common/.profile.d/*.sh                 # must stay POSIX

# ~/.local/bin, picked by shebang because the directory is mixed
shellcheck -x -S style $(grep -rlE '^#!.*\bbash\b' common/.local/bin)
python3 -m py_compile $(grep -rlE '^#!.*python' common/.local/bin)
```

The last two are selected by shebang rather than by globbing the directory:
shellcheck errors out on a file it cannot read rather than skipping it, and
`common/.local/bin` holds both bash and Python. `py_compile` only catches
syntax errors, but these run under tmux's `run-shell`, where a broken script
is a key that silently does nothing rather than an error you would see.

`bash -n` alone is not enough, which is why shellcheck is there. It passed cleanly the entire time `source ~/.local/aliases/*` was silently loading only the first file, and would pass on `ls --color=always` breaking pipes too.

The two `-s` flags are not interchangeable. `common/.bash_aliases` and `common/.bash_functions` are bash. `common/.profile.d/*.sh` is sourced by `~/.profile`, which runs under `/bin/sh` on login, so those files must stay POSIX — checking them as bash would let a bashism through.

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

A machine first stowed before commit `0bd0efa` has folded links like
`~/.local -> .dotfiles/common/.local`, and its programs' data is sitting inside
the repo. Restowing fails with `source is an absolute symlink` (pipx's links)
or other conflicts. Fix it once per machine. `cosmic` is left alone: its app
directories are meant to stay folded.

```bash
cd ~/.dotfiles && git pull --ff-only
PKGS="common kitty"    # the packages this machine stows, minus cosmic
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

### A COSMIC setting stopped tracking in git

See "The `cosmic` package" above. The app directory probably got replaced with a real directory. Re-link it with `stow -R`.

### tmux pane borders look like stacked `|` marks

The font's box-drawing glyph is shorter than the terminal's line box. This is a font and terminal-renderer problem, never a tmux or locale problem — tmux emits real `U+2502` whenever the client is UTF-8, which `tmux list-clients -F '#{client_utf8}'` will confirm.

Use kitty, which draws the characters itself. In cosmic-term the seam can be reduced but not eliminated.

### Prompt is white in kitty but green in cosmic-term

The `common` package is not applied, or `~/.bashrc` is not sourcing `~/.bash_aliases`. Run `./scripts/ensure-shell-loaders.sh`.

## Normal workflow

```bash
cd "$HOME/.dotfiles"
git status
git add -A
git commit -m "update dotfiles"
git push
```

Then on another machine:

```bash
cd "$HOME/.dotfiles"
git pull --ff-only
./install.sh popos
```

## Notes

Base should stay boring.

No apt logic in this repo. That belongs to paperweight-os.

Machine-specific hardware tweaks should live in their own overlay package, not in `common`.

## License

MIT. See `LICENSE`.
