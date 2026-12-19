#!/usr/bin/env bash
# base profile: shell, editor, tmux. No graphical config.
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
apply_packages common
"$DOTFILES/scripts/ensure-shell-loaders.sh" || exit
if $packages; then
	echo
	"$DOTFILES/scripts/install-packages.sh" base "${pkg_args[@]}" || exit
fi

echo
echo 'base profile applied (common)'
