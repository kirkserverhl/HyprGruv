#!/usr/bin/env bash
# studio-theme.sh — Catppuccin Frappé while the stream gateway is on.
#
# The desktop colors go through the Super+W switcher (apply-theme.sh),
# with CATPPUCCIN_FLAVOR=frappe. That does not retarget the Catppuccin
# slot: Mocha stays the palette Super+W applies next time.
#
# Unique to this toggle: the control page, the soundboard, the GTA vault
# chrome, and the studio plates. Waybar keeps the gta layout and Pricedown.
# Oswald on the vault is not touched. Wallpapers are left to studio-fill.
#
#   studio-theme.sh on|off
set -euo pipefail

STATE="${XDG_STATE_HOME:-$HOME/.local/state}/hyprgruv/studio-fill"
THEME_ACTIVE="$STATE/theme-active"
PREVIOUS="$STATE/previous-theme"
MOCHA_SEED="$STATE/palette.mocha.json"
APPEARANCE_SNAP="$STATE/appearance.snap.json"
SURFACES="$STATE/surfaces.json"

APPLY="$HOME/.config/colorschemes/apply-theme.sh"
PALETTE_JSON="$HOME/.config/colorschemes/catppuccin/palette.json"
CURRENT="$HOME/.config/colorschemes/.current-theme"

VAULT="$HOME/Documents/HorrorShowGTA/assets/GTA 6"
APPEARANCE="$VAULT/.obsidian/appearance.json"
SNIPPET="$VAULT/.obsidian/snippets/studio-frappe.css"

OVERLAY_CSS=(
	"$HOME/Documents/HorrorShowGTA/Overlays/studio-palette.css"
	"$HOME/Documents/HorrorShowGTA/assets/images/overlays/studio-palette.css"
)

notify() {
	command -v notify-send >/dev/null 2>&1 || return 0
	notify-send -a "Studio" -u low -t 3500 "$1" "$2" || true
}

restore_mocha_seed() {
	if [[ -f "$MOCHA_SEED" ]]; then
		cp -a "$MOCHA_SEED" "$PALETTE_JSON"
	fi
}

write_frappe_snippet() {
	mkdir -p "$(dirname "$SNIPPET")"
	cat >"$SNIPPET" <<'EOF'
/* Stream gateway chrome. Catppuccin Frappé.
   Note text, Oswald, and gold headings stay in gta-oswald.css, which loads after this. */

body {
  --background-primary: #303446;
  --background-primary-alt: #292c3c;
  --background-secondary: #292c3c;
  --background-secondary-alt: #232634;
  --background-modifier-border: #414559;
  --background-modifier-border-hover: #51576d;
  --background-modifier-form-field: #292c3c;
  --interactive-accent: #ca9ee6;
  --interactive-accent-hover: #babbf1;
}

.workspace-ribbon,
.workspace-tab-header-container,
.workspace-split.mod-left-split,
.workspace-split.mod-right-split,
.status-bar,
.titlebar {
  background-color: #292c3c;
}
EOF
}

write_overlay_css() {
	local mode="$1" path body
	if [[ "$mode" == "frappe" ]]; then
		body=$(cat <<'EOF'
/* Stream gateway: Catppuccin Frappé over the Leonida tokens in gta-vi.css. */
:root {
  --gta-bg: #303446;
  --gta-bg-raised: #414559;
  --gta-bg-inset: #292c3c;
  --gta-bg-hover: #51576d;

  --gta-text: #c6d0f5;
  --gta-text-dim: #b5bfe2;
  --gta-text-mute: #949cbb;
  --gta-ink: #232634;

  --gta-pink: #ca9ee6;
  --gta-pink-hot: #f4b8e4;
  --gta-pink-deep: #9e7bb3;

  --gta-violet: #babbf1;
  --gta-violet-deep: #ca9ee6;
  --gta-violet-glow: #b5bfe2;

  --gta-cyan: #85c1dc;
  --gta-cyan-ink: #232634;
  --gta-green: #a6d189;

  --gta-line: #626880;
  --gta-line-soft: #414559;
}
EOF
)
	else
		body='/* Stream gateway palette. Empty keeps the Leonida tokens in gta-vi.css. */'
	fi
	for path in "${OVERLAY_CSS[@]}"; do
		mkdir -p "$(dirname "$path")"
		printf '%s\n' "$body" >"$path"
	done
}

write_surfaces_json() {
	local mode="$1"
	mkdir -p "$STATE"
	if [[ "$mode" != "frappe" ]]; then
		printf '%s\n' '{"mode":"leonida","replace":{}}' >"$SURFACES"
		return 0
	fi
	cat >"$SURFACES" <<'EOF'
{
  "mode": "frappe",
  "replace": {
    "#120816": "#303446",
    "#1c1026": "#414559",
    "#09060d": "#292c3c",
    "#2c1438": "#51576d",
    "#f7f0fa": "#c6d0f5",
    "#cbb8d6": "#b5bfe2",
    "#a78bb8": "#949cbb",
    "#1a0610": "#232634",
    "#ff2d95": "#ca9ee6",
    "#ff5cbe": "#f4b8e4",
    "#c4006a": "#9e7bb3",
    "#9b4dff": "#babbf1",
    "#6d28d9": "#ca9ee6",
    "#c4a0ff": "#b5bfe2",
    "#3df0ff": "#85c1dc",
    "#041418": "#232634",
    "#3dff9a": "#a6d189",
    "#4a2a5c": "#626880",
    "#2e1a3c": "#414559",
    "#0e8a96": "#5f8f9a",
    "#2a1836": "#414559"
  }
}
EOF
}

set_vault_chrome() {
	local mode="$1"
	[[ -f "$APPEARANCE" ]] || return 0
	python3 - "$APPEARANCE" "$APPEARANCE_SNAP" "$mode" <<'PY'
import json
import os
import sys

path, snap_path, mode = sys.argv[1:4]
with open(path, encoding="utf-8") as handle:
    data = json.load(handle)

if mode == "frappe":
    if not os.path.isfile(snap_path):
        snap = {
            "accentColor": data.get("accentColor"),
            "enabledCssSnippets": list(data.get("enabledCssSnippets") or []),
        }
        with open(snap_path, "w", encoding="utf-8") as handle:
            json.dump(snap, handle, indent=2)
            handle.write("\n")
    snippets = [item for item in (data.get("enabledCssSnippets") or []) if item != "studio-frappe"]
    if "gta-oswald" in snippets:
        snippets.insert(snippets.index("gta-oswald"), "studio-frappe")
    elif "catppuccin-ops" in snippets:
        snippets.insert(snippets.index("catppuccin-ops") + 1, "studio-frappe")
    else:
        snippets.append("studio-frappe")
    data["enabledCssSnippets"] = snippets
    data["accentColor"] = "#ca9ee6"
else:
    snippets = [item for item in (data.get("enabledCssSnippets") or []) if item != "studio-frappe"]
    accent = data.get("accentColor")
    if os.path.isfile(snap_path):
        with open(snap_path, encoding="utf-8") as handle:
            snap = json.load(handle)
        if "enabledCssSnippets" in snap:
            snippets = list(snap["enabledCssSnippets"])
        if "accentColor" in snap:
            accent = snap["accentColor"]
    elif accent == "#ca9ee6":
        accent = "#cba6f7"
    data["enabledCssSnippets"] = snippets
    if accent is not None:
        data["accentColor"] = accent

with open(path, "w", encoding="utf-8") as handle:
    json.dump(data, handle, indent=2)
    handle.write("\n")
PY
}

write_surfaces() {
	local mode="$1"
	write_overlay_css "$mode"
	write_surfaces_json "$mode"
	if [[ "$mode" == "frappe" ]]; then
		write_frappe_snippet
	fi
	set_vault_chrome "$mode"
}

apply_flavor() {
	local theme="$1"
	shift
	# shellcheck disable=SC2090
	env "$@" bash "$APPLY" "$theme"
}

cmd_on() {
	mkdir -p "$STATE"
	write_surfaces frappe
	if [[ -f "$THEME_ACTIVE" ]]; then
		printf 'kept\n'
		return 0
	fi
	if [[ -f "$CURRENT" ]]; then
		tr -d '[:space:]' <"$CURRENT" >"$PREVIOUS"
	else
		printf 'catppuccin\n' >"$PREVIOUS"
	fi
	if [[ ! -s "$PREVIOUS" ]]; then
		printf 'catppuccin\n' >"$PREVIOUS"
	fi
	if [[ -f "$PALETTE_JSON" ]]; then
		cp -a "$PALETTE_JSON" "$MOCHA_SEED"
	fi
	trap restore_mocha_seed EXIT
	if ! apply_flavor catppuccin CATPPUCCIN_FLAVOR=frappe THEME_SKIP_WALLPAPER=1; then
		restore_mocha_seed
		trap - EXIT
		write_surfaces leonida
		notify "Studio theme" "Catppuccin Frappé did not apply. Stream surfaces stayed Leonida."
		printf 'failed\n'
		return 1
	fi
	restore_mocha_seed
	trap - EXIT
	printf 'frappe\n' >"$THEME_ACTIVE"
	notify "Studio theme" "Catppuccin Frappé. Pricedown and Oswald stay."
	printf 'applied\n'
}

cmd_off() {
	mkdir -p "$STATE"
	if [[ ! -f "$THEME_ACTIVE" ]]; then
		write_surfaces leonida
		printf 'kept\n'
		return 0
	fi
	local prev="catppuccin"
	if [[ -f "$PREVIOUS" ]]; then
		prev=$(tr -d '[:space:]' <"$PREVIOUS")
	fi
	[[ -n "$prev" ]] || prev="catppuccin"
	if [[ -f "$PALETTE_JSON" && ! -f "$MOCHA_SEED" ]]; then
		cp -a "$PALETTE_JSON" "$MOCHA_SEED"
	fi
	trap restore_mocha_seed EXIT
	apply_flavor "$prev" THEME_SKIP_WALLPAPER=1 || true
	restore_mocha_seed
	trap - EXIT
	rm -f "$THEME_ACTIVE"
	write_surfaces leonida
	notify "Studio theme" "Restored ${prev}. Stream surfaces are Leonida again."
	printf 'restored\n'
}

usage() {
	echo "usage: studio-theme.sh on|off" >&2
	exit 2
}

cmd=${1:-}
case "$cmd" in
	on) cmd_on ;;
	off) cmd_off ;;
	*) usage ;;
esac
