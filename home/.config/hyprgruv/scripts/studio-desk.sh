#!/usr/bin/env bash
# studio-desk.sh — OBS on the left LG, utilities on the right.
#
# Super+Alt+S. While the flush layout is on, each desk monitor gets its
# HorrorShowGTA plate. Checks the stream apps, starts any that are down, then:
#   workspace 1  center LG FULL HD   OBS
#   workspace 3  far-left vertical   soundboard, GTA overlay, Spotify
#   scratchpad   far-left vertical   the workstation note, if that window is open
#
# The scratchpad is the layer that is "up". Super+S shows and hides it.
# Super+Shift+S moves whatever is focused onto it. Other apps stay on
# workspace 6 unless you move them.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FILL_FLAG="${XDG_STATE_HOME:-$HOME/.local/state}/hyprgruv/studio-fill/active"
OVERLAY_URL="http://127.0.0.1:8000/gta-control.html"
NOTE_URI='obsidian://open?vault=GTA%206&file=this%20monitor%20is%20the%20workstation'
LOG="${XDG_RUNTIME_DIR:-/tmp}/studio-desk.txt"

note() { printf '%s\n' "$*"; }

# The chip sets the plates before it gets here. Super+Alt+S and pad A1 set
# them only while the flush layout is already on, so a desk arrange outside
# that session leaves the normal wallpaper alone.
if [[ "${GTA_WALLPAPER_DONE:-}" != 1 && -f "$FILL_FLAG" ]]; then
	"$SCRIPT_DIR/studio-wallpaper.sh" on || note "wallpapers were not changed"
fi

notify() {
	command -v notify-send >/dev/null 2>&1 || return 0
	notify-send -a "Studio" -u normal "$1" "$2" || true
}

client_jq() {
	hyprctl clients -j | jq -e "$1" >/dev/null 2>&1
}

# Match the control page even if another tab is in front. initialTitle stays
# on the first page of that window after the live title follows the active tab.
overlay_up() {
	client_jq 'any(.[];
		((.class // "") | test("chrome"; "i")) and (
			((.title // "") | test("GTA Overlay Control"))
			or ((.initialTitle // "") | test("GTA Overlay Control"))
		)
	)'
}

start_if_missing() {
	local label="$1"
	local check="$2"
	shift 2
	if eval "$check"; then
		note "up:   $label"
		return 0
	fi
	note "start: $label"
	"$@" >/dev/null 2>&1 &
	disown || true
}

start_if_missing "OBS" 'pgrep -x obs >/dev/null' obs
start_if_missing "Spotify" 'pgrep -f "/opt/spotify/spotify --uri" >/dev/null || pgrep -x spotify >/dev/null' spotify
start_if_missing "soundboard" 'client_jq '\''.[] | select(.class == "soundsbored-board")'\' "$SCRIPT_DIR/soundsbored.sh"
if ! overlay_up; then
	if ! curl -sf -o /dev/null --max-time 1 "$OVERLAY_URL"; then
		note "start: overlay server"
		"$HOME/Documents/HorrorShowGTA/scripts/start-overlay-server.sh" || note "overlay server did not come up"
	fi
	note "start: GTA overlay"
	google-chrome-stable --new-window "$OVERLAY_URL" >/dev/null 2>&1 &
	disown || true
	for _ in 1 2 3 4 5 6 7 8 9 10 11 12; do
		sleep 0.4
		overlay_up && break
	done
else
	note "up:   GTA overlay"
fi

note_ready=0
if client_jq '.[] | select(.class | test("obsidian"; "i")) | select(.title | startswith("this monitor is the workstation"))'; then
	note "up:   workstation note"
	note_ready=1
else
	note "start: workstation note"
	obsidian "$NOTE_URI" >/dev/null 2>&1 &
	disown || true
fi

# Give a new note a moment to map. OBS is usually already up.
if [[ "$note_ready" -eq 0 ]]; then
	for _ in 1 2 3 4 5 6 7 8 9 10 11 12; do
		sleep 0.5
		if client_jq '.[] | select(.class | test("obsidian"; "i")) | select(.title | startswith("this monitor is the workstation"))'; then
			note_ready=1
			break
		fi
	done
fi

hyprctl eval -- "$(cat <<'LUA'
local path = os.getenv("XDG_RUNTIME_DIR") or "/tmp"
local f = io.open(path .. "/studio-desk-move.txt", "w")
local function log(s) if f then f:write(s .. "\n") end end

local function ws(w)
  if w.workspace and w.workspace.name then return w.workspace.name end
  return ""
end

local function move(w, target)
  if ws(w) == target then
    log("stay " .. (w.class or "") .. " on " .. target)
    return true
  end
  local ok, err = pcall(function()
    hl.dispatch(hl.dsp.window.move({ window = w, workspace = target }))
  end)
  log("move " .. (w.class or "?") .. " -> " .. target .. " ok=" .. tostring(ok) .. " " .. tostring(err or ""))
  return ok
end

local function do_float(w)
  if w.floating then return end
  pcall(function() hl.dispatch(hl.dsp.window.float({ window = w })) end)
end

local function is_overlay(w)
  local class = w.class or ""
  if not class:find("chrome") and not class:find("Chrome") then
    return false
  end
  local title = w.title or ""
  local initial = w.initialTitle or ""
  return title:find("GTA Overlay Control", 1, true) ~= nil
    or initial:find("GTA Overlay Control", 1, true) ~= nil
end

local placed = { obs = false, board = false, overlay = false, spotify = false, note = false }
local notes = {}
local overlays = {}
for _, w in ipairs(hl.get_windows()) do
  local class = w.class or ""
  local title = w.title or ""
  if class == "com.obsproject.Studio" then
    placed.obs = move(w, "1") or placed.obs
  elseif class == "soundsbored-board" then
    placed.board = move(w, "3") or placed.board
  elseif is_overlay(w) then
    overlays[#overlays + 1] = w
  elseif class == "Spotify" then
    placed.spotify = move(w, "3") or placed.spotify
    do_float(w)
  elseif class:find("obsidian") and title:find("^this monitor is the workstation") then
    placed.note = move(w, "special:scratchpad") or placed.note
    do_float(w)
    notes[#notes + 1] = w
  end
end

-- One control window. Keep the one already on workspace 3 when there is one,
-- and close the rest before anything else gets tiled around a duplicate.
local keeper = nil
for _, w in ipairs(overlays) do
  if ws(w) == "3" then
    keeper = w
    break
  end
end
if not keeper and #overlays > 0 then
  keeper = overlays[1]
end
for _, w in ipairs(overlays) do
  if w ~= keeper then
    local ok, err = pcall(function()
      hl.dispatch(hl.dsp.focus({ window = w }))
      hl.dispatch(hl.dsp.window.close())
    end)
    log("close extra overlay ok=" .. tostring(ok) .. " " .. tostring(err or ""))
  end
end
if keeper then
  placed.overlay = move(keeper, "3") or placed.overlay
end

if notes and #notes > 1 then
  for i = 2, #notes do
    local ok, err = pcall(function()
      hl.dispatch(hl.dsp.focus({ window = notes[i] }))
      hl.dispatch(hl.dsp.window.close())
    end)
    log("close extra note ok=" .. tostring(ok) .. " " .. tostring(err or ""))
  end
end

log("placed obs=" .. tostring(placed.obs)
  .. " board=" .. tostring(placed.board)
  .. " overlay=" .. tostring(placed.overlay)
  .. " spotify=" .. tostring(placed.spotify)
  .. " note=" .. tostring(placed.note))
if f then f:close() end
LUA
)"

move_log="${XDG_RUNTIME_DIR:-/tmp}/studio-desk-move.txt"
note "----"
[[ -f "$move_log" ]] && cat "$move_log"

note_up=0
if client_jq '.[] | select(.workspace.name == "special:scratchpad") | select(.title | startswith("this monitor is the workstation"))'; then
	note_up=1
	"$SCRIPT_DIR/scratchpad.sh" show --quiet >/dev/null
	stage="Note is up on the far-left vertical."
else
	"$SCRIPT_DIR/scratchpad.sh" hide --quiet >/dev/null
	stage="Stage is clear. Super+Shift+S moves a window onto it. Super+S shows it."
fi

missing=()
client_jq '.[] | select(.class == "com.obsproject.Studio") | select(.workspace.name == "1")' || missing+=("OBS")
client_jq '.[] | select(.class == "soundsbored-board") | select(.workspace.name == "3")' || missing+=("soundboard")
client_jq 'any(.[];
	((.class // "") | test("chrome"; "i"))
	and (.workspace.name == "3")
	and (
		((.title // "") | test("GTA Overlay Control"))
		or ((.initialTitle // "") | test("GTA Overlay Control"))
	)
)' || missing+=("overlay")
client_jq '.[] | select(.class == "Spotify") | select(.workspace.name == "3")' || missing+=("Spotify")

HEALTH="${HOME}/Documents/HorrorShowGTA/scripts/stream-health.sh"
if [[ -x "$HEALTH" ]]; then
	note "---- health ----"
	"$HEALTH" || true
	setsid -f "$HEALTH" --watch </dev/null >/dev/null 2>&1 || true
fi

if [[ ${#missing[@]} -eq 0 ]]; then
	notify "Studio desk set" "OBS is on the center display. Soundboard, overlay, and Spotify are on the far-left vertical. ${stage}"
	note "desk set"
else
	notify "Studio desk incomplete" "Still missing: ${missing[*]}. ${stage}"
	note "missing: ${missing[*]}"
	exit 1
fi
