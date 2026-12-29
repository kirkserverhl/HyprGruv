#!/usr/bin/env bash
# scratchpad.sh — clean stage on the far-left vertical
#
# Super+S toggles special:scratchpad on the 24CN65 (workspaces 3–4).
# The stage can be empty. Super+Shift+S moves the focused window onto it.
#
# Usage:
#   scratchpad.sh           # toggle (default)
#   scratchpad.sh toggle
#   scratchpad.sh show
#   scratchpad.sh hide
#
# Gestures (laptop): 3-finger swipe up → show, down → hide (gestures.lua)
# Super+Tab hide-if-focused is a native Lua bind in conf/keybinds.lua.
set -euo pipefail

QUIET=0
ACTION="toggle"
for arg in "$@"; do
	case "$arg" in
	--quiet | -q) QUIET=1 ;;
	*) ACTION="$arg" ;;
	esac
done
STATE_FILE="${XDG_RUNTIME_DIR:-/tmp}/hypr-studio-stage"

notify_stage() {
	[[ "$QUIET" -eq 1 ]] && return 0
	local title="$1"
	local body="$2"
	if command -v notify-send >/dev/null 2>&1; then
		notify-send -a "Studio" -u normal "$title" "$body" || true
	fi
}

# Show, hide, or toggle the stage on the far-left vertical. Clears it off
# any other panel if a previous toggle landed there. Writes on|off|missing.
set_stage() {
	local mode="$1"
	mkdir -p "$(dirname "$STATE_FILE")"
	hyprctl eval -- "$(cat <<EOF
local mode = "$mode"
local path = "$STATE_FILE"
local studio = nil
for _, m in ipairs(hl.get_monitors()) do
  local d = m.description or ""
  local sp = m.active_special_workspace
  local left = d:find("24CN65", 1, true) ~= nil
  if sp and sp.name == "special:scratchpad" and not left then
    m:set_special_workspace(nil)
  end
  if left then
    studio = m
  end
end
local f = io.open(path, "w")
if not studio then
  if f then f:write("missing\\n"); f:close() end
  return
end
local function is_on(mon)
  local sp = mon.active_special_workspace
  return sp and sp.name == "special:scratchpad"
end
local turn_on = false
if mode == "on" then
  turn_on = true
elseif mode == "off" then
  turn_on = false
else
  turn_on = not is_on(studio)
end
if turn_on then
  studio:set_special_workspace("scratchpad")
else
  studio:set_special_workspace(nil)
end
if f then
  f:write(turn_on and "on\\n" or "off\\n")
  f:close()
end
EOF
)"
}

case "$ACTION" in
hide | close | down)
	set_stage off
	;;
show | open | up)
	set_stage on
	;;
toggle | "")
	set_stage toggle
	;;
-h | --help)
	sed -n '2,16p' "$0"
	exit 0
	;;
*)
	echo "Unknown action: $ACTION (use show|hide|toggle)" >&2
	exit 1
	;;
esac

state="missing"
if [[ -f "$STATE_FILE" ]]; then
	state="$(head -n 1 "$STATE_FILE")"
fi

case "$state" in
on)
	notify_stage "Studio stage ON" "Far-left vertical. Empty until you move a window onto it with Super+Shift+S."
	;;
off)
	notify_stage "Studio stage OFF" "The far-left vertical is back to its normal workspace."
	;;
*)
	notify_stage "Studio stage" "The far-left vertical is not connected."
	exit 1
	;;
esac
