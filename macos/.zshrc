# zsh interactive setup. Bash is the preferred shell (see docs/macos.md); this keeps
# zsh -- the macOS default -- at parity by reusing the same aliases and
# functions, then patching the few places they are bash-only.

HISTFILE="$HOME/.zsh_history"
HISTSIZE=10000
SAVEHIST=20000
setopt hist_ignore_dups share_history interactive_comments

# The shared functions are written for bash globbing: an unmatched glob stays
# literal and a `[ -e ]` test skips it. zsh's default is to abort the command.
setopt no_nomatch

# Completion. `brew shellenv zsh` would add brew's site-functions to fpath, but
# ~/.profile ran in sh emulation (see ~/.zprofile), so add them here.
# bashcompinit lets the `complete -F` lines in ~/.bash_functions load cleanly.
if [[ -n "$HOMEBREW_PREFIX" ]]; then
    fpath=("$HOMEBREW_PREFIX/share/zsh/site-functions" $fpath)
fi
autoload -Uz compinit bashcompinit && compinit && bashcompinit

[[ -f "$HOME/.bash_aliases" ]] && source "$HOME/.bash_aliases"
[[ -f "$HOME/.bash_functions" ]] && source "$HOME/.bash_functions"

# --- bash-only bits, redone for zsh ---------------------------------------

# reload/refresh source ~/.bashrc in the shared files
alias reload='source ~/.zprofile && source ~/.zshrc'
refresh() { cd "$HOME" || return 1; clear; source "$HOME/.zshrc"; }
alias vzsh='vim ~/.zshrc'

# _tlayout_complete uses bash's mapfile; give tlayout a native completer.
# (tmrm needs none: zsh expands the alias and tmux's own completion runs.)
_tlayout_zsh() { compadd -- ${(f)"$(_tlayout_names)"}; }
compdef _tlayout_zsh tlayout

# ~/.bash_aliases set PS1 with bash escapes (\u, \h, \w). Same look in zsh:
# bold green user@host, bold blue path, plus the user@host: dir window title.
PROMPT='%B%F{green}%n@%m%f%b:%B%F{blue}%~%f%b%# '
case "$TERM" in
    xterm*|rxvt*|tmux*|screen*)
        _title_precmd() { print -Pn '\e]0;%n@%m: %~\a'; }
        autoload -Uz add-zsh-hook && add-zsh-hook precmd _title_precmd
        ;;
esac

if command -v zoxide >/dev/null 2>&1; then
    eval "$(zoxide init zsh)"
fi
