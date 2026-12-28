# Vim and Neovim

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
`vim.diagnostic`), so it needs **no plugins**. That is deliberate: a config
built on Neovim's own features stays easy to follow
([history](history.md#plugin-heavy-neovim-setups)). The one plugin in this
config is [markview](#markdown-preview-pluginmarkviewlua), added through
Neovim's built-in `vim.pack`, so there is still no plugin manager to install. LazyVim and Mason were considered and skipped: LazyVim replaces the
config with its own, and Mason installs a second copy of every tool.

Each language's tools come from that language's own installer, so the
terminal and Neovim use the same `ruff`, `cargo` and `clangd`. The file skips
any server that is not installed, so it is safe on a machine without them.
`./install.sh popos` installs the Python and C/C++ ones ([Packages](packages.md));
the Rust toolchain stays a per-machine install:

| Language | Server | Install |
|---|---|---|
| Python | `ruff` (lint, format, imports) + `basedpyright` (completion, types) | `./install.sh popos` (uv tools) |
| Rust | `rust-analyzer`, clippy on save | `rustup component add rust-analyzer clippy rustfmt` |
| C / C++ | `clangd` with clang-tidy | `./install.sh popos` (apt: `clangd-19`, `clang-format-19`, `clang-tidy-19`) |

Notes on the choices:

- Python formatting goes through ruff only, so saving gives the same result
  as `ruff format`. basedpyright runs at `standard` type checking rather than
  its stricter default, and leaves import sorting to ruff.
- clangd is found as `clangd`, `clangd-19` or `clangd-18`, since Debian adds
  the version suffix. It needs `compile_commands.json` in the project root to
  know include paths and flags; the [xmake templates](c-projects.md) write it.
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

### Markdown preview: `plugin/markview.lua`

[markview.nvim](https://github.com/OXY2DEV/markview.nvim) draws Markdown in the
buffer: headings, tables, checkboxes, code blocks. Insert mode and the
cursor line show the raw text.

- Comes in through `vim.pack` (Neovim 0.12 or newer; older Neovim skips the
  file). The first start clones it into
  `~/.local/share/nvim/site/pack/core/opt/`.
- `nvim-pack-lock.json` pins the commit, so every machine gets the same
  version. `:lua vim.pack.update()` shows the new commits; `:w` in that
  buffer accepts them and rewrites the lockfile. Commit the lockfile.
- Uses the `markdown` and `markdown_inline` Treesitter parsers that Neovim
  ships with, so nvim-treesitter is not needed.

| Command | Does |
|---|---|
| `:Markview` | toggle rendering everywhere |
| `:Markview toggle` | toggle rendering in this buffer |
| `:Markview splitToggle` | raw text with a rendered preview beside it |
