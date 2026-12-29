#!/usr/bin/env bash
# studio-fill.sh — flush Waybar and the tiled windows, then drop the heavy cosmetics.
#
# On saves the live gaps, rounding, border, blur, shadows, animations, opacity,
# and Waybar chrome, then applies the flush look. Margins go to 0 so the bar
# stays against the screen edge and the windows stay against the accent rule.
# The bar grows from 32px to 44px so that extra room is dark fill around the
# type, not a gap outside the bar. Off puts that snapshot back,
# and restores per-monitor wallpapers saved by studio-wallpaper.sh.
# It does not reload Hyprland, so a matugen palette or another Waybar theme
# stays what it was. Nothing keeps running after the switch.
#
#   studio-fill.sh              toggle
#   studio-fill.sh on|off|status
#
# Super+Alt+G and Akai Bank B pad 4 toggle the whole studio look, wallpapers
# included. The GTA chip calls `on` only. Super+Shift+A calls layout-toggle
# while the three HorrorShowGTA plates are up: that switches the gaps and the
# bar buffer only, and leaves the plates where they are.
# `on` reapplies the flush look when a reload put the gaps back but left the
# flag set. It does not take a new snapshot in that case.
# `on` and `off` also run studio-theme.sh. The theme apply reloads Hyprland,
# which reopens the gaps, so the flush keywords are pushed again afterwards.
# Off restores the theme before the gap snapshot, or the reload would undo it.
# layout-toggle does not change the theme.
# `reapply` is for the normal Super+W switcher: the reload puts the config
# gaps back, and this pushes the flush keywords again without another theme pass.
set -uo pipefail

STATE="${XDG_STATE_HOME:-$HOME/.local/state}/hyprgruv/studio-fill"
FLAG="$STATE/active"
SNAP="$STATE/hypr.kv"
CHROME_SNAP="$STATE/bar-chrome.jsonc"
CHROME="${XDG_STATE_HOME:-$HOME/.local/state}/waybar/bar-chrome.jsonc"
# Waybar includes this file first, and that copy wins over the state overlay.
SHARED="$HOME/.config/waybar/shared/bar-chrome.jsonc"
SHARED_SNAP="$STATE/shared-bar-chrome.jsonc"
WRAPPER="$STATE/waybar.css"
LOG="/tmp/studio-fill-waybar.log"

KEYS=(
	animations:enabled
	decoration:shadow:enabled
	decoration:blur:enabled
	decoration:rounding
	decoration:inactive_opacity
	general:gaps_in
	general:gaps_out
	general:border_size
)

notify() {
	command -v notify-send >/dev/null 2>&1 || return 0
	notify-send -a "Studio" -u low -t 2500 "$1" "$2" || true
}

opt_value() {
	hyprctl getoption "$1" -j | jq -r '
		if has("css") then .css
		elif has("int") then (.int | tostring)
		elif has("bool") then (if .bool then "1" else "0" end)
		elif has("float") then (.float | tostring)
		else empty end'
}

# hyprctl keyword is a no-op on this Lua config. hl.config is the live path.
apply_kv() {
	local file="$1" lua out
	[[ -f "$file" ]] || return 1
	lua=$(python3 - "$file" <<'PY'
import sys

vals = {}
for line in open(sys.argv[1]):
    line = line.strip()
    if not line or line.startswith("#"):
        continue
    key, raw = line.split("=", 1)
    vals[key] = raw

def leaf(key, raw):
    if key.endswith(":enabled"):
        return "true" if raw in ("1", "true", "True") else "false"
    parts = raw.split()
    if len(parts) > 1 and all(p.replace(".", "", 1).lstrip("-").isdigit() for p in parts):
        if len(set(parts)) == 1:
            return parts[0]
        return '"' + " ".join(parts) + '"'
    return raw

tree = {}
for key, raw in vals.items():
    node = tree
    parts = key.split(":")
    for part in parts[:-1]:
        node = node.setdefault(part, {})
    node[parts[-1]] = leaf(key, raw)

def emit(node, indent=0):
    if not isinstance(node, dict):
        return node
    pad = "  " * indent
    lines = ["{"]
    items = list(node.items())
    for index, (key, value) in enumerate(items):
        comma = "," if index < len(items) - 1 else ""
        if isinstance(value, dict):
            lines.append(f"{pad}  {key} = {emit(value, indent + 1)}{comma}")
        else:
            lines.append(f"{pad}  {key} = {value}{comma}")
    lines.append(pad + "}")
    return "\n".join(lines)

print("hl.config(" + emit(tree) + ")")
PY
)
	[[ -n "$lua" ]] || return 1
	out=$(hyprctl eval "$lua" 2>&1) || return 1
	[[ "$out" == *ok* ]] || {
		printf '%s\n' "$out" >&2
		return 1
	}
}

snapshot_hypr() {
	local key val tmp
	tmp=$(mktemp "$STATE/hypr.kv.XXXXXX")
	for key in "${KEYS[@]}"; do
		val=$(opt_value "$key") || {
			rm -f "$tmp"
			return 1
		}
		[[ -n "$val" ]] || {
			rm -f "$tmp"
			return 1
		}
		printf '%s=%s\n' "$key" "$val" >>"$tmp"
	done
	mv "$tmp" "$SNAP"
}

# 32px bar plus 6px of dark fill above the type and 6px below it.
FLUSH_BAR_HEIGHT=44

zero_margins() {
	python3 - "$1" "$FLUSH_BAR_HEIGHT" <<'PY'
import re
import sys

path, height = sys.argv[1], sys.argv[2]
text = open(path).read()
found = set()
for key in ("margin-top", "margin-bottom", "margin-left", "margin-right"):
    text, count = re.subn(rf'("{key}"\s*:\s*)-?\d+', r"\g<1>0", text, count=1)
    if count:
        found.add(key)
missing = {"margin-top", "margin-left", "margin-right"} - found
if missing:
    raise SystemExit(f"studio-fill: {path} missing {', '.join(sorted(missing))}")
text, count = re.subn(r'("height"\s*:\s*)\d+', rf"\g<1>{height}", text, count=1)
if count != 1:
    raise SystemExit(f"studio-fill: {path} missing height")
open(path, "w").write(text)
PY
}

write_flush_chrome() {
	zero_margins "$CHROME"
	zero_margins "$SHARED"
}

write_wrapper() {
	local dir
	dir=$(theme_dir) || return 1
	# GTK resolves @import from this file, not from Waybar's working directory.
	# outfit-live.css is the static bar face. studio-theme.sh swaps its contents.
	local outfit_import=""
	if [[ -f "${dir}/outfit-live.css" ]]; then
		outfit_import="@import \"${dir}/outfit-live.css\";"
	fi
	cat >"$WRAPPER" <<EOF
@import "${dir}/style.css";
${outfit_import}

window#waybar {
  border-radius: 0;
  /* Extra dark fill above the type and above the accent rule. The bar height
     grows with this, so the screen edge and the windows stay against the bar. */
  padding: 8px 6px 8px 6px;
}
EOF
}

theme_dir() {
	local pid layout dir
	# last_layout wins. studio-theme.sh sets it to gta on the way in and
	# back to the saved layout (alchemy) on the way out, before this restart.
	layout=$(tr -d '[:space:]' <"${XDG_STATE_HOME:-$HOME/.local/state}/waybar/last_layout" 2>/dev/null || true)
	dir="$HOME/.config/waybar/themes/${layout:-gta}"
	if [[ -n "$layout" && -f "$dir/style.css" ]]; then
		printf '%s\n' "$dir"
		return 0
	fi
	pid=$(pgrep -x waybar | head -1 || true)
	if [[ -n "$pid" ]]; then
		dir=$(readlink -f "/proc/$pid/cwd" 2>/dev/null || true)
		if [[ -n "$dir" && -f "$dir/style.css" ]]; then
			printf '%s\n' "$dir"
			return 0
		fi
	fi
	return 1
}

start_waybar() {
	local dir="$1" cfg="$2" style="$3"
	setsid -f bash -c 'cd "$1" && exec waybar -c "$2" -s "$3"' _ "$dir" "$cfg" "$style" \
		</dev/null >>"$LOG" 2>&1
}

restart_waybar() {
	local dir cfg style pid
	dir=$(theme_dir) || {
		echo "studio-fill: no waybar theme directory" >&2
		return 1
	}
	cfg="config.jsonc"
	[[ -f "$dir/$cfg" ]] || cfg="config"
	style="style.css"
	if [[ -f "$FLAG" && -f "$WRAPPER" ]]; then
		style="$WRAPPER"
	fi

	stop_waybar() {
		killall waybar 2>/dev/null || true
		for _ in 1 2 3 4 5 6 7 8 9 10 11 12; do
			pgrep -x waybar >/dev/null || return 0
			sleep 0.05
		done
		killall -9 waybar 2>/dev/null || true
		sleep 0.05
	}

	printf '\n--- %s style=%s ---\n' "$(date -Is)" "$style" >>"$LOG"
	local mark
	mark=$(wc -l <"$LOG")
	stop_waybar
	start_waybar "$dir" "$cfg" "$style"
	sleep 0.4
	if ! pgrep -x waybar >/dev/null || tail -n +"$mark" "$LOG" | grep -q "Failed to import"; then
		echo "studio-fill: waybar style failed, using the theme style" >>"$LOG"
		stop_waybar
		start_waybar "$dir" "$cfg" "style.css"
		sleep 0.3
		pgrep -x waybar >/dev/null || return 1
		return 1
	fi
	return 0
}

gaps_are_flush() {
	local key css part
	for key in general:gaps_in general:gaps_out; do
		css=$(hyprctl getoption "$key" -j | jq -r '.css // empty')
		[[ -n "$css" ]] || return 1
		for part in $css; do
			[[ "$part" == "0" ]] || return 1
		done
	done
}

write_flush_kv() {
	cat >"$STATE/flush.kv" <<'EOF'
animations:enabled=0
decoration:shadow:enabled=0
decoration:blur:enabled=0
decoration:rounding=0
decoration:inactive_opacity=1
general:gaps_in=0
general:gaps_out=0
general:border_size=1
EOF
}

# First entry saves the gapped look. A later `on` keeps that snapshot and
# pushes the flush keywords again.
ensure_snapshot() {
	mkdir -p "$STATE"
	[[ -f "$CHROME" && -f "$SHARED" ]] || {
		echo "studio-fill: missing waybar chrome" >&2
		return 1
	}
	if [[ -f "$SNAP" && -f "$CHROME_SNAP" && -f "$SHARED_SNAP" ]]; then
		write_flush_kv
		return 0
	fi
	cp -a "$CHROME" "$CHROME_SNAP"
	cp -a "$SHARED" "$SHARED_SNAP"
	if ! snapshot_hypr; then
		rm -f "$CHROME_SNAP" "$SHARED_SNAP"
		echo "studio-fill: could not read the current Hyprland look" >&2
		return 1
	fi
	write_flush_kv
}

apply_flush_look() {
	if ! apply_kv "$STATE/flush.kv"; then
		echo "studio-fill: Hyprland rejected the flush keywords" >&2
		return 1
	fi
	write_flush_chrome
	write_wrapper
	printf '1\n' >"$FLAG"
	restart_waybar || true
	notify "Studio layout" "No gap between the bar, the windows, and the screen edge."
}

restore_layout() {
	if [[ ! -f "$SNAP" ]]; then
		echo "studio-fill: no saved layout to restore" >&2
		return 1
	fi
	rm -f "$FLAG"
	apply_kv "$SNAP" || echo "studio-fill: could not restore Hyprland keywords" >&2
	if [[ -f "$CHROME_SNAP" ]]; then
		cp -a "$CHROME_SNAP" "$CHROME"
	elif [[ -x "$HOME/.config/waybar/scripts/apply-bar-size-profile.sh" ]]; then
		"$HOME/.config/waybar/scripts/apply-bar-size-profile.sh" || true
	fi
	if [[ -f "$SHARED_SNAP" ]]; then
		cp -a "$SHARED_SNAP" "$SHARED"
	fi
	rm -f "$WRAPPER"
	restart_waybar || true
	notify "Studio layout" "Restored the gaps and the bar buffer. Wallpapers stayed."
}

theme_sh() {
	local dir
	dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
	printf '%s\n' "$dir/studio-theme.sh"
}

cmd_on() {
	local theme with_theme="${1:-}"
	if ! ensure_snapshot; then
		return 1
	fi
	# layout-toggle passes no argument. Only the gateway on/off changes colors.
	if [[ "$with_theme" == "theme" ]]; then
		theme="$(theme_sh)"
		if [[ -x "$theme" ]]; then
			"$theme" on || echo "studio-fill: theme apply failed" >&2
		fi
	fi
	if [[ -f "$FLAG" ]] && gaps_are_flush; then
		return 0
	fi
	if ! apply_flush_look; then
		# A first-time failure should not leave a snapshot of a look we
		# never left. A reapply keeps the original snapshot.
		if [[ ! -f "$FLAG" ]]; then
			apply_kv "$SNAP" || true
			rm -f "$CHROME_SNAP" "$SHARED_SNAP" "$SNAP"
		fi
		return 1
	fi
}

cmd_off() {
	local wallpaper_result="" theme
	if [[ ! -f "$FLAG" && ! -f "$STATE/theme-active" ]]; then
		return 0
	fi
	# Theme off reloads Hyprland and reopens gaps. Restore the snapshot after.
	theme="$(theme_sh)"
	if [[ -x "$theme" ]]; then
		"$theme" off || echo "studio-fill: theme restore failed" >&2
	fi
	if [[ ! -f "$FLAG" ]]; then
		return 0
	fi
	rm -f "$FLAG"
	if [[ -f "$SNAP" ]]; then
		apply_kv "$SNAP" || echo "studio-fill: could not restore Hyprland keywords" >&2
	fi
	if [[ -f "$CHROME_SNAP" ]]; then
		cp -a "$CHROME_SNAP" "$CHROME"
	elif [[ -x "$HOME/.config/waybar/scripts/apply-bar-size-profile.sh" ]]; then
		"$HOME/.config/waybar/scripts/apply-bar-size-profile.sh" || true
	fi
	if [[ -f "$SHARED_SNAP" ]]; then
		cp -a "$SHARED_SNAP" "$SHARED"
	fi
	rm -f "$WRAPPER"
	restart_waybar || true
	wallpaper_result=$("$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/studio-wallpaper.sh" off 2>>"$LOG" || true)
	if [[ "$wallpaper_result" == *restored* ]]; then
		notify "Studio layout" "Restored the previous gaps, rounding, bar, and wallpapers."
	else
		notify "Studio layout" "Restored the previous gaps, rounding, and bar."
	fi
}

cmd_status() {
	if [[ -f "$FLAG" ]]; then
		printf 'on\n'
	else
		printf 'off\n'
	fi
}

# Super+W reloads Hyprland and the config gaps come back. Push the flush
# keywords again when the studio flag is still set. Waybar is left alone.
cmd_reapply() {
	[[ -f "$FLAG" ]] || return 0
	mkdir -p "$STATE"
	[[ -f "$STATE/flush.kv" ]] || write_flush_kv
	apply_kv "$STATE/flush.kv" || {
		echo "studio-fill: could not reapply flush keywords" >&2
		return 1
	}
}

usage() {
	echo "usage: studio-fill.sh [toggle|on|off|status|layout-toggle|reapply]" >&2
	exit 2
}

cmd=${1:-toggle}
case "$cmd" in
	on) cmd_on theme ;;
	off) cmd_off ;;
	status) cmd_status ;;
	toggle)
		if [[ -f "$FLAG" ]]; then
			cmd_off
		else
			cmd_on theme
		fi
		;;
	layout-toggle)
		# Live gaps, not the flag. A reload can put the gaps back and leave
		# the flag set, and the other way around. Colors stay as they are.
		if gaps_are_flush; then
			restore_layout
		else
			cmd_on
		fi
		;;
	reapply) cmd_reapply ;;
	*) usage ;;
esac
