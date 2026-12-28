# Bash functions

# --- message helpers, shared by the functions below ---------------------------
# Markers: [*] info, [+] success, [!] warning, [-] failure.
# Info and success go to stdout. Warnings and failures go to stderr, prefixed
# with the calling function's name (GNU "program: message" style).
# Colour only when the stream is a terminal and NO_COLOR is unset.
_msg() {
	# usage: _msg <fd> <marker> <sgr-colour> <text...>
	local fd=$1 marker=$2 colour=$3
	shift 3
	if [[ -t $fd && -z ${NO_COLOR-} ]]; then
		printf '\e[%sm%s\e[0m %s\n' "$colour" "$marker" "$*" >&"$fd"
	else
		printf '%s %s\n' "$marker" "$*" >&"$fd"
	fi
}

_msg_info() {
	_msg 1 '[*]' '1;36' "$*"
}

_msg_ok() {
	_msg 1 '[+]' '1;32' "$*"
}

_msg_warn() {
	_msg 2 '[!]' '1;33' "${FUNCNAME[1]:-bash}: $*"
}

_msg_err() {
	_msg 2 '[-]' '1;31' "${FUNCNAME[1]:-bash}: $*"
}

# full update for apt/pacman, Homebrew, flatpak and more.
# Keeps going after a failed step, then returns 1 if any step failed.
upall() {
	local failed=false
	local pk="$HOME/.dotfiles/scripts/install-packages.sh"
	local tmo=()

	# only apt and pacman need root. Homebrew refuses to run under sudo, so
	# on a Mac there is nothing to ask a password for.
	if command -v apt &> /dev/null || command -v pacman &> /dev/null; then
		if ! sudo -v; then
			_msg_err 'sudo authentication failed'
			return 1
		fi
	fi
	_msg_info 'Starting full system upgrade.'
	sleep 1

	# update system packages
	if command -v apt &> /dev/null; then
		_msg_info 'Updating apt packages.'
		sleep 1
		if ! sudo apt -y update || ! sudo apt -y full-upgrade \
		    || ! sudo apt autoremove; then
			_msg_err 'apt upgrade failed;' \
			    'check your internet connection and try again'
			failed=true
		fi
	elif command -v pacman &> /dev/null; then
		_msg_info 'Updating pacman packages.'
		sleep 1
		if ! sudo pacman -Syu; then
			_msg_err 'pacman upgrade failed'
			failed=true
		fi
	fi

	# update Homebrew (macOS, or Linuxbrew alongside apt/pacman). As the
	# user, never sudo. `upgrade` covers casks too, except ones that update
	# themselves.
	if command -v brew &> /dev/null; then
		_msg_info 'Updating Homebrew packages.'
		sleep 1
		if ! brew update || ! brew upgrade || ! brew cleanup; then
			_msg_err 'Homebrew update failed;' \
			    'check the output above'
			failed=true
		fi
	fi

	# update flatpak (if installed)
	if command -v flatpak &> /dev/null; then
		_msg_info 'Updating flatpaks.'
		sleep 1
		if ! flatpak -y update; then
			_msg_err 'flatpak update failed'
			failed=true
		fi
	fi

	# tools installed from upstream releases by ./install.sh (Linux; on a
	# Mac, Homebrew above covers them). Only the ones that installer put in
	# place.
	if [[ $OSTYPE == linux* && -x $pk ]]; then
		_msg_info 'Updating tools installed from upstream releases.'
		sleep 1
		if ! "$pk" --upgrade; then
			_msg_err 'upstream tool update failed'
			failed=true
		fi
	fi

	# update tldr/tealdeer (a cache refresh: a warning, not a failure)
	if command -v tldr &> /dev/null; then
		_msg_info 'Updating tldr/tealdeer caches.'
		sleep 1
		# macOS has no timeout(1) unless coreutils is installed
		if command -v timeout &> /dev/null; then
			tmo=(timeout --kill-after 30s 10s)
		fi
		if ! "${tmo[@]}" tldr --update; then
			_msg_warn 'tldr update failed or took too long;' \
			    'skipping'
		fi
	fi

	if $failed; then
		_msg_err 'system upgrade finished with errors (see above)'
		return 1
	fi
	_msg_ok 'System upgrade complete!'
}

# pull every git repo directly under a directory (default ~/Code).
# Fetch, then fast-forward only: never merges or rebases. Anything that is not
# a clean fast-forward is reported for you to deal with. Returns 1 if any repo
# failed or needs attention.
pullall() {
	if [[ $1 == -h || $1 == --help ]]; then
		printf 'usage: pullall [dir]\n'
		printf 'Fetch and fast-forward every git repo in dir'
		printf ' (default: ~/Code).\n'
		printf 'Never merges or rebases; diverged or blocked repos'
		printf ' are reported.\n'
		return 0
	fi

	local base=${1:-$HOME/Code}
	local exclude=(cyberlab-infra)   # repo directory names to leave alone
	local fetch_timeout=60           # seconds per fetch

	if [[ ! -d $base ]]; then
		_msg_err "not a directory: $base"
		return 2
	fi

	local n_updated=0 n_current=0 n_skipped=0
	local problems=()
	local dir name ex skip gitdir branch remote out rc ahead behind dirty

	# macOS has no timeout(1) unless coreutils is installed; ssh's
	# ConnectTimeout below still stops a dead host from hanging the run
	local tmo=()
	if command -v timeout &> /dev/null; then
		tmo=(timeout "$fetch_timeout")
	fi

	# no password prompts, no hangs: fail fast and report instead
	local ssh_command='ssh -o BatchMode=yes -o ConnectTimeout=10'

	_msg_info "Pulling git repos in $base"
	for dir in "$base"/*/; do
		dir=${dir%/}
		name=${dir##*/}
		# not a repo (.git may be a file)
		[[ -e $dir/.git ]] || continue

		skip=false
		for ex in "${exclude[@]}"; do
			if [[ $name == "$ex" ]]; then
				skip=true
				break
			fi
		done
		if $skip; then
			_msg_info "$name: excluded"
			((n_skipped++))
			continue
		fi

		if ! gitdir=$(git -C "$dir" rev-parse --absolute-git-dir \
		    2>/dev/null); then
			_msg_err "$name: not a valid git repository"
			problems+=("$name")
			continue
		fi

		# an unfinished operation: touching it could make things worse
		if [[ -e $gitdir/MERGE_HEAD || -d $gitdir/rebase-merge
		    || -d $gitdir/rebase-apply || -e $gitdir/CHERRY_PICK_HEAD
		    || -e $gitdir/REVERT_HEAD || -e $gitdir/BISECT_LOG ]]; then
			_msg_warn "$name: merge, rebase, cherry-pick or" \
			    'bisect in progress; finish it first'
			problems+=("$name")
			continue
		fi

		if ! branch=$(git -C "$dir" symbolic-ref --quiet --short \
		    HEAD); then
			_msg_info "$name: skipped (detached HEAD)"
			((n_skipped++))
			continue
		fi

		if [[ -z $(git -C "$dir" remote) ]]; then
			_msg_info "$name: skipped (no remote)"
			((n_skipped++))
			continue
		fi

		remote=$(git -C "$dir" config --get "branch.$branch.remote")
		if [[ -z $remote ]]; then
			_msg_info "$name: skipped ($branch has no upstream)"
			((n_skipped++))
			continue
		fi

		out=$(GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND="$ssh_command" \
		    "${tmo[@]}" git -C "$dir" fetch --quiet --prune \
		    "$remote" 2>&1)
		rc=$?
		if ((rc == 124)); then
			_msg_err "$name: fetch from $remote timed out" \
			    "after ${fetch_timeout}s"
			problems+=("$name")
			continue
		elif ((rc != 0)); then
			_msg_err "$name: fetch from $remote failed:" \
			    "${out%%$'\n'*}"
			problems+=("$name")
			continue
		fi

		if ! out=$(git -C "$dir" rev-list --left-right --count \
		    'HEAD...@{upstream}' 2>&1); then
			_msg_err "$name: upstream of $branch is gone:" \
			    "${out%%$'\n'*}"
			problems+=("$name")
			continue
		fi
		read -r ahead behind <<< "$out"

		dirty=''
		if [[ -n $(git -C "$dir" status --porcelain) ]]; then
			dirty=' (uncommitted changes)'
		fi

		if ((ahead && behind)); then
			_msg_warn "$name: $branch has diverged" \
			    "(ahead $ahead, behind $behind);" \
			    'merge or rebase by hand'
			problems+=("$name")
		elif ((behind)); then
			# git refuses (and changes nothing) if local changes
			# would be overwritten
			if out=$(git -C "$dir" merge --ff-only --quiet \
			    '@{upstream}' 2>&1); then
				_msg_ok "$name: updated," \
				    "$behind new commit(s)$dirty"
				((n_updated++))
			elif [[ $out == *'would be overwritten'* ]]; then
				_msg_warn "$name: $behind new commit(s)" \
				    'not pulled: they touch files with' \
				    'uncommitted changes; commit or stash first'
				problems+=("$name")
			else
				_msg_warn "$name: fast-forward blocked:" \
				    "${out%%$'\n'*}"
				problems+=("$name")
			fi
		elif ((ahead)); then
			_msg_info "$name: $ahead unpushed commit(s)$dirty"
			((n_current++))
		else
			_msg_info "$name: up to date$dirty"
			((n_current++))
		fi
	done

	printf '\n'
	_msg_info "Done: $n_updated updated, $n_current up to date," \
	    "$n_skipped skipped, ${#problems[@]} need attention."
	if ((${#problems[@]} > 0)); then
		_msg_warn "check: ${problems[*]}"
		return 1
	fi
	return 0
}

# quick bash refresh: the same reload as the `reload` alias (~/.profile, then
# ~/.bashrc), plus cd ~ and a clear screen
refresh() {
	cd "$HOME" || return 1
	clear
	# shellcheck source=/dev/null
	source ~/.profile && source ~/.bashrc
}

# empty the cache directory, after showing its size and asking first.
# Running apps rebuild their caches, but close big ones (browsers) first.
cacheclean() {
	local dir=${XDG_CACHE_HOME:-$HOME/.cache} size reply

	# never let a strange XDG_CACHE_HOME point this at / or $HOME
	if [[ -z $dir || $dir == / || $dir == "$HOME" ||
	    $dir == "$HOME/" ]]; then
		_msg_err "refusing to empty $dir"
		return 1
	fi
	if [[ ! -d $dir ]]; then
		_msg_info "nothing to clean: $dir does not exist"
		return 0
	fi

	read -r size _ < <(du -sh "$dir" 2> /dev/null)
	read -r -p "[?] Delete everything in $dir ($size)? [y/N] " reply
	if [[ $reply != [yY]* ]]; then
		_msg_info "left $dir alone"
		return 0
	fi

	# find, not rm $dir/*: the glob skips dotfiles and fails on huge
	# directories
	if ! find "$dir" -mindepth 1 -maxdepth 1 -exec rm -rf -- {} +; then
		_msg_err "some files in $dir could not be removed"
		return 1
	fi
	_msg_ok "emptied $dir (was $size)"
}

# mkdir <dir> + cd <dir>
mkcd() {
	if (($# < 1)); then
		echo 'usage: mkcd <dir>'
		return 1
	fi
	mkdir -p "$1" && cd "$1" || return 1
}

# --- sudo editing: sv, snvim, svim -------------------------------------------
# Edit files as root without running the editor as root. Each file goes to:
#   - the editor, no sudo, if you can write it already (or create it)
#   - sudoedit (sudo -e) otherwise: the editor runs as you on a temporary
#     copy, so it loads your config, and sudo writes it back when you quit
# sudoedit takes no directories or editor options, and refuses a file in a
# directory you can write (it could be swapped for a link mid-edit). With
# any of those, or no file at all, everything falls back to
# `sudo <editor>`, which runs as root with root's config, and says so.
_sudo_edit() {
	# usage: _sudo_edit <caller> <editor command> [file...]
	local caller=$1 editor=$2
	shift 2
	local -a cmd mine=() theirs=()
	local f dir root=false
	read -ra cmd <<< "$editor"
	(($#)) || root=true
	for f; do
		if [[ $f == */* ]]; then
			dir=${f%/*}
			dir=${dir:-/}
		else
			dir=.
		fi
		if [[ $f == [-+]* || -d $f ]]; then
			root=true
		elif [[ -w $f || ( ! -e $f && -w $dir ) ]]; then
			mine+=("$f")
		elif [[ -w $dir ]]; then
			root=true
		else
			theirs+=("$f")
		fi
	done

	if $root; then
		_msg 2 '[!]' '1;33' \
		    "$caller: running ${cmd[0]} as root, with root's config"
		sudo "${cmd[@]}" "$@"
		return
	fi
	if ((${#mine[@]})); then
		"${cmd[@]}" "${mine[@]}" || return
	fi
	if ((${#theirs[@]})); then
		SUDO_EDITOR=$editor sudo -e "${theirs[@]}"
	fi
}

# Defined as aliases before; clear those so a reload can define these.
unalias sv snvim svim 2> /dev/null

sv() {
	_sudo_edit sv "${EDITOR:-vi}" "$@"
}

if command -v nvim &> /dev/null; then
	snvim() {
		_sudo_edit snvim nvim "$@"
	}
elif command -v vim &> /dev/null; then
	svim() {
		_sudo_edit svim vim "$@"
	}
fi

# extract any standard archive filetype
extract() {
	if (($# < 1)); then
		echo 'usage: extract <archive>'
		return 1
	fi

	if [[ ! -f $1 ]]; then
		echo "extract: not a file: $1"
		return 1
	fi

	case $1 in
		*.tar.bz2) tar xjf "$1" ;;
		*.tar.gz) tar xzf "$1" ;;
		*.bz2) bunzip2 "$1" ;;
		*.rar) unrar x "$1" ;;
		*.gz) gunzip "$1" ;;
		*.tar) tar xf "$1" ;;
		*.tbz2) tar xjf "$1" ;;
		*.tgz) tar xzf "$1" ;;
		*.zip) unzip "$1" ;;
		*.7z) 7z x "$1" ;;
		*)
			echo "extract: unknown archive type: $1"
			return 1
			;;
	esac
}

# detect and activate python virtual environment
activate() {
	if [[ -d .venv ]]; then
		# shellcheck source=/dev/null
		source .venv/bin/activate
	elif [[ -d venv ]]; then
		# shellcheck source=/dev/null
		source venv/bin/activate
	else
		echo 'No virtual environment detected.'
	fi
}

# list the layout names tlayout knows, one per line
_tlayout_names() {
	local f
	for f in "${XDG_CONFIG_HOME:-$HOME/.config}"/tmux/layouts/*.tmux; do
		[[ -e $f ]] || continue
		f=${f##*/}
		echo "${f%.tmux}"
	done
}

# open a saved tmux layout from ~/.config/tmux/layouts/<name>.tmux: a new window
# inside tmux, a new session outside it. With no name, list the layouts.
tlayout() {
	if [[ -z $1 ]]; then
		_tlayout_names
		return
	fi
	local file="${XDG_CONFIG_HOME:-$HOME/.config}/tmux/layouts/$1.tmux"
	if [[ ! -f $file ]]; then
		echo "tlayout: no such layout: $1" >&2
		return 1
	fi
	if [[ -n $TMUX ]]; then
		tmux new-window -n "$1" \; source-file "$file"
	else
		tmux new-session -s "$1" \; source-file "$file"
	fi
}

_tlayout_complete() {
	local cur=${COMP_WORDS[COMP_CWORD]}
	mapfile -t COMPREPLY < <(compgen -W "$(_tlayout_names)" -- "$cur")
}
complete -F _tlayout_complete tlayout

# tab-complete running tmux session names for the tmrm alias (kill-session -t)
_tmux_sessions_complete() {
	local cur=${COMP_WORDS[COMP_CWORD]} sessions
	sessions=$(tmux ls -F '#{session_name}' 2>/dev/null)
	mapfile -t COMPREPLY < <(compgen -W "$sessions" -- "$cur")
}
complete -F _tmux_sessions_complete tmrm
