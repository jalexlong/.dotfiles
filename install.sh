#!/usr/bin/env bash
# Apply a dotfiles profile: link the config with GNU Stow, then install the
# tools it uses. Linux profiles install from packages/ (apt, plus upstream
# releases for what apt lacks); the macos profile uses Homebrew and the
# Brewfile. See docs/packages.md. --no-packages links only; --no-recommends
# keeps apt lean (no Recommends).
set -euo pipefail

DOTFILES="$(cd "$(dirname "$(realpath "$0")")" && pwd)"

usage() {
    cat <<'USAGE'
usage: ./install.sh <profile> [options]

profiles:
  base     common                [--no-packages | --no-recommends]
  popos    common kitty cosmic   [--no-packages | --no-recommends]
  macos    common macos          [--login-shell bash|zsh]  (see docs/macos.md)

Linux profiles also install the tools the config uses (packages/, see
docs/packages.md); --no-packages only links, and --no-recommends tells
apt to skip recommended packages for a lean install.

Applying a profile is idempotent -- re-run it after `git pull` to pick up
newly added packages.
USAGE
}

case "${1:-}" in
    base)  shift; exec "$DOTFILES/scripts/apply-base.sh" "$@" ;;
    popos) shift; exec "$DOTFILES/scripts/apply-popos.sh" "$@" ;;
    macos) shift; exec "$DOTFILES/scripts/apply-macos.sh" "$@" ;;
    -h|--help|"") usage; exit 0 ;;
    *) echo "error: unknown profile '$1'" >&2; echo >&2; usage >&2; exit 2 ;;
esac
