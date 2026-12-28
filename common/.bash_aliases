# +---------------------------------------+
# |      JAlexLong's shortcut stash       |
# |---------------------------------------+

# Welcome to my personal bash aliases!
# (C) 2024-2026 by JAlexLong

# include optional aliases
#
# `source dir/*` does NOT source every match: source takes ONE file and treats
# any remaining words as positional parameters ($1, $2, ...) for it. So only
# the first file was ever loaded, and the rest silently became arguments to
# it. On an empty directory the glob stays literal and source errors on
# startup instead.
if [[ -d ~/.local/aliases ]]; then
	for _alias_file in ~/.local/aliases/*; do
		# shellcheck source=/dev/null
		[[ -r $_alias_file ]] && . "$_alias_file"
	done
	unset _alias_file
fi

# bash config reload in-place
alias reload='source ~/.profile && source ~/.bashrc'

# print PATH nicely, one directory per line. A function, not an alias, so
# the expansion needs no nested quoting; unalias first for the reason given
# at the ip aliases below.
unalias path 2> /dev/null
path() {
	printf '%s\n' "${PATH//:/$'\n'}"
}

# query command paths and aliases
alias cv='command -v'

# Command upgrades
# ls
#
# The tree aliases (lt/lst/ltl) live inside each branch on purpose. -T and
# --level are eza/exa flags; GNU ls has neither, and `ls -aHT --level=3` there
# fails outright with "invalid tab size". Defining them once outside the
# conditional silently broke them on any machine without eza installed.
if command -v eza &> /dev/null; then
	# --icons=auto, never a bare --icons: in eza 0.23 the value is
	# optional, so `ls /var/root` parsed /var/root as the --icons value and
	# failed with "invalid value '/var/root' for '--icons'". Only a
	# following word that starts with - (ll, la) slipped through.
	alias ls='eza --color=auto --group-directories-first --icons=auto'
	alias \
		lt='eza -aHT --level=3' \
		ltl='eza -lahHT --level=3'
elif command -v exa &> /dev/null; then
	alias ls='exa --color=auto --group-directories-first'
	alias \
		lt='exa -aHT --level=3' \
		ltl='exa -lahHT --level=3'
else
	# --color=auto, never =always: `always` emits escape codes even when
	# stdout is a pipe, so `ls | grep '^name$'` stops matching.
	alias ls='ls --color=auto'
	if command -v tree &> /dev/null; then
		alias \
			lt='tree -a -L 3' \
			ltl='tree -a -L 3 -p -h'
	fi
fi

# vi/vim/nvim. snvim and svim use sudoedit like sv below, with that
# editor named, so it runs as you with your config rather than root's.
if command -v nvim &> /dev/null; then
	alias \
		snvim='SUDO_EDITOR=nvim sudo -e'
elif command -v vim &> /dev/null; then
	alias \
		vi='vim' \
		svim='SUDO_EDITOR=vim sudo -e'
fi

# v opens whatever $EDITOR is. Single quotes, like the quick-config aliases
# below: $EDITOR expands when the alias runs, so a later change to it is
# followed, and an empty EDITOR falls back to vi.
#
# sv edits a root-owned file with sudoedit rather than `sudo $EDITOR`: the
# editor runs as you on a temporary copy, so it loads your config, not
# root's, and sudo writes the file back when you quit. It picks
# $SUDO_EDITOR, then $VISUAL, then $EDITOR. It takes files, not
# directories, and refuses symlinks.
alias \
	v='${EDITOR:-vi}' \
	sv='sudo -e'

# accidental input of extra vim :q - aka rage quit
if command -v cowsay &> /dev/null; then
	_rage_quit() {
		cowsay -f eyes "Listen bud, this isn't vim!" \
		    'Get that outta here!! At least have the dang decency' \
		    'to look at the screen before you start quitting out' \
		    'of things...'
	}
	alias \
		:q='_rage_quit' \
		:qa=':q' \
		:w=':q' \
		:wq=':q'
fi

# directory shortcuts
alias \
	home='cd ~' \
	conf='cd ~/.config' \
	dots='cd ~/.dotfiles' \
	desk='cd ~/Desktop' \
	docs='cd ~/Documents' \
	dldz='cd ~/Downloads' \
	pics='cd ~/Pictures' \
	proj='cd ~/Code' \
	vids='cd ~/Videos' \
	jams='cd ~/Music'

# navigation (tree variants are defined with the ls alias above)
alias \
	la='ls -a' \
	ll='ls -lh' \
	lla='ls -lah'

# file operations
alias \
	cpd='cp -R' \
	smv='sudo mv' \
	rmd='rm -r' \
	srm='sudo rm' \
	srmd='sudo rm -r' \
	mkd='mkdir -p' \
	smkd='sudo mkdir -p'

# tmux
alias \
	tmls='tmux ls' \
	tmn='tmux new' \
	tma='tmux attach' \
	tmrm='tmux kill-session -t' \
	tmrmd='tmux kill-server'

# quick configs. Single quotes on purpose: $EDITOR expands when the alias
# runs, not when this file loads, so it follows a later change to EDITOR. With
# double quotes an empty EDITOR left `vbash` as ` ~/.bashrc`, which tries to
# RUN the file instead of opening it.
alias \
	vbash='${EDITOR:-vi} ~/.bashrc' \
	valias='${EDITOR:-vi} ~/.bash_aliases' \
	vfunc='${EDITOR:-vi} ~/.bash_functions' \
	vprofile='${EDITOR:-vi} ~/.profile' \
	vvim='${EDITOR:-vi} ~/.vimrc' \
	vnvim='${EDITOR:-vi} ~/.config/nvim/init.vim' \
	vtmux='${EDITOR:-vi} ~/.tmux.conf' \
	vssh='${EDITOR:-vi} ~/.ssh/'

# git
alias \
	gcl='git clone' \
	gin='git init' \
	gad='git add' \
	gmv='git mv' \
	grs='git restore' \
	grm='git rm' \
	gdf='git diff' \
	glg='git log' \
	gsh='git show' \
	gst='git status' \
	gbr='git branch' \
	gcm='git commit' \
	gmr='git merge' \
	grb='git rebase' \
	gsw='git switch' \
	gfc='git fetch' \
	gpl='git pull' \
	gps='git push'

# tab completion for the git aliases, so `gsw <TAB>` lists branches. git's
# completion script normally loads lazily on the first `git <TAB>`, so
# __git_complete does not exist yet at this point: load the script first.
# The last two are Apple's git (/usr/bin/git), from the Command Line Tools
# or Xcode. Bash only: zsh's `declare -F` makes a float variable instead
# of testing for a function, and zsh completes these aliases on its own.
if [[ -n ${BASH_VERSION:-} ]]; then
	if ! declare -F __git_complete &> /dev/null; then
		_bc=bash_completion.d/git-completion.bash
		_gc=usr/share/git-core/git-completion.bash
		for _git_comp in \
			/usr/share/bash-completion/completions/git \
			"/opt/homebrew/etc/$_bc" \
			"/usr/local/etc/$_bc" \
			"/Library/Developer/CommandLineTools/$_gc" \
			"/Applications/Xcode.app/Contents/Developer/$_gc"; do
			# shellcheck source=/dev/null
			[[ -r $_git_comp ]] && . "$_git_comp" && break
		done
		unset _git_comp _bc _gc
	fi
	if declare -F __git_complete &> /dev/null; then
		__git_complete gcl _git_clone
		__git_complete gin _git_init
		__git_complete gad _git_add
		__git_complete gmv _git_mv
		__git_complete grs _git_restore
		__git_complete grm _git_rm
		__git_complete gdf _git_diff
		__git_complete glg _git_log
		__git_complete gsh _git_show
		__git_complete gst _git_status
		__git_complete gbr _git_branch
		__git_complete gcm _git_commit
		__git_complete gmr _git_merge
		__git_complete grb _git_rebase
		__git_complete gsw _git_switch
		__git_complete gfc _git_fetch
		__git_complete gpl _git_pull
		__git_complete gps _git_push
	fi
fi

# networking
alias \
	pingme='ping -c64 google.com' \
	traceme='traceroute google.com' \
	myip='curl -fsS https://icanhazip.com'

# ip/ipa/ipl/ipr: iproute2 on Linux, iproute2mac on macOS (`brew install
# iproute2mac`, which ./install.sh macos does). Same flags, same output.
#
# unalias BEFORE the if, not inside it. Bash reads the whole if/else/fi before
# running any of it, and expands aliases while reading. On a re-source
# (`reload`), ipa is still an alias from the first load, so `ipa() {` in the
# else branch was read as `ip -br -4 addr() {`, a syntax error, before an
# unalias inside the block could run. A fresh shell never showed it. ip is
# unaliased too, or `command -v ip` would find the old alias, not the command.
unalias ip ipa ipl ipr 2> /dev/null
if command -v ip &> /dev/null; then
	alias \
		ip='ip -c' \
		ipa='ip -br -4 addr' \
		ipl='ip -br link' \
		ipr='ip route'
else
	# No ip command (a Mac without iproute2mac): the same names, built from
	# ifconfig in the same brief layout.
	# State follows iproute2mac: ifconfig's "status: active" is UP, any
	# other status is DOWN, and no status line at all (lo0, tunnels) is
	# UNKNOWN. The status line comes last, so each interface is printed once
	# it is complete.
	ipa() {
		ifconfig | awk '
			# prefix length from a netmask, hex (macOS) or dotted
			# (net-tools)
			function prefix(m,   n, i, d, parts, hex) {
				n = 0
				hex = "0123456789abcdef"
				if (m ~ /^0x/) {
					m = tolower(substr(m, 3))
					for (i = 1; i <= length(m); i++) {
						d = substr(m, i, 1)
						d = index(hex, d) - 1
						while (d) {
							n += d % 2
							d = int(d / 2)
						}
					}
				} else {
					split(m, parts, ".")
					for (i = 1; i <= 4; i++) {
						d = parts[i] + 0
						while (d) {
							n += d % 2
							d = int(d / 2)
						}
					}
				}
				return n
			}
			function flush(   i) {
				for (i = 1; i <= naddr; i++) {
					printf "%-16s %-14s %s\n", \
					    name, state, addr[i]
				}
				naddr = 0
			}
			/^[^ \t]/ {
				flush()
				name = $1
				sub(/:$/, "", name)
				state = "UNKNOWN"
			}
			$1 == "status:" {
				state = ($2 == "active") ? "UP" : "DOWN"
			}
			$1 == "inet" {
				mask = ""
				for (i = 2; i < NF; i++) {
					if ($i == "netmask")
						mask = $(i + 1)
				}
				addr[++naddr] = $2 "/" prefix(mask)
			}
			END { flush() }'
	}
	ipl() {
		ifconfig | awk '
			function flush(   line) {
				if (name == "") return
				line = sprintf("%-16s %-14s", name, state)
				if (mac != "") line = line " " mac
				if (flags != "<>") line = line " " flags
				sub(/ +$/, "", line)
				print line
			}
			/^[^ \t]/ {
				flush()
				name = $1
				sub(/:$/, "", name)
				mac = ""
				state = "UNKNOWN"
				flags = $0
				sub(/^[^<]*/, "", flags)
				sub(/>.*/, ">", flags)
			}
			$1 == "ether" { mac = $2 }
			$1 == "status:" {
				state = ($2 == "active") ? "UP" : "DOWN"
			}
			END { flush() }'
	}
	alias ipr='netstat -rn -f inet'
fi

# listening ports, and flushing the DNS cache. Prefix ports with sudo to see
# other users' processes.
case $OSTYPE in
	darwin*)
		alias \
			ports='lsof -nP -iTCP -sTCP:LISTEN' \
			flushdns='sudo dscacheutil -flushcache &&
			    sudo killall -HUP mDNSResponder'
		;;
	*)
		alias ports='ss -tulpn'
		if command -v resolvectl &> /dev/null; then
			alias flushdns='sudo resolvectl flush-caches'
		fi
		;;
esac

# power. `shutdown -h now` rather than `shutdown now`: Linux takes both, but
# macOS shutdown needs -h, -r or -s and rejects a bare time.
alias \
	sr='sudo reboot' \
	ssn='sudo shutdown -h now'

# sudo !! that works from here. `alias x='sudo !!'` can't: history expansion
# runs on the typed line BEFORE aliases expand, so the alias hands sudo a
# literal `!!`. Instead read the previous command out of history with fc
# ("fix command"), and eval it so its quoting and pipes survive intact.
#
# The one place this repo uses eval, on purpose: re-running a command line
# exactly as typed IS evaluating a string. The string is your own previous
# command, never outside input, and `sudo bash -c` instead would lose your
# aliases and run every stage of a pipeline as root, not only the first.
please() {
	local cmd
	cmd=$(fc -ln -1 -1)                     # previous history entry
	cmd="${cmd#"${cmd%%[![:space:]]*}"}"    # strip fc's leading whitespace
	echo "sudo $cmd" >&2                    # show what's about to run
	eval "sudo $cmd"
}
alias pls='please'

# trailing space: bash also expands an alias in the word after sudo, so
# `sudo ll` (and `please` after an alias) work.
alias sudo='sudo '

# python
alias py='python3'

# clear screen
alias cls='clear'

# fastfetch
alias ff='fastfetch'

# kitty icat (view images in terminal)
alias icat='kitty +kitten icat'

# ytfzf
if command -v ytfzf &> /dev/null; then
	alias \
		ytrefresh='ytfzf --refresh-inv-instance' \
		ytclear='ytfzf --history-clear=search &&
		    ytfzf --history-clear=watch' \
		ytvideo='ytfzf --detach --show-thumbnails --async-thumbnails' \
		ytaudio='ytfzf --detach --audio-only' \
		ytmusic='ytfzf --detach --audio-only' \
		ythistory='ytfzf -H'
fi

# yt-dlp
if command -v yt-dlp &> /dev/null; then
	alias \
		ytdlv="yt-dlp -f 'bv*[ext=mp4]+ba[ext=m4a]/b[ext=mp4]' -N 4 \
		    --keep-video --write-thumbnail --write-subs \
		    --write-auto-subs --embed-subs --embed-thumbnail \
		    --embed-metadata --embed-chapters --embed-info-json \
		    --sponsorblock-remove sponsor" \
		ytdla='yt-dlp -x --audio-format mp3 --audio-quality 0'
fi

# matrix effect
if command -v unimatrix &> /dev/null; then
	alias matrix='unimatrix -s 93 -c magenta'
elif command -v cmatrix &> /dev/null; then
	alias matrix='cmatrix'
fi

# tty-clock -> tock (rust, btw)
if command -v tock &> /dev/null; then
	alias clock='tock -mc -C 5'
elif command -v tty-clock &> /dev/null; then
	alias clock='tty-clock'
fi

# +---------------------------------------+
# |            prompt colors              |
# +---------------------------------------+
# Ubuntu's stock ~/.bashrc gates the color prompt on a TERM *name* whitelist:
#     case "$TERM" in xterm-color|*-256color) color_prompt=yes;; esac
# cosmic-term sets TERM=xterm-256color, which matches. kitty sets
# TERM=xterm-kitty, which matches neither pattern, so the prompt silently falls
# back to the plain white branch. (Inside tmux TERM=tmux-256color, which does
# match, so kitty only loses the color OUTSIDE tmux.)
#
# ~/.bashrc is distro-owned and untracked, so rather than patch it, decide on
# actual capability here instead of on the terminal's name. This file is
# sourced by ~/.bashrc after PS1 is set, so it wins.
# shellcheck disable=SC2154  # debian_chroot is set by the distro's ~/.bashrc
if [[ -x /usr/bin/tput ]] && tput setaf 1 &>/dev/null; then
	# bold green user@host, bold blue path. for an all-green prompt, change
	# the 01;34 below to 01;32.
	PS1='${debian_chroot:+($debian_chroot)}'
	PS1+='\[\033[01;32m\]\u@\h\[\033[00m\]:'
	PS1+='\[\033[01;34m\]\w\[\033[00m\]\$ '

	# ~/.bashrc adds the "user@host: dir" window title for TERM=xterm*,
	# but it does that BEFORE this file runs, so redefining PS1 above
	# dropped it.
	# xterm-kitty matches xterm*, so put it back.
	case $TERM in
		xterm*|rxvt*)
			_title="\[\e]0;${debian_chroot:+($debian_chroot)}"
			PS1="$_title\u@\h: \w\a\]$PS1"
			unset _title
			;;
	esac
fi

# ESP-IDF: `get_idf` loads it into the current shell (needs Python 3.10+,
# so put Homebrew's python3 ahead of /usr/bin first). Only where it's installed.
if [[ -f $HOME/esp/esp-idf/export.sh ]]; then
	get_idf() {
		if [[ -x /opt/homebrew/bin/brew ]]; then
			PATH="/opt/homebrew/bin:/opt/homebrew/sbin:$PATH"
		fi
		# shellcheck source=/dev/null
		. "$HOME/esp/esp-idf/export.sh"
	}
fi
