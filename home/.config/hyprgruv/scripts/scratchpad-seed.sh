#!/usr/bin/env bash
# scratchpad-seed.sh — keep one Kitty on special:scratchpad.
#
# Super+S shows the pad on the focused monitor. An empty special workspace
# still activates, and then there is nothing visible to click. This terminal
# is that surface. It is not part of the studio desk.
#
#   scratchpad-seed.sh            # start the terminal if it is missing, then park it
#   scratchpad-seed.sh --place    # park a terminal that is already open
#   scratchpad-seed.sh --quiet
set -euo pipefail

QUIET=0
PLACE_ONLY=0
for arg in "$@"; do
	case "$arg" in
	--quiet | -q) QUIET=1 ;;
	--place) PLACE_ONLY=1 ;;
	-h | --help)
		sed -n '2,11p' "$0"
		exit 0
		;;
	*)
		echo "Unknown action: $arg" >&2
		exit 1
		;;
	esac
done

note() {
	[[ "$QUIET" -eq 1 ]] && return 0
	printf '%s\n' "$*"
}

has_class() {
	hyprctl clients -j | jq -e --arg c "$1" 'any(.[]; .class == $c)' >/dev/null 2>&1
}

on_pad() {
	hyprctl clients -j | jq -e --arg c "$1" \
		'any(.[]; .class == $c and .workspace.name == "special:scratchpad")' \
		>/dev/null 2>&1
}

# Silent, so the pad does not cover the focused monitor.
place_pad() {
	local addr floating
	while IFS=$'\t' read -r addr floating; do
		[[ -n "$addr" ]] || continue
		hyprctl dispatch movetoworkspacesilent "special:scratchpad,address:${addr}" >/dev/null 2>&1 || true
		if [[ "$floating" == "true" ]]; then
			hyprctl dispatch settiled "address:${addr}" >/dev/null 2>&1 || true
		fi
	done < <(hyprctl clients -j | jq -r '
		.[] | select(.class == "scratch-term")
		| select(.workspace.name != "special:scratchpad" or .floating == true)
		| "\(.address)\t\(.floating)"
	')
}

# Sends a new map straight to the hidden pad. The lua rule does the same
# after the next config load.
hyprctl keyword windowrulev2 'workspace special:scratchpad silent,class:^(scratch-term)$' >/dev/null 2>&1 || true

if [[ "$PLACE_ONLY" -eq 0 ]] && ! has_class "scratch-term"; then
	note "start: scratch terminal"
	kitty --class scratch-term --title Scratchpad >/dev/null 2>&1 &
	disown || true
else
	note "up:   scratch terminal"
fi

for _ in $(seq 1 20); do
	place_pad || true
	on_pad "scratch-term" && break
	sleep 0.25
done

hyprctl clients -j | jq -r '.[] | select(.class == "scratch-term") | "\(.class)\t\(.workspace.name)\tfloat=\(.floating)\t\(.title)"'
