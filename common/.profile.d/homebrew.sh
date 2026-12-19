# Homebrew environment: brew's bin/sbin on PATH, plus HOMEBREW_PREFIX, MANPATH
# and INFOPATH. Sourced by ~/.profile, which runs under /bin/sh -- and by zsh in
# sh emulation, see macos/.zprofile -- so POSIX only.
#
# Apple Silicon first: a Mac migrated from Intel can still carry a Rosetta brew
# in /usr/local, and the native one should win. The Linuxbrew path makes this a
# no-op-or-correct on Linux machines too.
#
# This sets what `brew shellenv` would print, rather than eval'ing its output:
# no eval, and no brew process started on every login. ~/.local/bin still ends
# up ahead of brew, because user-env.sh sorts after this file and prepends it
# last (and removes any duplicate PATH entries).
for _hb_prefix in /opt/homebrew /usr/local /home/linuxbrew/.linuxbrew; do
	if [ -x "$_hb_prefix/bin/brew" ]; then
		export HOMEBREW_PREFIX="$_hb_prefix"
		export HOMEBREW_CELLAR="$_hb_prefix/Cellar"
		# Apple Silicon keeps the brew checkout at the prefix
		# itself; Intel and Linuxbrew keep it in a Homebrew/
		# subdirectory
		if [ "$_hb_prefix" = /opt/homebrew ]; then
			export HOMEBREW_REPOSITORY="$_hb_prefix"
		else
			export HOMEBREW_REPOSITORY="$_hb_prefix/Homebrew"
		fi
		export PATH="$_hb_prefix/bin:$_hb_prefix/sbin${PATH+:$PATH}"
		# a leading : keeps man's default search path after brew's
		[ -z "${MANPATH-}" ] || export MANPATH=":${MANPATH#:}"
		export INFOPATH="$_hb_prefix/share/info:${INFOPATH:-}"
		break
	fi
done
unset _hb_prefix
