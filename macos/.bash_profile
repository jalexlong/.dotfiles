# shellcheck shell=bash
# macOS terminals (Terminal, iTerm, kitty, tmux) start bash as a LOGIN shell,
# which reads only this file -- not ~/.profile, not ~/.bashrc. Load both, in
# the order Linux would: environment first, then interactive setup.

# bash 5 only. Anything that still starts /bin/bash (3.2, from 2007) -- a
# terminal profile, an app that hardcodes it -- gets swapped for Homebrew's
# bash here, before any config loads. The new shell is bash 5, so no loop.
#
# Only a plain interactive login on a terminal. `bash -lic 'cmd'` (VS Code and
# other tools read your environment that way) must not be swapped: `exec bash -l`
# would drop the command and sit waiting for input instead.
if [ "${BASH_VERSINFO[0]}" -lt 5 ] && [ -z "${BASH_EXECUTION_STRING:-}" ] && [ -t 0 ]; then
    case $- in
        *i*)
            for _bash5 in /opt/homebrew/bin/bash /usr/local/bin/bash; do
                [ -x "$_bash5" ] && exec "$_bash5" -l
            done
            unset _bash5
            ;;
    esac
fi

# only reached if no bash 5 is installed: stop /bin/bash nagging about zsh
export BASH_SILENCE_DEPRECATION_WARNING=1

# shellcheck source=/dev/null
[ -f "$HOME/.profile" ] && . "$HOME/.profile"
# shellcheck source=/dev/null
[ -f "$HOME/.bashrc" ] && . "$HOME/.bashrc"
