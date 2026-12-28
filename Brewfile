# Terminal utilities for the macos profile. ./install.sh macos applies this
# with `brew bundle --no-upgrade`: it installs what is missing and upgrades
# nothing (upall does upgrades). Re-running it is cheap.
#
# Terminal tools only. No apps and no build toolchains: cmake, ninja, rustup,
# xmake, clangd and the ESP-IDF tools are per-machine installs. The one cask
# is the terminal font, at the bottom.
#
# Not here because Homebrew does not have them, or has something else:
#   tldr       a pipx install, done by the installer (see docs/macos.md)
#   ytfzf      not in Homebrew
#   unimatrix  not in Homebrew; the matrix alias falls back to cmatrix
#   tock       Homebrew's tock is a time tracker, not the clock; the clock
#              alias falls back to tty-clock

# needed by the installer itself
brew "bash"              # bash 5, the login shell
brew "bash-completion@2" # loaded by ~/.bashrc
brew "stow"              # links the dotfiles
brew "iproute2mac"       # ip and ss, for the ip/ipa/ipl/ipr aliases
brew "pipx"              # installs tldr

# shell and terminal
brew "tmux"
brew "zoxide"
brew "fzf"
brew "eza"               # the ls alias, with icons
brew "tree"
brew "ripgrep"           # rg
brew "btop"
brew "fastfetch"         # ff
brew "powerline-go"

# editor
brew "neovim"
brew "shellcheck"        # lints this repo, as .github/workflows/shellcheck.yml does

# git, network, keys
brew "gh"
brew "git-delta"         # the pager .gitconfig sets
brew "gnupg"
brew "wget"
brew "tailscale"

# media and fun
brew "yt-dlp"            # ytdlv, ytdla
brew "cowsay"            # :q
brew "cmatrix"           # matrix
brew "tty-clock"         # clock

# terminal font: the one kitty and cosmic-term use on Linux. eza's --icons
# (the ls alias) needs a Nerd Font, or the icons show as empty boxes. The
# cask installs every variant, JetBrainsMonoNL Nerd Font Mono included;
# pick it in your terminal's settings.
cask "font-jetbrains-mono-nerd-font"
