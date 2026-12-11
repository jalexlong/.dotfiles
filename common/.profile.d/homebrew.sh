# Homebrew environment: brew's bin/sbin on PATH, plus HOMEBREW_PREFIX, MANPATH
# and INFOPATH. Sourced by ~/.profile, which runs under /bin/sh -- and by zsh in
# sh emulation, see macos/.zprofile -- so POSIX only.
#
# Apple Silicon first: a Mac migrated from Intel can still carry a Rosetta brew
# in /usr/local, and the native one should win. The Linuxbrew path makes this a
# no-op-or-correct on Linux machines too.
#
# `shellenv bash` rather than plain `shellenv`: without an argument brew guesses
# the syntax from the parent process, and the bash flavour is plain POSIX.
# ~/.local/bin still ends up ahead of brew, because user-env.sh sorts after this
# file and prepends it last.
for _hb_brew in /opt/homebrew/bin/brew /usr/local/bin/brew /home/linuxbrew/.linuxbrew/bin/brew; do
    if [ -x "$_hb_brew" ]; then
        eval "$("$_hb_brew" shellenv bash)"
        break
    fi
done
unset _hb_brew
