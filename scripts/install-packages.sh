#!/usr/bin/env bash
# Install the tools this repo's config uses. See docs/packages.md.
#
#   install-packages.sh base|popos [--dry-run] [--upstream-only]
#                                  [--no-recommends]
#       install what the profile lists and this machine is missing
#       (--no-recommends: apt skips Recommends, for a lean install)
#   install-packages.sh --upgrade [--dry-run]
#       update the upstream tools this script put in place (upall runs this)
#
# Two sources, both listed in packages/:
#   apt-<profile>.txt  apt packages. Only missing ones are installed, and apt
#                      asks first. Upgrading them is apt's job.
#   upstream.txt       tools apt has no usable version of. They come from the
#                      project's GitHub releases into ~/.local, with no sudo
#                      (fastfetch's .deb is the exception). Every download is
#                      checked against the SHA-256 that GitHub records for the
#                      release file before it is unpacked; shellcheck is pinned
#                      to the version and hash CI uses.
set -uo pipefail

script=$(realpath "$0") || exit
script=${script%/*}
DOTFILES=${script%/*}
PKG_DIR="$DOTFILES/packages"
LOCAL="$HOME/.local"
BIN="$LOCAL/bin"
STATE="${XDG_STATE_HOME:-$LOCAL/state}/dotfiles"
WORKFLOW="$DOTFILES/.github/workflows/shellcheck.yml"

# Tools installed here go to ~/.local/bin, which the login shell adds to PATH
# only if it existed at login. On a new machine it does not, so add it here,
# or every run would miss what the last run installed and download it again.
if [[ :$PATH: != *":$BIN:"* ]]; then
	PATH="$BIN:$PATH"
fi

# curl: give up on a stalled download (under 1 KB/s for 60 s) instead of
# hanging; --retry then tries again. Slow but moving downloads still finish.
CURL=(
	curl -fsSL --proto '=https' --tlsv1.2 --connect-timeout 20
	--speed-limit 1024 --speed-time 60
)

# --- messages: the same markers as ~/.bash_functions ------------------------
if [[ -t 1 && -z ${NO_COLOR-} ]]; then
	C_I=$'\e[1;36m'
	C_O=$'\e[1;32m'
	C_W=$'\e[1;33m'
	C_E=$'\e[1;31m'
	C_0=$'\e[0m'
else
	C_I=''
	C_O=''
	C_W=''
	C_E=''
	C_0=''
fi

info() {
	printf '%s[*]%s %s\n' "$C_I" "$C_0" "$*"
}

ok() {
	printf '%s[+]%s %s\n' "$C_O" "$C_0" "$*"
}

warn() {
	printf '%s[!]%s install-packages: %s\n' "$C_W" "$C_0" "$*" >&2
}

err() {
	printf '%s[-]%s install-packages: %s\n' "$C_E" "$C_0" "$*" >&2
}

usage() {
	sed -n '2,10s/^# \{0,1\}//p' "$0"
}

# --- arguments ----------------------------------------------------------------
mode=''
profile=''
dry=false
upstream_only=false
apt_opts=()   # extra apt-get install options (--no-recommends)
for arg in "$@"; do
	case $arg in
		base|popos)
			mode=install
			profile=$arg
			;;
		--upgrade)
			mode=upgrade
			;;
		--dry-run)
			dry=true
			;;
		--upstream-only)
			upstream_only=true
			;;
		--no-recommends)
			apt_opts=(--no-install-recommends)
			;;
		-h|--help)
			usage
			exit 0
			;;
		*)
			err "unknown argument: $arg"
			usage >&2
			exit 2
			;;
	esac
done
if [[ -z $mode ]]; then
	usage >&2
	exit 2
fi

if [[ $OSTYPE != linux* ]]; then
	err 'Linux only; on a Mac the Brewfile does this job'
	exit 1
fi

case $HOSTTYPE in
	x86_64)
		ARCH=x86_64
		;;
	aarch64|arm64)
		ARCH=aarch64
		;;
	*)
		ARCH=other
		;;
esac

SUDO=()
if ((EUID != 0)); then
	SUDO=(sudo)
fi

TMP=$(mktemp -d) || exit
trap 'rm -rf "$TMP"' EXIT

# run <cmd...>: run it, or in --dry-run only say what would run
run() {
	if $dry; then
		printf '    would run: %s\n' "$*"
	else
		"$@"
	fi
}

# version_lt A B: true if version A is older than version B
version_lt() {
	local oldest
	[[ $1 != "$2" ]] || return 1
	read -r oldest < <(printf '%s\n%s\n' "$1" "$2" | sort -V)
	[[ $oldest == "$1" ]]
}

# version_of <binary>: the first x.y[.z] in its --version output
version_of() {
	local out
	out=$("$1" --version 2>/dev/null)
	if [[ $out =~ [0-9]+\.[0-9]+(\.[0-9]+)? ]]; then
		echo "${BASH_REMATCH[0]}"
	fi
}

# list_words <file>...: the first word of every line, minus # comments
list_words() {
	local f line word
	for f in "$@"; do
		while IFS= read -r line; do
			read -r word _ <<< "${line%%#*}"
			if [[ -n $word ]]; then
				echo "$word"
			fi
		done < "$f"
	done
}

# apt_candidate <pkg>: the version apt would install, or (none)
apt_candidate() {
	local key value
	while read -r key value _; do
		if [[ $key == Candidate: ]]; then
			echo "$value"
			return
		fi
	done < <(apt-cache policy "$1" 2>/dev/null)
}

# --- apt ---------------------------------------------------------------------
apt_lists_empty() {
	! compgen -G '/var/lib/apt/lists/*_Packages*' >/dev/null
}

apt_step() {
	local p cand
	local lists=(apt-base.txt) want=() missing=() unavailable=()
	if [[ $profile == popos ]]; then
		lists+=(apt-popos.txt)
	fi

	if ! command -v apt-get >/dev/null; then
		warn 'no apt-get on this machine; skipping the apt packages'
		return 0
	fi
	if apt_lists_empty; then
		info 'apt has no package lists yet; updating them'
		run "${SUDO[@]}" apt-get update || return 1
	fi

	mapfile -t want < <(list_words "${lists[@]/#/$PKG_DIR/}" | sort -u)
	for p in "${want[@]}"; do
		if [[ $(dpkg-query -W -f='${Status}' "$p" 2>/dev/null) == \
		    'install ok installed' ]]; then
			continue
		fi
		cand=$(apt_candidate "$p")
		if [[ -z $cand || $cand == '(none)' ]]; then
			unavailable+=("$p")
		else
			missing+=("$p")
		fi
	done

	if ((${#unavailable[@]} > 0)); then
		warn "not available from apt here, skipped: ${unavailable[*]}"
	fi
	if ((${#missing[@]} == 0)); then
		ok "apt: everything in ${lists[*]} is installed"
		return 0
	fi
	info "apt: installing ${missing[*]}"
	if ! run "${SUDO[@]}" apt-get install "${apt_opts[@]}" \
	    "${missing[@]}"; then
		err 'apt-get install failed'
		return 1
	fi
}

# --- GitHub releases ---------------------------------------------------------
# release_json <owner/repo> [tag]: write the release's JSON to $TMP/release.json
release_json() {
	local url="https://api.github.com/repos/$1/releases/latest"
	if [[ -n ${2-} ]]; then
		url="https://api.github.com/repos/$1/releases/tags/$2"
	fi
	if ! "${CURL[@]}" --retry 2 --retry-all-errors \
	    -H 'Accept: application/vnd.github+json' \
	    -H 'X-GitHub-Api-Version: 2022-11-28' \
	    -o "$TMP/release.json" "$url"; then
		err "could not read $url" \
		    "(offline, or GitHub's 60 requests/hour limit)"
		return 1
	fi
}

release_tag() {
	jq -r '.tag_name' "$TMP/release.json"
}

# download_verified <url> <sha256> <dest>
download_verified() {
	if ! "${CURL[@]}" --retry 3 --retry-all-errors -o "$3" "$1"; then
		err "download failed: $1"
		return 1
	fi
	if ! sha256sum -c --quiet - &>/dev/null <<< "$2  $3"; then
		rm -f "$3"
		err "checksum mismatch for ${1##*/}; deleted it"
		return 1
	fi
}

# fetch_asset <name-regex> <dest>: download the one release file whose name
# matches, after checking it against the SHA-256 GitHub recorded for it
fetch_asset() {
	local re=$1 dest=$2 n name url digest
	n=$(jq --arg re "$re" \
	    '[.assets[] | select(.name | test($re))] | length' \
	    "$TMP/release.json")
	if [[ $n != 1 ]]; then
		err "expected one release file matching /$re/, found $n"
		return 1
	fi
	IFS=$'\t' read -r name url digest < <(jq -r --arg re "$re" '
		.assets[] | select(.name | test($re))
		| [.name, .browser_download_url, (.digest // "")] | @tsv
	' "$TMP/release.json")
	if [[ $digest != sha256:* ]]; then
		err "$name: GitHub has no SHA-256 for this file;" \
		    'not installing it unverified'
		return 1
	fi
	download_verified "$url" "${digest#sha256:}" "$dest"
}

# replace_dir <new> <dest>: swap a freshly unpacked directory into place
replace_dir() {
	mkdir -p "${2%/*}" || return 1
	rm -rf "$2.old" || return 1
	if [[ -e $2 ]]; then
		mv "$2" "$2.old" || return 1
	fi
	mv "$1" "$2" || return 1
	rm -rf "$2.old"
}

# first_dir <glob>: the first directory matching a glob in $TMP
first_dir() {
	local d
	for d in "$TMP"/$1/; do
		if [[ -d $d ]]; then
			echo "${d%/}"
			return 0
		fi
	done
	return 1
}

# --- recipes: one per upstream tool ------------------------------------------
# managed_path <tool>: where this script installs it. A tool found there is one
# this script manages, so upall updates it (apollo's hand installs live in the
# same places and are adopted that way).
managed_path() {
	case $1 in
		neovim) echo "$LOCAL/nvim/bin/nvim" ;;
		kitty) echo "$LOCAL/kitty.app/bin/kitty" ;;
		tealdeer) echo "$BIN/tldr" ;;
		uv) echo "$BIN/uv" ;;
		shellcheck) echo "$BIN/shellcheck" ;;
		xmake) echo "$BIN/xmake" ;;
		delta) echo "$BIN/delta" ;;
		*) echo '' ;;
	esac
}

command_of() {
	case $1 in
		neovim) echo nvim ;;
		tealdeer) echo tldr ;;
		*) echo "$1" ;;
	esac
}

# apt_name <tool>: its apt package, for tools apt installs where it can
apt_name() {
	case $1 in
		fastfetch) echo fastfetch ;;
		delta) echo git-delta ;;
		*) echo '' ;;
	esac
}

# asset_re <tool> <version>: the release file for this machine
asset_re() {
	local v=${2//./\\.}
	case $1:$ARCH in
		neovim:x86_64) echo '^nvim-linux-x86_64\.tar\.gz$' ;;
		neovim:aarch64) echo '^nvim-linux-arm64\.tar\.gz$' ;;
		kitty:x86_64) echo "^kitty-$v-x86_64\\.txz\$" ;;
		kitty:aarch64) echo "^kitty-$v-arm64\\.txz\$" ;;
		tealdeer:x86_64) echo '^tealdeer-linux-x86_64-musl$' ;;
		tealdeer:aarch64) echo '^tealdeer-linux-aarch64-musl$' ;;
		uv:x86_64) echo '^uv-x86_64-unknown-linux-gnu\.tar\.gz$' ;;
		uv:aarch64) echo '^uv-aarch64-unknown-linux-gnu\.tar\.gz$' ;;
		xmake:*) echo '^xmake-bundle-v[0-9.]+\.cosmocc$' ;;
		fastfetch:x86_64) echo '^fastfetch-linux-amd64\.deb$' ;;
		fastfetch:aarch64) echo '^fastfetch-linux-aarch64\.deb$' ;;
		nerd-font:*) echo '^JetBrainsMono\.tar\.xz$' ;;
		# musl: a static build for any glibc (arm64 has gnu only)
		delta:x86_64)
			echo "^delta-$v-x86_64-unknown-linux-musl\\.tar\\.gz\$"
			;;
		delta:aarch64)
			echo "^delta-$v-aarch64-unknown-linux-gnu\\.tar\\.gz\$"
			;;
		*) echo '' ;;
	esac
}

# unpack_<tool> <downloaded-file> <version>: put it in place
unpack_neovim() {
	local d
	tar -xzf "$1" -C "$TMP" || return 1
	d=$(first_dir 'nvim-linux-*') || return 1
	replace_dir "$d" "$LOCAL/nvim" || return 1
	mkdir -p "$BIN" || return 1
	ln -sfn "$LOCAL/nvim/bin/nvim" "$BIN/nvim"
}

unpack_kitty() {
	local app="$LOCAL/kitty.app" apps="$LOCAL/share/applications" f
	local icon="$app/share/icons/hicolor/256x256/apps/kitty.png"
	mkdir -p "$TMP/kitty.app" || return 1
	tar -xJf "$1" -C "$TMP/kitty.app" || return 1
	replace_dir "$TMP/kitty.app" "$app" || return 1
	mkdir -p "$BIN" || return 1
	ln -sfn "$app/bin/kitty" "$BIN/kitty" || return 1
	ln -sfn "$app/bin/kitten" "$BIN/kitten" || return 1
	# desktop entries, as kitty's install docs do it; only if there are none
	# yet
	if [[ ! -e $apps/kitty.desktop ]]; then
		mkdir -p "$apps" || return 1
		for f in kitty.desktop kitty-open.desktop; do
			[[ -e $app/share/applications/$f ]] || continue
			sed -e "s|Icon=kitty|Icon=$icon|g" \
			    -e "s|Exec=kitty|Exec=$app/bin/kitty|g" \
			    "$app/share/applications/$f" > "$apps/$f" \
			    || return 1
		done
	fi
	# the custom icon, if the kitty package has one (docs/desktop.md)
	"$DOTFILES/scripts/post-stow-kitty.sh"
}

unpack_tealdeer() {
	install -D -m 755 "$1" "$BIN/tldr" || return 1
	if ! "$BIN/tldr" --update &>/dev/null; then
		warn 'tldr installed, but its page cache did not download;' \
		    'run: tldr --update'
	fi
}

unpack_uv() {
	local d
	tar -xzf "$1" -C "$TMP" || return 1
	d=$(first_dir 'uv-*') || return 1
	install -D -m 755 "$d/uv" "$BIN/uv" || return 1
	install -m 755 "$d/uvx" "$BIN/uvx"
}

unpack_xmake() {
	install -D -m 755 "$1" "$BIN/xmake"
}

unpack_delta() {
	local d
	tar -xzf "$1" -C "$TMP" || return 1
	d=$(first_dir 'delta-*') || return 1
	install -D -m 755 "$d/delta" "$BIN/delta"
}

unpack_fastfetch() {
	"${SUDO[@]}" apt-get install -y "${apt_opts[@]}" "$1" || return 1
	mkdir -p "$STATE" || return 1
	printf '%s\n' "$2" > "$STATE/fastfetch.version"
}

unpack_nerd-font() {
	local dir="$LOCAL/share/fonts/JetBrainsMonoNerd"
	mkdir -p "$TMP/font" || return 1
	tar -xJf "$1" -C "$TMP/font" || return 1
	replace_dir "$TMP/font" "$dir" || return 1
	if command -v fc-cache >/dev/null; then
		fc-cache -f "$dir" >/dev/null
	fi
	mkdir -p "$STATE" || return 1
	printf '%s\n' "$2" > "$STATE/nerd-font.version"
}

# install_github <tool> <repo>: install the latest release
install_github() {
	local tool=$1 repo=$2 tag v re file
	release_json "$repo" || return 1
	tag=$(release_tag)
	v=${tag#v}
	re=$(asset_re "$tool" "$v")
	if [[ -z $re ]]; then
		warn "$tool: no release file for $ARCH; skipped"
		return 0
	fi
	if $dry; then
		printf '    would install %s %s from github.com/%s\n' \
		    "$tool" "$v" "$repo"
		return 0
	fi
	file="$TMP/$tool.download"
	if [[ $tool == fastfetch ]]; then
		file="$TMP/fastfetch.deb"
	fi
	fetch_asset "$re" "$file" || return 1
	if ! "unpack_$tool" "$file" "$v"; then
		err "$tool: unpacking failed"
		return 1
	fi
	ok "$tool $v installed"
}

# workflow_value <key> <regex>: a value from the CI workflow's env: block
workflow_value() {
	local key value
	while read -r key value _; do
		if [[ $key == "$1:" && $value =~ ^$2 ]]; then
			echo "${BASH_REMATCH[0]}"
			return 0
		fi
	done < "$WORKFLOW"
}

# The shellcheck binary is pinned to CI's version and hash, so local runs flag
# what CI flags.
shellcheck_pin() {
	workflow_value SHELLCHECK_VERSION 'v[0-9.]*'
}

install_shellcheck() {
	local tag sha name url tarball="$TMP/shellcheck.tar.xz"
	tag=$(shellcheck_pin)
	if [[ -z $tag ]]; then
		err "shellcheck: no SHELLCHECK_VERSION in $WORKFLOW"
		return 1
	fi
	case $ARCH in
		x86_64)
			name="shellcheck-$tag.linux.x86_64.tar.xz"
			sha=$(workflow_value SHELLCHECK_SHA256 '[0-9a-f]{64}')
			;;
		aarch64)
			# CI pins x86_64 only; use GitHub's digest instead
			name="shellcheck-$tag.linux.aarch64.tar.xz"
			sha=''
			;;
		*)
			warn "shellcheck: no release file for $ARCH; skipped"
			return 0
			;;
	esac
	if $dry; then
		printf '    would install shellcheck %s (CI pin)' "${tag#v}"
		printf ' from github.com/koalaman/shellcheck\n'
		return 0
	fi
	if [[ -n $sha ]]; then
		url='https://github.com/koalaman/shellcheck/releases/download'
		url+="/$tag/$name"
		download_verified "$url" "$sha" "$tarball" || return 1
	else
		release_json koalaman/shellcheck "$tag" || return 1
		fetch_asset "^${name//./\\.}\$" "$tarball" || return 1
	fi
	tar -xJf "$tarball" -C "$TMP" || return 1
	install -D -m 755 "$TMP/shellcheck-$tag/shellcheck" "$BIN/shellcheck" \
	    || return 1
	ok "shellcheck ${tag#v} installed (CI pin)"
}

uv_bin() {
	if [[ -x $BIN/uv ]]; then
		echo "$BIN/uv"
	else
		command -v uv
	fi
}

# --- deciding what to do -----------------------------------------------------
# present <tool> <min>: true if a good enough copy is already installed
present() {
	local tool=$1 min=$2 cmd cur
	case $tool in
		nerd-font)
			command -v fc-list >/dev/null || return 1
			fc-list | grep -i 'JetBrainsMono.*Nerd Font' >/dev/null
			return
			;;
		fastfetch)
			command -v fastfetch >/dev/null
			return
			;;
	esac
	cmd=$(command -v "$(command_of "$tool")") || return 1
	[[ $min == - ]] && return 0
	if [[ $min == ci-pin ]]; then
		min=$(shellcheck_pin)
		min=${min#v}
	fi
	cur=$(version_of "$cmd")
	[[ -n $cur ]] && ! version_lt "$cur" "$min"
}

install_one() {
	local tool=$1 min=$2 source=$3 uv pkg
	if [[ $source == uv-tool ]]; then
		uv=$(uv_bin)
		if [[ -z $uv ]]; then
			if $dry; then
				printf '    would run: uv tool install'
				printf ' %s (after uv)\n' "$tool"
				return 0
			fi
			err "$tool: needs uv, which is not installed"
			return 1
		fi
		if "$uv" tool list 2>/dev/null | grep "^$tool " >/dev/null; then
			ok "$tool: installed (uv tool)"
			return 0
		fi
		if ! run "$uv" tool install "$tool"; then
			err "$tool: uv tool install failed"
			return 1
		fi
		$dry || ok "$tool installed (uv tool)"
		return 0
	fi

	if present "$tool" "$min"; then
		ok "$tool: installed"
		return 0
	fi
	if [[ $tool == shellcheck ]]; then
		install_shellcheck
		return
	fi
	# apt first where the distro has it: fastfetch (Debian trixie does,
	# Ubuntu 24.04 not) and delta (Ubuntu 24.04 does, 22.04 and Debian 12
	# not)
	pkg=$(apt_name "$tool")
	if [[ -n $pkg ]] && command -v apt-get >/dev/null \
	    && [[ $(apt_candidate "$pkg") =~ ^[0-9] ]]; then
		run "${SUDO[@]}" apt-get install "${apt_opts[@]}" "$pkg"
		return
	fi
	install_github "$tool" "${source#github:}"
}

# upgrade_one <tool> <source>: update a tool only if this script manages it
upgrade_one() {
	local tool=$1 source=$2 path cur latest pin
	case $tool in
		fastfetch|nerd-font)
			[[ -f $STATE/$tool.version ]] || return 0
			cur=$(< "$STATE/$tool.version")
			;;
		*)
			path=$(managed_path "$tool")
			[[ -n $path && -x $path ]] || return 0
			cur=$(version_of "$path")
			;;
	esac

	if [[ $tool == shellcheck ]]; then
		pin=$(shellcheck_pin)
		pin=${pin#v}
		if [[ $cur == "$pin" ]]; then
			ok "shellcheck: $cur (CI pin)"
			return 0
		fi
		install_shellcheck
		return
	fi

	release_json "${source#github:}" || return 1
	latest=$(release_tag)
	latest=${latest#v}
	if [[ -n $cur ]] && ! version_lt "$cur" "$latest"; then
		ok "$tool: $cur is the latest"
		return 0
	fi
	info "$tool: ${cur:-unknown} -> $latest"
	install_github "$tool" "${source#github:}"
}

# --- main --------------------------------------------------------------------
failed=()
upstream=()
while IFS= read -r line; do
	read -r tool profiles min source _ <<< "${line%%#*}"
	if [[ -n $source ]]; then
		upstream+=("$tool $profiles $min $source")
	fi
done < "$PKG_DIR/upstream.txt"

if [[ $mode == install ]]; then
	info "Installing packages for the $profile profile"
	if ! $upstream_only; then
		apt_step || failed+=(apt)
	fi
	for line in "${upstream[@]}"; do
		read -r tool profiles min source <<< "$line"
		[[ ,$profiles, == *",$profile,"* ]] || continue
		install_one "$tool" "$min" "$source" || failed+=("$tool")
	done
else
	info 'Updating tools installed from upstream releases'
	for line in "${upstream[@]}"; do
		read -r tool profiles min source <<< "$line"
		[[ $source == github:* ]] || continue
		upgrade_one "$tool" "$source" || failed+=("$tool")
	done
	uv=$(uv_bin)
	if [[ -n $uv ]]; then
		run "$uv" tool upgrade --all || failed+=(uv-tools)
	fi
fi

if ((${#failed[@]} > 0)); then
	err "finished with problems: ${failed[*]}"
	exit 1
fi
ok 'packages: done'
