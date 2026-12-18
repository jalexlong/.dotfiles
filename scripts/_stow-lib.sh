# shellcheck shell=bash
# Shared helpers for the apply-* scripts. Not executable; source it.

DOTFILES="$(cd "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/.." && pwd)"

# On a fresh Linux machine stow is not there yet, and linking comes before the
# package step, so offer to install it through apt right away (apt asks first).
require_stow() {
    if command -v stow >/dev/null 2>&1; then
        return 0
    fi
    if command -v apt-get >/dev/null 2>&1; then
        echo "GNU Stow is not installed; installing it with apt first"
        if [ "$(id -u)" -eq 0 ]; then apt-get install stow; else sudo apt-get install stow; fi
        command -v stow >/dev/null 2>&1 && return 0
    fi
    echo "error: GNU Stow is not installed (apt install stow)" >&2
    exit 1
}

# apply_packages <pkg>...
# Dry-runs every package first, so a conflict in the last one does not leave the
# first few half-applied. -R (restow) keeps re-runs idempotent and cleans up
# links whose source file was renamed or deleted upstream.
#
# --no-folding: by default stow links a whole directory when nothing else is
# in it yet ("folding"), e.g. ~/.local -> repo/common/.local. Every program
# that later writes there (nvim and zoxide state, pipx links, ssh keys and
# known_hosts, the ssh-agent socket) then writes INTO this repo, and each one
# needed its own .gitignore line. With it, directories are real and only the
# files tracked here are linked inside them.
#
# FOLDING_PACKAGES are the exception and still fold, on purpose. cosmic-config
# saves a key by writing a temp file and renaming it over the old one, which
# turns a per-file link into a plain file and detaches that key from the repo.
# A folded app directory keeps the rename inside the repo. See "The `cosmic`
# package" in docs/desktop.md.
FOLDING_PACKAGES=(cosmic)

# stow_opts <pkg>: sets STOW_OPTS to the options for that package.
stow_opts() {
    local fold
    STOW_OPTS=(-d "$DOTFILES" -t "$HOME" --no-folding)
    for fold in "${FOLDING_PACKAGES[@]}"; do
        if [ "$1" = "$fold" ]; then
            STOW_OPTS=(-d "$DOTFILES" -t "$HOME")
        fi
    done
}

apply_packages() {
    local pkg failed=0 err
    for pkg in "$@"; do
        if [ ! -d "$DOTFILES/$pkg" ]; then
            echo "error: no such stow package: $pkg" >&2
            failed=1
            continue
        fi
        stow_opts "$pkg"
        if ! err=$(stow -n "${STOW_OPTS[@]}" -R "$pkg" 2>&1); then
            echo "conflict in package '$pkg':" >&2
            printf '%s\n' "$err" | sed 's/^/    /' >&2
            failed=1
        fi
    done

    if [ "$failed" -ne 0 ]; then
        echo >&2
        echo "nothing was applied. resolve the conflicts above -- usually a real file" >&2
        echo "sits where a symlink should go, so move it aside first:" >&2
        echo "    mv ~/.tmux.conf ~/.tmux.conf.backup" >&2
        exit 1
    fi

    for pkg in "$@"; do
        echo "applying $pkg"
        stow_opts "$pkg"
        stow "${STOW_OPTS[@]}" -R "$pkg"
    done
}
