#!/usr/bin/env bash
# base profile: shell, editor, tmux. No graphical config.
set -euo pipefail
# shellcheck source=scripts/_stow-lib.sh
. "$(dirname "$(realpath "$0")")/_stow-lib.sh"

# --no-packages:   link only, skip installing packages
# --no-recommends: passed to install-packages.sh (apt skips Recommends)
NO_PACKAGES=0
PKG_ARGS=()
for arg in "$@"; do
    case $arg in
        --no-packages) NO_PACKAGES=1 ;;
        --no-recommends) PKG_ARGS+=(--no-recommends) ;;
        *) echo "error: unknown option '$arg'" >&2; exit 2 ;;
    esac
done

require_stow
apply_packages common
"$DOTFILES/scripts/ensure-shell-loaders.sh"
if [ "$NO_PACKAGES" -eq 0 ]; then
    echo
    "$DOTFILES/scripts/install-packages.sh" base "${PKG_ARGS[@]}"
fi

echo
echo "base profile applied (common)"
