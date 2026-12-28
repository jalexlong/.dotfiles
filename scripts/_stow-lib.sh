# shellcheck shell=bash
# Shared helpers for the apply-* scripts. Not executable; source it.

_stow_lib=$(realpath "${BASH_SOURCE[0]}") || exit
_stow_lib=${_stow_lib%/*}
DOTFILES=${_stow_lib%/*}
unset _stow_lib

# On a fresh Linux machine stow is not there yet, and linking comes before the
# package step, so offer to install it through apt right away (apt asks first).
require_stow() {
	if command -v stow &>/dev/null; then
		return 0
	fi
	if command -v apt-get &>/dev/null; then
		echo 'GNU Stow is not installed; installing it with apt first'
		if ((EUID == 0)); then
			apt-get install stow
		else
			sudo apt-get install stow
		fi
		if command -v stow &>/dev/null; then
			return 0
		fi
	fi
	echo 'error: GNU Stow is not installed (apt install stow)' >&2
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

# stow_opts <pkg>: sets stow_args to the options for that package.
stow_opts() {
	local fold
	stow_args=(-d "$DOTFILES" -t "$HOME" --no-folding)
	for fold in "${FOLDING_PACKAGES[@]}"; do
		if [[ $1 == "$fold" ]]; then
			stow_args=(-d "$DOTFILES" -t "$HOME")
		fi
	done
}

apply_packages() {
	local pkg err line
	local failed=false
	for pkg in "$@"; do
		if [[ ! -d $DOTFILES/$pkg ]]; then
			echo "error: no such stow package: $pkg" >&2
			failed=true
			continue
		fi
		stow_opts "$pkg"
		if ! err=$(stow -n "${stow_args[@]}" -R "$pkg" 2>&1); then
			echo "conflict in package '$pkg':" >&2
			while IFS= read -r line; do
				echo "    $line"
			done <<< "$err" >&2
			failed=true
		fi
	done

	if $failed; then
		echo >&2
		echo 'nothing was applied. resolve the conflicts above --' \
		    'usually a real file' >&2
		echo 'sits where a symlink should go,' \
		    'so move it aside first:' >&2
		echo '    mv ~/.tmux.conf ~/.tmux.conf.backup' >&2
		exit 1
	fi

	# scripts/post-stow-<pkg>.sh, where there is one, does what linking
	# alone cannot, for every profile that applies <pkg>
	for pkg in "$@"; do
		echo "applying $pkg"
		stow_opts "$pkg"
		stow "${stow_args[@]}" -R "$pkg" || exit
		if [[ -x $DOTFILES/scripts/post-stow-$pkg.sh ]]; then
			"$DOTFILES/scripts/post-stow-$pkg.sh" || exit
		fi
	done
}
