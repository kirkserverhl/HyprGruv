#!/usr/bin/env bash
# studio-desk.sh — stream apps for the GTA chip and Super+Alt+S.
#
# While the flush layout is on, each desk monitor gets its HorrorShowGTA plate.
# Checks the stream apps, starts any that are down, then tiles:
#   workspace 1  center LG FULL HD     OBS
#   workspace 3  far-left vertical     two halves
#       workstation note (Obsidian)
#       the desk (soundboard on top, browser control page under it)
#
# Spotify is not part of this layout. Super+S toggles the scratchpad on
# whichever monitor has focus. Nothing here moves a window onto that pad.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FILL_FLAG="${XDG_STATE_HOME:-$HOME/.local/state}/hyprgruv/studio-fill/active"
DESK_URL="http://127.0.0.1:8000/desk.html"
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

# The desk is one Chrome app window: soundboard on top, control page under it.
# initialTitle stays on the first page of that window after the live title follows the active tab.
desk_up() {
	client_jq 'any(.[];
		((.class // "") | test("chrome"; "i")) and (
			((.title // "") | test("GTA Desk"))
			or ((.initialTitle // "") | test("GTA Desk"))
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
if ! desk_up; then
	if ! curl -sf -o /dev/null --max-time 1 "http://127.0.0.1:8000/api/state"; then
		note "start: overlay server"
		"$HOME/Documents/HorrorShowGTA/scripts/start-overlay-server.sh" || note "overlay server did not come up"
	fi
	note "start: desk"
	google-chrome-stable --app="$DESK_URL" >/dev/null 2>&1 &
	disown || true
	for _ in 1 2 3 4 5 6 7 8 9 10 11 12; do
		sleep 0.4
		desk_up && break
	done
else
	note "up:   desk"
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

local function do_tile(w)
  if not w.floating then return end
  pcall(function()
    hl.dispatch(hl.dsp.window.float({ window = w, action = "off" }))
  end)
end

local function is_desk(w)
  local title = w.title or ""
  local initial = w.initialTitle or ""
  return title:find("GTA Desk", 1, true) ~= nil
    or initial:find("GTA Desk", 1, true) ~= nil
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
    or is_desk(w)
end

local placed = { obs = false, board = false, overlay = false, note = false }
local notes = {}
local overlays = {}
local boards = {}
for _, w in ipairs(hl.get_windows()) do
  local class = w.class or ""
  local title = w.title or ""
  if class == "com.obsproject.Studio" then
    placed.obs = move(w, "1") or placed.obs
    do_tile(w)
  elseif class == "soundsbored-board" then
    boards[#boards + 1] = w
  elseif is_overlay(w) then
    overlays[#overlays + 1] = w
  elseif class:find("obsidian") and title:find("this monitor is the workstation", 1, true) == 1 then
    placed.note = move(w, "3") or placed.note
    do_tile(w)
    notes[#notes + 1] = w
  end
end

-- One control window. Prefer the combined desk. Keep a lone control page
-- when the desk is not open, and close the rest.
local keeper = nil
for _, w in ipairs(overlays) do
  if is_desk(w) then
    keeper = w
    break
  end
end
if not keeper then
  for _, w in ipairs(overlays) do
    if ws(w) == "3" then
      keeper = w
      break
    end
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
  do_tile(keeper)
  placed.board = placed.board or is_desk(keeper)
end

-- The desk already has the soundboard. A separate board window would tile beside it.
if keeper and is_desk(keeper) then
  for _, w in ipairs(boards) do
    local ok, err = pcall(function()
      hl.dispatch(hl.dsp.focus({ window = w }))
      hl.dispatch(hl.dsp.window.close())
    end)
    log("close board ok=" .. tostring(ok) .. " " .. tostring(err or ""))
  end
else
  for _, w in ipairs(boards) do
    placed.board = move(w, "3") or placed.board
    do_tile(w)
  end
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

-- Two tiled windows on the vertical. exact 1 is an even split.
if notes[1] then
  pcall(function()
    hl.dispatch(hl.dsp.focus({ window = notes[1] }))
    hl.dispatch(hl.dsp.layout("splitratio 1 exact"))
  end)
end

log("placed obs=" .. tostring(placed.obs)
  .. " board=" .. tostring(placed.board)
  .. " overlay=" .. tostring(placed.overlay)
  .. " note=" .. tostring(placed.note))
if f then f:close() end
LUA
)"

move_log="${XDG_RUNTIME_DIR:-/tmp}/studio-desk-move.txt"
note "----"
[[ -f "$move_log" ]] && cat "$move_log"

stage="The note and the desk split the far-left vertical monitor."

missing=()
client_jq '.[] | select(.class == "com.obsproject.Studio") | select(.workspace.name == "1")' || missing+=("OBS")
client_jq 'any(.[];
	(.workspace.name == "3") and (
		(.class == "soundsbored-board")
		or (
			((.class // "") | test("chrome"; "i"))
			and (
				((.title // "") | test("GTA Desk"))
				or ((.initialTitle // "") | test("GTA Desk"))
			)
		)
	)
)' || missing+=("soundboard")
client_jq 'any(.[];
	((.class // "") | test("chrome"; "i"))
	and (.workspace.name == "3")
	and (
		((.title // "") | test("GTA Desk|GTA Overlay Control"))
		or ((.initialTitle // "") | test("GTA Desk|GTA Overlay Control"))
	)
)' || missing+=("overlay")

HEALTH="${HOME}/Documents/HorrorShowGTA/scripts/stream-health.sh"
if [[ -x "$HEALTH" ]]; then
	note "---- health ----"
	"$HEALTH" || true
	setsid -f "$HEALTH" --watch </dev/null >/dev/null 2>&1 || true
fi

if [[ ${#missing[@]} -eq 0 ]]; then
	notify "Studio desk set" "OBS is on the center display. The note and the desk split the far-left vertical. ${stage}"
	note "desk set"
else
	notify "Studio desk incomplete" "Still missing: ${missing[*]}. ${stage}"
	note "missing: ${missing[*]}"
	exit 1
fi
