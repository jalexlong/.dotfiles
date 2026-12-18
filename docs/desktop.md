# COSMIC and kitty

The `cosmic` and `kitty` packages, and which terminal opens.

## The `cosmic` package

This package tracks COSMIC Terminal's settings, the COSMIC shortcuts (including which terminal `Super+T` opens), and the window rule that keeps the `Super+Shift+T` kitty (`--class kitty-float`) floating.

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

All three entries (`CosmicTerm`, `CosmicSettings.Shortcuts`, `CosmicSettings.WindowRules`) must be symlinks. If one became a real directory, re-link it:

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
`~/.local/bin`, installed by `./install.sh popos`, see [Packages](packages.md)), not apt's: apt's 0.32 has no blur on COSMIC, which needs kitty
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


## Troubleshooting

### A COSMIC setting stopped tracking in git

See "The `cosmic` package" above. The app directory probably got replaced with a real directory. Re-link it with `stow -R`.

### tmux pane borders look like stacked `|` marks

The font's box-drawing glyph is shorter than the terminal's line box. This is a font and terminal-renderer problem, never a tmux or locale problem — tmux emits real `U+2502` whenever the client is UTF-8, which `tmux list-clients -F '#{client_utf8}'` will confirm.

Use kitty, which draws the characters itself. In cosmic-term the seam can be reduced but not eliminated.
