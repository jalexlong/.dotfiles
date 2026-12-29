#!/usr/bin/env bash
# popos profile: Pop!_OS / COSMIC laptop. base + terminal emulators.
#
# The `cosmic` package folds ~/.config/cosmic/com.system76.CosmicTerm and
# ...Shortcuts into DIRECTORY symlinks, not per-file ones. That is deliberate:
# cosmic-config rewrites a setting by writing a temp file and renaming it over
# the old one, which would replace a per-file symlink with a regular file and
# silently detach it from this repo. With the directory linked instead, the
# rename lands inside the repo and changes made in COSMIC Settings show up as
# ordinary `git diff`.
set -uo pipefail
script=$(realpath "$0") || exit
# shellcheck source=scripts/_stow-lib.sh
. "${script%/*}/_stow-lib.sh" || exit

# --no-packages:   link only, skip installing packages
# --no-recommends: passed to install-packages.sh (apt skips Recommends)
packages=true
pkg_args=()
for arg in "$@"; do
	case $arg in
		--no-packages)
			packages=false
			;;
		--no-recommends)
			pkg_args+=(--no-recommends)
			;;
		*)
			echo "error: unknown option '$arg'" >&2
			exit 2
			;;
	esac
done

require_stow
apply_packages common kitty cosmic
"$DOTFILES/scripts/ensure-shell-loaders.sh" || exit
if $packages; then
	echo
	"$DOTFILES/scripts/install-packages.sh" popos "${pkg_args[@]}" || exit
	echo
	# Ledger Nano S Plus as an OpenPGP card (docs/security-key.md)
	"$DOTFILES/scripts/setup-ledger-openpgp.sh" || exit
fi

kitty="$HOME/.local/kitty.app/bin/kitty"
echo
echo 'popos profile applied (common kitty cosmic)'
echo
echo 'note: making kitty the system x-terminal-emulator needs root and is not'
echo '      done here. run once per machine (docs/desktop.md):'
echo '          sudo update-alternatives --install' \
    "/usr/bin/x-terminal-emulator x-terminal-emulator \"$kitty\" 60"
echo '          sudo update-alternatives --set' \
    "x-terminal-emulator \"$kitty\""
