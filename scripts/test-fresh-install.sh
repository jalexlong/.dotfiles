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
set -uo pipefail

fail() {
	echo "test-fresh-install: $*" >&2
	exit 1
}

if [[ ! -f /.dockerenv && ! -f /run/.containerenv ]]; then
	echo 'test-fresh-install: run this inside a container' \
	    '(see the header)' >&2
	exit 2
fi

export DEBIAN_FRONTEND=noninteractive
# su - resets the environment, so make debconf non-interactive system-wide
# (console-setup asks keyboard questions; a real desktop has it configured)
debconf-set-selections <<< 'debconf debconf/frontend select Noninteractive' \
    || fail 'debconf-set-selections failed'
apt-get update -qq || fail 'apt-get update failed'
apt-get install -y -qq sudo git > /dev/null \
    || fail 'installing sudo and git failed'
# answer apt's Y/n for the test (on a real machine, apt asks you)
echo 'APT::Get::Assume-Yes "true";' > /etc/apt/apt.conf.d/90assume-yes \
    || fail 'writing the apt config failed'
useradd -m -s /bin/bash tester || fail 'useradd failed'
echo 'tester ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/tester \
    || fail 'writing the sudoers file failed'
cp -a /src /home/tester/.dotfiles || fail 'copying the repo failed'
chown -R tester: /home/tester/.dotfiles || fail 'chown failed'

# One login shell for the whole run, as on a new machine: ~/.local/bin does not
# exist at login, so it is not on this shell's PATH.
# shellcheck disable=SC2016  # expanded by the tester's shell, not this one
su - tester -c '
fail() {
	echo "FAIL: $*" >&2
	exit 1
}

opts="$*"
cd ~/.dotfiles || exit
echo "===== ./install.sh base $opts ====="
./install.sh base "$@" || fail "install.sh base"
echo
echo "===== ./install.sh popos $opts ====="
./install.sh popos "$@" || fail "install.sh popos"
echo
echo "===== ./install.sh popos again (must install nothing) ====="
again=$(./install.sh popos "$@" 2>&1) || fail "install.sh popos, second run"
if grep -E "apt: installing|[0-9] installed|tool install" <<< "$again"; then
	fail "the second run installed something"
fi
echo "(nothing installed: OK)"
echo
echo "===== --upgrade (what upall runs) ====="
scripts/install-packages.sh --upgrade || fail "install-packages.sh --upgrade"
echo
echo "===== result ====="
export PATH=$HOME/.local/bin:$PATH
commands=(
	stow curl jq nvim tldr fastfetch uv ruff basedpyright yt-dlp shellcheck
	xmake kitty kitten eza fzf zoxide rg fdfind btop tmux gh wl-copy xclip
	ffmpeg traceroute 7z clangd-19 cowsay cmatrix tty-clock
)
missing=false
for c in "${commands[@]}"; do
	if p=$(command -v "$c"); then
		printf "%-14s %s\n" "$c" "$p"
	else
		printf "%-14s MISSING\n" "$c"
		missing=true
	fi
done
read -r nvim_version < <(nvim --version)
{
	read -r _
	read -r shellcheck_version
} < <(shellcheck --version)
echo "nvim:       $nvim_version"
echo "shellcheck: $shellcheck_version"
echo "nerd font files: $(fc-list | grep -ci "JetBrainsMono.*Nerd Font")"
if $missing; then
	fail "commands missing"
fi
echo "FRESH-INSTALL TEST PASSED"
' tester "$@"
