#!/usr/bin/env bash
# gta-studio.sh — the GTA chip on Waybar.
#
# Turns the flush layout on, applies Catppuccin Frappé through the theme
# switcher, sets a wallpaper on each desk monitor, checks the headphone mix,
# then places OBS on the center monitor and splits the far-left vertical
# between the workstation note and the desk. A second click stays in the
# flush layout.
# The bar uses the gta layout and the static outfit sheet while this session
# is on. Super+Alt+G and Akai Bank B pad 4 restore the previous theme, the
# alchemy bar, the gaps, and the wallpapers.
set -uo pipefail

if [[ "${GTA_STUDIO_DETACHED:-}" != 1 ]]; then
	export GTA_STUDIO_DETACHED=1
	setsid -f "$0" "$@" </dev/null >>/tmp/gta-studio.log 2>&1
	exit 0
fi

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

"$DIR/studio-fill.sh" on || true

# Plates follow the flush session. Super+Alt+G / pad B4 restores them with
# the borders, because studio-fill off puts the snapshot back.
if "$DIR/studio-wallpaper.sh" on; then
	export GTA_WALLPAPER_DONE=1
fi

head_out=$("$DIR/headset-stream.sh" --quiet 2>&1 || true)
printf '%s\n' "$head_out"
if [[ "$head_out" != *"Headphones are playing"* ]]; then
	command -v notify-send >/dev/null 2>&1 &&
		notify-send -a "Studio" -u normal "Headphones" "${head_out:-The headphone mix did not come up.}" || true
fi

"$DIR/studio-desk.sh"
