#!/usr/bin/env bash
# Runs after the `kitty` stow package is applied (see apply_packages in
# _stow-lib.sh), so every profile that has kitty gets it; install-packages.sh
# runs it too, after it writes kitty's desktop entries.
#
# Points the Icon= line of kitty's desktop entries at the custom icon,
# ~/.config/kitty/kitty.app.png, which the kitty package links in. kitty itself
# reads that file for its window icon, but launchers, docks and the COSMIC
# panel take the icon from the desktop entry instead. Without the custom icon
# the entries go back to the icon that ships with kitty. Idempotent; does
# nothing when kitty's desktop entries are not there.
set -uo pipefail

custom="$HOME/.config/kitty/kitty.app.png"
bundled="$HOME/.local/kitty.app/share/icons/hicolor/256x256/apps/kitty.png"
apps="${XDG_DATA_HOME:-$HOME/.local/share}/applications"

if [[ -e $custom ]]; then
	icon=$custom
elif [[ -e $bundled ]]; then
	icon=$bundled
else
	exit 0
fi

for f in "$apps/kitty.desktop" "$apps/kitty-open.desktop"; do
	[[ -f $f ]] || continue
	if grep -qxF "Icon=$icon" "$f"; then
		continue
	fi
	sed -i "s|^Icon=.*|Icon=$icon|" "$f" || exit
	echo "kitty icon: ${f##*/} now uses $icon"
done
