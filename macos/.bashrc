# shellcheck shell=bash
# macOS ~/.bashrc. On Linux this file is distro-owned and only patched
# (scripts/ensure-shell-loaders.sh); macOS ships none, so the macos package
# owns it outright. Keep the loader blocks below as they are: that script
# greps for them, and appends a copy to this tracked file if they go missing.

# non-interactive shells (scp, `bash -c`) get nothing from here
case $- in
	*i*) ;;
	*) return ;;
esac

HISTCONTROL=ignoreboth
HISTSIZE=10000
HISTFILESIZE=20000
shopt -s histappend checkwinsize

# bash-completion@2 (needs bash >= 4.2; /bin/bash 3.2 never gets here as a
# login shell, see ~/.bash_profile). brew's own completions come with it.
if ((BASH_VERSINFO[0] >= 5)) && [[ -n ${HOMEBREW_PREFIX:-} &&
	-r $HOMEBREW_PREFIX/etc/profile.d/bash_completion.sh ]]; then
	# shellcheck source=/dev/null
	. "$HOMEBREW_PREFIX/etc/profile.d/bash_completion.sh"
fi

if [[ -f $HOME/.bash_aliases ]]; then
	# shellcheck source=/dev/null
	. "$HOME/.bash_aliases"
fi

if [[ -f $HOME/.bash_functions ]]; then
	# shellcheck source=/dev/null
	. "$HOME/.bash_functions"
fi

# sourced from a process substitution rather than eval'd
if command -v zoxide &>/dev/null; then
	# shellcheck source=/dev/null
	. <(zoxide init bash)
fi
