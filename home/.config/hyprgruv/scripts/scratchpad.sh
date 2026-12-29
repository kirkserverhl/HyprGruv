#!/usr/bin/env bash
# scratchpad.sh — toggle special:scratchpad on the focused monitor.
#
# Super+S is a native Hyprland bind and does not call this script.
# Gestures still do:
#   scratchpad.sh           # toggle (default)
#   scratchpad.sh toggle
#   scratchpad.sh show
#   scratchpad.sh hide
set -euo pipefail

QUIET=0
ACTION="toggle"
for arg in "$@"; do
	case "$arg" in
	--quiet | -q) QUIET=1 ;;
	*) ACTION="$arg" ;;
	esac
done

notify_stage() {
	[[ "$QUIET" -eq 1 ]] && return 0
	local title="$1"
	local body="$2"
	if command -v notify-send >/dev/null 2>&1; then
		notify-send -a "Studio" -u normal "$title" "$body" || true
	fi
}

# on | off | toggle, on the monitor that currently has focus.
# If the pad is open on a different monitor, show moves it here and
# hide closes it there. One special workspace cannot sit on two screens.
set_stage() {
	local mode="$1"
	hyprctl eval -- "$(cat <<EOF
local mode = "$mode"
local focused = nil
local owner = nil
for _, m in ipairs(hl.get_monitors()) do
  if m.focused then focused = m end
  local sp = m.active_special_workspace
  if sp and sp.name == "special:scratchpad" then owner = m end
end
if not focused then return end
local here = owner and owner.name == focused.name
if mode == "off" then
  if owner then owner:set_special_workspace(nil) end
elseif mode == "on" then
  if owner and not here then owner:set_special_workspace(nil) end
  if not here then focused:set_special_workspace("scratchpad") end
else
  if here then
    focused:set_special_workspace(nil)
  else
    if owner then owner:set_special_workspace(nil) end
    focused:set_special_workspace("scratchpad")
  end
end
EOF
)"
}

case "$ACTION" in
hide | close | down)
	set_stage off
	notify_stage "Scratchpad off" "The focused monitor is back to its workspace."
	;;
show | open | up)
	set_stage on
	notify_stage "Scratchpad on" "Open on the focused monitor."
	;;
toggle | "")
	set_stage toggle
	;;
-h | --help)
	sed -n '2,12p' "$0"
	exit 0
	;;
*)
	echo "Unknown action: $ACTION (use show|hide|toggle)" >&2
	exit 1
	;;
esac
