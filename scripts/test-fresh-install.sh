#!/usr/bin/env bash
# Fresh-install test: run ./install.sh on a clean machine. See docs/testing.md.
#
# Runs as root inside a throwaway container, never on a real machine:
#
#   sudo docker run --rm -v "$HOME/.dotfiles:/src:ro" ubuntu:24.04 \
#       bash /src/scripts/test-fresh-install.sh
#
# The container starts with only sudo and git. A normal user with sudo runs
# both Linux profiles, runs popos again (which must install nothing), runs
# --upgrade (what upall runs), and checks that the tools are on PATH. Pass
# extra install.sh options as arguments, e.g. --no-recommends.
set -euo pipefail

if [[ ! -f /.dockerenv && ! -f /run/.containerenv ]]; then
    echo "test-fresh-install: run this inside a container (see the header)" >&2
    exit 2
fi

export DEBIAN_FRONTEND=noninteractive
# su - resets the environment, so make debconf non-interactive system-wide
# (console-setup asks keyboard questions; a real desktop has it configured)
echo 'debconf debconf/frontend select Noninteractive' | debconf-set-selections
apt-get update -qq
apt-get install -y -qq sudo git > /dev/null
# answer apt's Y/n for the test (on a real machine, apt asks you)
echo 'APT::Get::Assume-Yes "true";' > /etc/apt/apt.conf.d/90assume-yes
useradd -m -s /bin/bash tester
echo 'tester ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/tester
cp -a /src /home/tester/.dotfiles
chown -R tester: /home/tester/.dotfiles

# One login shell for the whole run, as on a new machine: ~/.local/bin does not
# exist at login, so it is not on this shell's PATH.
# shellcheck disable=SC2016  # expanded by the tester's shell, not this one
su - tester -c '
set -euo pipefail
opts="$*"
cd ~/.dotfiles
echo "===== ./install.sh base $opts ====="
./install.sh base "$@"
echo
echo "===== ./install.sh popos $opts ====="
./install.sh popos "$@"
echo
echo "===== ./install.sh popos again (must install nothing) ====="
again=$(./install.sh popos "$@" 2>&1)
if grep -E "apt: installing|[0-9] installed|tool install" <<< "$again"; then
    echo "FAIL: the second run installed something" >&2
    exit 1
fi
echo "(nothing installed: OK)"
echo
echo "===== --upgrade (what upall runs) ====="
scripts/install-packages.sh --upgrade
echo
echo "===== result ====="
export PATH=$HOME/.local/bin:$PATH
missing=0
for c in stow curl jq nvim tldr fastfetch uv ruff basedpyright yt-dlp shellcheck xmake kitty kitten \
         eza fzf zoxide rg fdfind btop tmux gh wl-copy xclip ffmpeg traceroute 7z clangd-19 \
         cowsay cmatrix tty-clock; do
    if p=$(command -v "$c"); then printf "%-14s %s\n" "$c" "$p"
    else printf "%-14s MISSING\n" "$c"; missing=1; fi
done
echo "nvim:       $(nvim --version | head -n1)"
echo "shellcheck: $(shellcheck --version | sed -n 2p)"
echo "nerd font files: $(fc-list | grep -ci "JetBrainsMono.*Nerd Font")"
(( ! missing )) || { echo "FAIL: commands missing" >&2; exit 1; }
echo "FRESH-INSTALL TEST PASSED"
' tester "$@"
