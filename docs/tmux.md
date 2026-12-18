# tmux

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


## Copy and paste

```text
prefix [          enter copy mode (vi keys)
v / C-v           start a selection / toggle a rectangle
y                 copy and leave copy mode
mouse drag        copy, keep the selection, stay in copy mode
prefix C-c        copy the latest tmux buffer to the system clipboard
prefix C-v        paste the system clipboard
```

Every copy also reaches the system clipboard on its own: `set-clipboard on`
sends it to the outer terminal over OSC 52, which works over SSH too. `prefix
C-c` / `C-v` use whichever clipboard tool the machine has: `wl-clipboard`
(Wayland), `pbcopy`/`pbpaste` (macOS) or `xclip` (X11).

## Troubleshooting

Pane borders look like stacked `|` marks: see [COSMIC and kitty](desktop.md#troubleshooting).
