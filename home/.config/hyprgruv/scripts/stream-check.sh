#!/usr/bin/env bash
# stream-check.sh — flexible start-of-stream checklist.
#
# Does not turn the TV off and does not hide Waybar. It reports both,
# and reminds you when they are still up. Later this can grow into
# the thing that starts the stack. For now it only checks.
#
#   stream-check.sh
#   stream-check.sh --quiet     # notification only
#
# Exit 0 when nothing needs a look. Exit 1 when there is a reminder.

set -uo pipefail

QUIET=0
if [[ "${1:-}" == "--quiet" || "${1:-}" == "-q" ]]; then
	QUIET=0
	QUIET=1
fi

note() {
	[[ "$QUIET" -eq 1 ]] && return 0
	printf '%s\n' "$*"
}

reminders=()
remind() {
	reminders+=("$1")
	note "remind: $1"
}

ok() {
	note "ok:    $1"
}

notify_reminders() {
	[[ ${#reminders[@]} -eq 0 ]] && return 0
	local msg joined
	joined=$(printf '%s. ' "${reminders[@]}")
	# Hyprland notify: icon, timeout ms, color, message
	hyprctl notify 1 8000 0 "fontsize:13,${joined}" >/dev/null 2>&1 || true
}

monitors=$(hyprctl monitors -j)
clients=$(hyprctl clients -j)
layers=$(hyprctl layers -j)

tv=$(printf '%s' "$monitors" | jq -c '[.[] | select((.description // "") | test("LG Electronics LG TV"))] | .[0] // empty')
if [[ -z "$tv" ]]; then
	ok "55-inch is not in the layout"
else
	disabled=$(printf '%s' "$tv" | jq -r '.disabled')
	mode=$(printf '%s' "$tv" | jq -r '"\(.width)x\(.height)@\(.refreshRate)"')
	name=$(printf '%s' "$tv" | jq -r '.name')
	if [[ "$disabled" == "true" ]]; then
		ok "55-inch ($name) is off"
	else
		remind "55-inch is on at ${mode}. Turn it off if you do not need that output"
	fi
fi

# Waybar on the workstation panel (the scratchpad monitor) is the one that
# sits over the note. Other bars are mentioned only as a count.
wb_work=$(printf '%s' "$layers" | jq -r '
  to_entries[]
  | .key as $mon
  | .value.levels
  | to_entries[]
  | .value[]?
  | select(.namespace == "waybar")
  | $mon
')
if [[ -z "$wb_work" ]]; then
	ok "Waybar is not showing"
else
	work_mon=$(printf '%s' "$monitors" | jq -r '[.[] | select((.description // "") | test("LG Electronics LG Monitor")) | .name] | .[0] // empty')
	if [[ -n "$work_mon" ]] && printf '%s\n' "$wb_work" | grep -qx "$work_mon"; then
		remind "Waybar is still up on the workstation panel. Hide it when you want the note clear"
	else
		ok "Waybar is not on the workstation panel"
	fi
fi

pad=$(printf '%s' "$clients" | jq -r '
  .[] | select(.workspace.name == "special:scratchpad") | "\(.class) | \(.title)"
')
if [[ -z "$pad" ]]; then
	ok "Scratchpad stage is clear"
else
	ok "Scratchpad is showing:"
	note "$pad"
fi

if pgrep -x obs >/dev/null 2>&1; then
	ok "OBS is running"
else
	note "OBS is not running"
fi

notify_reminders

if [[ ${#reminders[@]} -eq 0 ]]; then
	note "checklist clear"
	exit 0
fi
exit 1
