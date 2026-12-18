# Shell startup

This repo does not replace Debian or Pop!_OS default shell startup files.

macOS ships none, so there the `macos` package owns `~/.bash_profile`, `~/.bashrc`, `~/.zprofile` and `~/.zshrc` outright. `~/.profile` is still patched as below. See [macOS](macos.md).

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


## Troubleshooting

### Prompt is white in kitty but green in cosmic-term

The `common` package is not applied, or `~/.bashrc` is not sourcing `~/.bash_aliases`. Run `./scripts/ensure-shell-loaders.sh`.
