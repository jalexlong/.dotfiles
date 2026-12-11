# zsh login shell. zsh never reads ~/.profile, so run it here -- in sh
# emulation, because ~/.profile.d/*.sh is POSIX and relies on sh word
# splitting (path_dedupe in user-env.sh splits $PATH on IFS). That one line
# gives zsh the same environment bash gets: Homebrew, ~/.local/bin, cargo, ...
emulate sh -c '. "$HOME/.profile"'
