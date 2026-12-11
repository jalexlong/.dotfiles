#!/usr/bin/env bash
# macos profile: common + macos. Links the shell startup files macOS does not
# ship (~/.bash_profile, ~/.bashrc, ~/.zprofile, ~/.zshrc) and wires Homebrew
# into both shells through common/.profile.d/homebrew.sh.
#
#   bash  Homebrew's bash 5, and the login shell by default. /bin/bash 3.2
#         is not supported: this script re-execs itself under bash 5, and
#         ~/.bash_profile hops any /bin/bash login into it.
#   zsh   the macOS default. Same environment, aliases and functions.
#
# usage: apply-macos.sh [--login-shell bash|zsh]
set -euo pipefail

if [ "$(uname -s)" != Darwin ]; then
    echo "error: the macos profile is for macOS; use base or popos here" >&2
    exit 1
fi

# --- Homebrew ---------------------------------------------------------------
# This part runs before the bash 5 re-exec, so it must stay bash 3.2-safe.
# Installing brew itself is left to you: it is an interactive, sudo-prompting
# script from the internet, and it should be run knowingly, not as a side effect.
BREW=""
for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [ -x "$b" ]; then BREW="$b"; break; fi
done
if [ -z "$BREW" ]; then
    echo "error: Homebrew is not installed. Install it, then re-run this:" >&2
    # shellcheck disable=SC2016  # printed for the user, not expanded here
    echo '    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"' >&2
    exit 1
fi
# this run needs brew's PATH too (stow, bash), before any dotfile is linked
eval "$("$BREW" shellenv bash)"

# A fresh Mac runs this under /bin/bash 3.2. Get bash 5 and start over in it.
if [ "${BASH_VERSINFO[0]}" -lt 5 ]; then
    if [ ! -x "$HOMEBREW_PREFIX/bin/bash" ]; then
        echo "installing bash 5"
        brew install bash
    fi
    exec "$HOMEBREW_PREFIX/bin/bash" "$0" "$@"
fi
echo "homebrew: $HOMEBREW_PREFIX, bash $BASH_VERSION"

# shellcheck source=scripts/_stow-lib.sh
. "$(dirname "$(realpath "$0")")/_stow-lib.sh"

usage() {
    cat <<'USAGE'
usage: ./install.sh macos [--login-shell bash|zsh]

  --login-shell bash   (default) make Homebrew's bash 5 your login shell,
                       adding it to /etc/shells first (sudo)
  --login-shell zsh    make /bin/zsh your login shell instead

Both shells are set up either way; this only picks which one Terminal opens.
USAGE
}

LOGIN_SHELL="bash"
while [ $# -gt 0 ]; do
    case "$1" in
        --login-shell)
            [ $# -ge 2 ] || { usage >&2; exit 2; }
            LOGIN_SHELL="$2"; shift 2 ;;
        --login-shell=*) LOGIN_SHELL="${1#*=}"; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "error: unknown option '$1'" >&2; usage >&2; exit 2 ;;
    esac
done
case "$LOGIN_SHELL" in
    bash|zsh) ;;
    *) echo "error: --login-shell takes bash or zsh, not '$LOGIN_SHELL'" >&2; exit 2 ;;
esac

# stow is the one package this repo needs to do anything at all
if ! command -v stow >/dev/null 2>&1; then
    echo "installing stow"
    brew install stow
fi
require_stow

# --- move aside files the macos package replaces ----------------------------
# macOS has no distro-owned ~/.bashrc etc., but a Mac that has been used for a
# while has hand-made ones. Stow refuses to overwrite a real file, so move each
# one into a timestamped backup dir first. Only files this package owns are
# touched; a conflict in `common` still stops the run as before.
BACKUP_DIR="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
backed_up=0
while IFS= read -r rel; do
    rel="${rel#./}"
    target="$HOME/$rel"
    if [ -L "$target" ]; then
        # already linked into this repo: stow -R handles it
        case "$(realpath "$target" 2>/dev/null || true)" in
            "$DOTFILES"/*) continue ;;
        esac
    elif [ ! -e "$target" ]; then
        continue
    fi
    mkdir -p "$BACKUP_DIR/$(dirname "$rel")"
    mv "$target" "$BACKUP_DIR/$rel"
    echo "  moved   ~/$rel -> $BACKUP_DIR/$rel"
    backed_up=1
done < <(cd "$DOTFILES/macos" && find . -type f)

apply_packages common macos
"$DOTFILES/scripts/ensure-shell-loaders.sh"

# --- login shell ------------------------------------------------------------
current_shell() {
    dscl . -read "/Users/$(id -un)" UserShell 2>/dev/null | awk '{print $2}'
}

set_login_shell() {
    local want path
    want="$1"
    if [ "$want" = bash ]; then
        path="$HOMEBREW_PREFIX/bin/bash"
    else
        path=/bin/zsh
    fi

    if ! grep -qxF "$path" /etc/shells; then
        echo "adding $path to /etc/shells (sudo)"
        echo "$path" | sudo tee -a /etc/shells >/dev/null
    fi
    if [ "$(current_shell)" = "$path" ]; then
        echo "login shell already $path"
    else
        echo "changing login shell to $path (asks for your password)"
        chsh -s "$path"
    fi
}

echo
set_login_shell "$LOGIN_SHELL"

echo
echo "macos profile applied (common macos)"
if [ "$backed_up" -eq 1 ]; then
    echo "previous startup files are in $BACKUP_DIR"
fi
echo "open a new terminal window to pick up the changes."
