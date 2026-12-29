#!/usr/bin/env bash
# Set up a Ledger Nano S Plus as an OpenPGP smart card (gpg --card-status).
# See docs/security-key.md. Linux (Debian/Ubuntu) only; the popos profile runs
# it after install-packages.sh, which installs scdaemon, pcscd and libccid.
#
#   setup-ledger-openpgp.sh [--dry-run]
#
# Three steps, each skipped when it is already done, so a re-run changes
# nothing:
#   1. enable pcscd.socket
#   2. add the Nano S Plus (0x2C97:0x5000) to libccid's device list,
#      /etc/libccid_Info.plist, in place; restart pcscd only after a change
#   3. add disable-ccid to ~/.gnupg/scdaemon.conf, so scdaemon goes through
#      pcscd instead of its own CCID driver, which rejects the Nano (T=0 only)
#
# Sets up the card reader only. It never makes, imports or names a key.
set -uo pipefail

# LIBCCID_PLIST and GNUPGHOME are for testing against copies
PLIST=${LIBCCID_PLIST:-/etc/libccid_Info.plist}
GNUPG=${GNUPGHOME:-$HOME/.gnupg}
VENDOR=0x2C97
PRODUCT=0x5000
NAME='Ledger Nano S Plus'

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
	printf '%s[!]%s ledger: %s\n' "$C_W" "$C_0" "$*" >&2
}

err() {
	printf '%s[-]%s ledger: %s\n' "$C_E" "$C_0" "$*" >&2
}

dry=false
for arg in "$@"; do
	case $arg in
		--dry-run)
			dry=true
			;;
		-h|--help)
			sed -n '2,16s/^# \{0,1\}//p' "$0"
			exit 0
			;;
		*)
			err "unknown argument: $arg"
			exit 2
			;;
	esac
done

if [[ $OSTYPE == darwin* ]]; then
	info 'ledger: macOS is not covered yet; skipping (see' \
	    'docs/security-key.md)'
	exit 0
fi
if [[ $OSTYPE != linux* ]]; then
	info "ledger: $OSTYPE is not covered; skipping"
	exit 0
fi

SUDO=()
if ((EUID != 0)); then
	SUDO=(sudo)
fi

# run <cmd...>: run it, or in --dry-run only say what would run
run() {
	if $dry; then
		printf '    would run: %s\n' "$*"
	else
		"$@"
	fi
}

# --- 1. pcscd.socket ---------------------------------------------------------
pcscd_step() {
	if ! command -v systemctl >/dev/null; then
		warn 'no systemctl; start pcscd yourself'
		return 0
	fi
	local state
	state=$(systemctl is-enabled pcscd.socket 2>/dev/null)
	if [[ $state == enabled ]]; then
		ok 'ledger: pcscd.socket is enabled'
		return 0
	fi
	info 'ledger: enabling pcscd.socket'
	run "${SUDO[@]}" systemctl enable --now pcscd.socket
}

# --- 2. libccid device list --------------------------------------------------
# The plist keeps three parallel arrays, ifdVendorID, ifdProductID and
# ifdFriendlyName: entry i of each describes one device. A new device goes at
# the end of all three, so the indexes stay in step.

# plist_state <file>: print "present", "absent", or "bad: <why>"
plist_state() {
	awk -v vendor="$VENDOR" -v product="$PRODUCT" '
		/<key>ifd(VendorID|ProductID|FriendlyName)<\/key>/ {
			key = $0
			gsub(/.*<key>|<\/key>.*/, "", key)
			next
		}
		key != "" && /<\/array>/ {
			key = ""
			next
		}
		key != "" && /<string>/ {
			v = $0
			gsub(/.*<string>|<\/string>.*/, "", v)
			n[key]++
			a[key, n[key]] = tolower(v)
		}
		END {
			nv = n["ifdVendorID"]
			np = n["ifdProductID"]
			nf = n["ifdFriendlyName"]
			if (nv == 0 || nv != np || nv != nf) {
				printf "bad: array sizes %d/%d/%d\n", nv, np, nf
				exit
			}
			for (i = 1; i <= nv; i++) {
				if (a["ifdVendorID", i] == tolower(vendor) &&
				    a["ifdProductID", i] == tolower(product)) {
					print "present"
					exit
				}
			}
			print "absent"
		}
	' "$1"
}

# plist_add <in> <out>: copy <in> to <out> with the Nano at the end of all
# three arrays, indented like the entry before it
plist_add() {
	awk -v vendor="$VENDOR" -v product="$PRODUCT" -v name="$NAME" '
		/<key>ifdVendorID<\/key>/ {
			add = vendor
		}
		/<key>ifdProductID<\/key>/ {
			add = product
		}
		/<key>ifdFriendlyName<\/key>/ {
			add = name
		}
		add != "" && /<string>/ {
			indent = $0
			sub(/<.*/, "", indent)
		}
		add != "" && /<\/array>/ {
			printf "%s<string>%s</string>\n", indent, add
			add = ""
		}
		{
			print
		}
	' "$1" > "$2"
}

libccid_step() {
	local state tmp backup="$PLIST.orig"

	if [[ -L $PLIST || ! -f $PLIST ]]; then
		warn "$PLIST is missing or not a regular file;" \
		    'is libccid installed? skipping the device list'
		return 0
	fi
	state=$(plist_state "$PLIST")
	case $state in
		present)
			ok "ledger: libccid already knows $NAME" \
			    "($VENDOR:$PRODUCT)"
			return 0
			;;
		absent)
			;;
		*)
			err "$PLIST looks wrong ($state); not touching it"
			return 1
			;;
	esac

	tmp=$(mktemp) || return
	if ! plist_add "$PLIST" "$tmp" || \
	    [[ $(plist_state "$tmp") != present ]]; then
		rm -f "$tmp"
		err "could not add $NAME to a copy of $PLIST"
		return 1
	fi

	info "ledger: adding $NAME ($VENDOR:$PRODUCT) to $PLIST"
	if [[ ! -e $backup ]]; then
		run "${SUDO[@]}" cp -p "$PLIST" "$backup" || {
			rm -f "$tmp"
			return 1
		}
	fi
	# cp onto the existing file rewrites it in place: same inode, owner
	# and mode. The bundle's Info.plist symlink is left alone.
	if ! run "${SUDO[@]}" cp "$tmp" "$PLIST"; then
		rm -f "$tmp"
		err "could not write $PLIST"
		return 1
	fi
	rm -f "$tmp"
	if command -v systemctl >/dev/null; then
		info 'ledger: restarting pcscd to load the new list'
		run "${SUDO[@]}" systemctl restart pcscd.service
	fi
}

# --- 3. scdaemon.conf --------------------------------------------------------
scdaemon_step() {
	local conf="$GNUPG/scdaemon.conf"
	if [[ -f $conf ]] && \
	    grep -qE '^[[:space:]]*disable-ccid([[:space:]]|$)' "$conf"; then
		ok "ledger: $conf has disable-ccid"
		return 0
	fi
	info "ledger: adding disable-ccid to $conf"
	$dry && return 0
	if [[ ! -d $GNUPG ]]; then
		mkdir -p "$GNUPG" && chmod 700 "$GNUPG" || return
	fi
	# a file that does not end in a newline would glue the option on
	if [[ -s $conf && -n $(tail -c 1 "$conf") ]]; then
		echo >> "$conf" || return
	fi
	echo 'disable-ccid' >> "$conf" || return
	# scdaemon reads its config only at start; stop it so the next gpg
	# call starts a fresh one
	gpgconf --kill scdaemon 2>/dev/null
	return 0
}

status=0
pcscd_step || status=1
libccid_step || status=1
scdaemon_step || status=1
exit "$status"
