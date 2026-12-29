#!/usr/bin/env bash
# Arch / Hyprland launcher — thin wrapper around the git package.
#
# Clone location is device-specific (do not hardcode one path):
#   deploy laptop (HyprLab)  → ~/Projects/soundsbored
#   main desktop (source)    → ~/BaaS_ISO/soundsbored
# First existing .venv/bin/soundsbored wins.
# Override with: export SOUNDSBORED_REPO=/path/to/soundsbored
#
#   Linux → rofi backend
#   macOS → fzf backend (same package, same menus/clips logic)
#
# Legacy bash implementation (if you need it):
#   ~/.config/hyprgruv/scripts/soundsbored.sh.legacy
set -euo pipefail

SELF="$(readlink -f "$0" 2>/dev/null || echo "$0")"
SCRIPT_DIR="$(dirname "$SELF")"

# Opening the board (no fade/stop argument) also toggles the flush layout
# while the three HorrorShowGTA plates are on screen. Fade and stop do not
# move the gaps. A failure here still opens the board.
gta_plates_up() {
	local query
	query=$(awww query 2>/dev/null || true)
	[[ "$query" == *"HorrorShowGTA_Left_Portrait_1080x1920.jpg"* ]] || return 1
	[[ "$query" == *"HorrorShowGTA_Center_1920x1080.jpg"* ]] || return 1
	[[ "$query" == *"HorrorShowGTA_Right_1920x1080.jpg"* ]] || return 1
}

if [[ $# -eq 0 ]] && gta_plates_up && [[ -x "$SCRIPT_DIR/studio-fill.sh" ]]; then
	"$SCRIPT_DIR/studio-fill.sh" layout-toggle || true
fi

# A second Super+Shift+A used to start another board and shove the tiles.
# Focus the one that is already mapped.
if [[ $# -eq 0 ]] && hyprctl clients -j 2>/dev/null | jq -e 'any(.[]; .class == "soundsbored-board")' >/dev/null 2>&1; then
	hyprctl eval -- "$(cat <<'LUA'
for _, w in ipairs(hl.get_windows()) do
  if w.class == "soundsbored-board" then
    pcall(function() hl.dispatch(hl.dsp.focus({ window = w })) end)
    break
  end
end
LUA
)" >/dev/null 2>&1 || true
	exit 0
fi

# Virtual sink on the mix the headset and OBS are already listening to.
# The route notifies whether that check passed.
ROUTE="$(dirname "$SELF")/soundsbored-route.sh"
if [[ -x "$ROUTE" ]] && "$ROUTE"; then
  export SOUNDSBORED_AUDIO_DEVICE="${SOUNDSBORED_AUDIO_DEVICE:-pipewire/soundsbored}"
fi

candidates=()
if [[ -n "${SOUNDSBORED_REPO:-}" ]]; then
  candidates+=("${SOUNDSBORED_REPO}")
else
  candidates+=(
    "${HOME}/Documents/HorrorShowGTA/soundsbored"
    "${HOME}/Projects/soundsbored"
    "${HOME}/BaaS_ISO/soundsbored"
  )
fi

for dir in "${candidates[@]}"; do
  if [[ -x "${dir}/.venv/bin/soundsbored" ]]; then
    export PATH="${dir}/.venv/bin:${PATH}"
    exec "${dir}/.venv/bin/soundsbored" "$@"
  fi
done

# Fallback: package on PATH that is not this wrapper
if command -v soundsbored >/dev/null 2>&1; then
  REAL="$(command -v soundsbored)"
  if [[ "$(readlink -f "$REAL" 2>/dev/null || echo "$REAL")" != "$SELF" ]]; then
    exec "$REAL" "$@"
  fi
fi

# Last resort: python -m from a candidate that at least has a venv
for dir in "${candidates[@]}"; do
  if [[ -x "${dir}/.venv/bin/python" ]]; then
    export PATH="${dir}/.venv/bin:${PATH}"
    exec "${dir}/.venv/bin/python" -m soundsbored "$@"
  fi
done

echo "soundsbored: package not found." >&2
echo "  Install (Arch):" >&2
echo "    cd ~/Projects/soundsbored && python3 -m venv .venv && .venv/bin/pip install -e '.[download]'" >&2
echo "  Or set SOUNDSBORED_REPO to your clone path." >&2
exit 1
