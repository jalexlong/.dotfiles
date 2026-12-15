#!/usr/bin/env bash
# macos profile: common + macos. Links the shell startup files macOS does not
# ship (~/.bash_profile, ~/.bashrc, ~/.zprofile, ~/.zshrc) and wires Homebrew
# into both shells through common/.profile.d/homebrew.sh.
#
# Installs, in order and only what is missing: Homebrew (official installer),
# bash 5, the terminal utilities in ./Brewfile, then tldr through pipx.
# Then sets Terminal.app's default profile to the Brewfile's Nerd Font.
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
HOMEBREW_INSTALLER=https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh

find_brew() {
    BREW=""
    for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
        if [ -x "$b" ]; then BREW="$b"; return 0; fi
    done
    return 1
}

if ! find_brew; then
    # Homebrew's own installer, interactive on purpose: it explains what it
    # will do, asks for your password (sudo) and waits for RETURN. It also
    # installs the Xcode Command Line Tools if they are missing.
    echo "installing Homebrew ($HOMEBREW_INSTALLER)"
    /bin/bash -c "$(curl -fsSL "$HOMEBREW_INSTALLER")"
    if ! find_brew; then
        echo "error: the Homebrew installer finished but brew is not in" >&2
        echo "       /opt/homebrew or /usr/local. Fix that, then re-run this." >&2
        exit 1
    fi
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

# --- Brewfile ----------------------------------------------------------------
# Terminal utilities, stow and iproute2mac among them. --no-upgrade: install
# what is missing, upgrade nothing (that is upall's job). One formula failing
# is a warning, not a stop: everything else still gets linked, as long as
# stow itself made it.
BREWFILE="$DOTFILES/Brewfile"
if brew bundle check --no-upgrade --file="$BREWFILE" >/dev/null 2>&1; then
    echo "Brewfile: everything installed"
else
    echo "Brewfile: installing what is missing"
    if ! brew bundle install --no-upgrade --file="$BREWFILE"; then
        echo "warning: some Brewfile entries failed; see above. continuing." >&2
    fi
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

# --- pipx: tldr --------------------------------------------------------------
# After linking on purpose: pipx puts its command links in ~/.local/bin, a
# real directory (stow runs with --no-folding) that already holds this repo's
# script links. Its links stay on this machine, out of the repo.
#
# ~/.local/bin goes on PATH first, as ~/.profile.d/user-env.sh does at every
# login. Then `pipx ensurepath` finds it there and edits nothing. Without it
# on PATH, ensurepath appends an export line to ~/.bashrc and ~/.bash_profile,
# which are files in this repo now.
echo
export PATH="$HOME/.local/bin:$PATH"
pipx ensurepath
# Process substitution, not a pipe: grep -q exits on the first match, pipx can
# then die of SIGPIPE, and under pipefail that failure would flip the test to
# "not installed" (shellcheck SC2337).
if grep -q '^tldr ' < <(pipx list --short 2>/dev/null); then
    echo "tldr: already installed"
else
    pipx install tldr
fi

# --- Terminal.app font -------------------------------------------------------
# Point Terminal's default profile at the Brewfile's Nerd Font, which eza's
# icons need. Nothing changes when the font is not installed or the profile
# already uses it, so a second run keeps your size. If you switch the
# profile to another font, a re-run switches it back. The size is set to
# 12 only when the font changes. Talking to Terminal
# starts it if it is not running, and from another terminal app macOS asks
# once to allow controlling Terminal. Failing is a warning.
TERMINAL_FONT="JetBrainsMonoNLNFM-Regular"   # PostScript name
TERMINAL_FONT_FILE="JetBrainsMonoNLNerdFontMono-Regular.ttf"
TERMINAL_FONT_SIZE=12

set_terminal_font() {
    local profile current
    if [ ! -d /System/Applications/Utilities/Terminal.app ]; then
        return 0
    fi
    if [ ! -f "$HOME/Library/Fonts/$TERMINAL_FONT_FILE" ] &&
       [ ! -f "/Library/Fonts/$TERMINAL_FONT_FILE" ]; then
        echo "Terminal font: $TERMINAL_FONT_FILE not installed, skipping"
        return 0
    fi
    if ! profile=$(osascript -e 'tell application "Terminal" to get name of default settings' 2>/dev/null) ||
       ! current=$(osascript -e "tell application \"Terminal\" to get font name of settings set \"$profile\"" 2>/dev/null); then
        echo "warning: could not read Terminal's settings; set the font by hand." >&2
        return 0
    fi
    if [ "$current" = "$TERMINAL_FONT" ]; then
        echo "Terminal font: profile '$profile' already uses $TERMINAL_FONT"
        return 0
    fi
    if osascript -e "tell application \"Terminal\"
set font name of settings set \"$profile\" to \"$TERMINAL_FONT\"
set font size of settings set \"$profile\" to $TERMINAL_FONT_SIZE
end tell" >/dev/null; then
        echo "Terminal font: profile '$profile' now uses $TERMINAL_FONT $TERMINAL_FONT_SIZE"
    else
        echo "warning: could not set Terminal's font; set it by hand." >&2
    fi
}

echo
set_terminal_font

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
