#!/usr/bin/env bash
# studio-theme.sh — Catppuccin Frappé while the stream gateway is on.
#
# The desktop colors go through the Super+W switcher (apply-theme.sh),
# with CATPPUCCIN_FLAVOR=frappe. That does not retarget the Catppuccin
# slot: Mocha stays the palette Super+W applies next time.
#
# Unique to this toggle: the control page, the soundboard, the GTA vault
# chrome, the studio plates, and the Waybar face. The face is a static
# sheet (themes/gta/outfit.css), not a matugen template. On copies that
# sheet over outfit-live.css and selects the gta layout. Off selects the
# saved layout again. That layout is alchemy. The revert list is
# outfit-docket.txt.
#
# The stream desk keeps Catppuccin Frappé, the blue-grey pastel
# (mauve, pink, sapphire). Gruvbox is the brown desktop theme and does
# not replace that pastel. Mocha is the darker Catppuccin slot Super+W
# saves for later. It is not Gruvbox. A later `on` writes the Frappé
# desk again. `sync` is manual and copies the switcher sheet. `off`
# leaves the desktop theme in place when Super+W has chosen a different
# name than the one this script applied.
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
OUTFIT_DIR="$HOME/.config/waybar/themes/gta"
OUTFIT_ON="$OUTFIT_DIR/outfit.css"
OUTFIT_OFF="$OUTFIT_DIR/outfit-off.css"
OUTFIT_LIVE="$OUTFIT_DIR/outfit-live.css"
DOCKET="$STATE/outfit-docket.txt"
LAYOUT_STATE="${XDG_STATE_HOME:-$HOME/.local/state}/waybar/last_layout"
PREV_LAYOUT="$STATE/previous-layout"
# Everyday bar. There is no waybar layout named gruvbox; gruv-blur is the
# gruv layout on the switcher. Alchemy is the one this toggle restores.
DEFAULT_LAYOUT="alchemy"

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

# Copy the switcher's live waybar sheet onto the desk. Leonida hexes in
# panel.py stay the keys. The values come from the sheet Super+W just wrote.
sync_from_switcher() {
	local sheet="$HOME/.config/waybar/colors/matugen-waybar.css"
	local theme="unknown"
	[[ -f "$CURRENT" ]] && theme=$(tr -d '[:space:]' <"$CURRENT")
	[[ -n "$theme" ]] || theme="unknown"
	if [[ ! -f "$sheet" ]]; then
		echo "studio-theme: no switcher sheet at $sheet" >&2
		return 1
	fi
	python3 - "$sheet" "$SURFACES" "$theme" "${OVERLAY_CSS[@]}" <<'PY'
import json
import re
import sys
from pathlib import Path

sheet, surfaces, theme, *overlays = sys.argv[1:]
text = Path(sheet).read_text(encoding="utf-8")
colors = {}
for name, hex6 in re.findall(r"@define-color\s+([A-Za-z0-9_]+)\s+#([0-9A-Fa-f]{6})", text):
    colors[name.lower()] = "#" + hex6.lower()
refs = re.findall(r"@define-color\s+([A-Za-z0-9_]+)\s+@([A-Za-z0-9_]+)", text)
for _ in range(len(refs) + 1):
    changed = False
    for name, ref in refs:
        key, src = name.lower(), ref.lower()
        if key not in colors and src in colors:
            colors[key] = colors[src]
            changed = True
    if not changed:
        break

def pick(*names):
    for name in names:
        value = colors.get(name)
        if value:
            return value
    raise SystemExit(f"studio-theme: switcher sheet has none of {', '.join(names)}")

role = {
    "bg": pick("background", "base00"),
    "raised": pick("surface_variant", "base01"),
    "inset": pick("base00", "background"),
    "hover": pick("surface_container", "base02"),
    "text": pick("on_surface", "foreground", "base05"),
    "dim": pick("on_surface_variant", "base04"),
    "mute": pick("muted", "base03"),
    "ink": pick("base00", "background"),
    "pink": pick("accent", "base0d"),
    "pink_hot": pick("base09", "accent"),
    "pink_deep": pick("base08", "accent"),
    "violet": pick("base0e", "secondary", "accent"),
    "violet_deep": pick("base0d", "accent"),
    "violet_glow": pick("base04", "on_surface_variant"),
    "cyan": pick("base0c", "accent"),
    "cyan_ink": pick("base00", "background"),
    "green": pick("base0b", "accent"),
    "line": pick("outline", "base02"),
    "line_soft": pick("base01", "surface_variant"),
    "cyan_deep": pick("base0c", "accent"),
    "raised2": pick("surface_variant", "base01"),
}
# Same keys panel.py replaces. Values follow the live switcher sheet.
leonida = {
    "#120816": "bg",
    "#1c1026": "raised",
    "#09060d": "inset",
    "#2c1438": "hover",
    "#f7f0fa": "text",
    "#cbb8d6": "dim",
    "#a78bb8": "mute",
    "#1a0610": "ink",
    "#ff2d95": "pink",
    "#ff5cbe": "pink_hot",
    "#c4006a": "pink_deep",
    "#9b4dff": "violet",
    "#6d28d9": "violet_deep",
    "#c4a0ff": "violet_glow",
    "#3df0ff": "cyan",
    "#041418": "cyan_ink",
    "#3dff9a": "green",
    "#4a2a5c": "line",
    "#2e1a3c": "line_soft",
    "#0e8a96": "cyan_deep",
    "#2a1836": "raised2",
}
replace = {key: role[name] for key, name in leonida.items()}
payload = {"mode": "live", "theme": theme, "replace": replace}
Path(surfaces).parent.mkdir(parents=True, exist_ok=True)
Path(surfaces).write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")
css = f"""/* Stream desk colors copied from the theme switcher.
   Theme: {theme}
   Sheet: ~/.config/waybar/colors/matugen-waybar.css
   studio-theme.sh sync rewrites this. Do not hand-edit. */
:root {{
  --gta-bg: {role["bg"]};
  --gta-bg-raised: {role["raised"]};
  --gta-bg-inset: {role["inset"]};
  --gta-bg-hover: {role["hover"]};

  --gta-text: {role["text"]};
  --gta-text-dim: {role["dim"]};
  --gta-text-mute: {role["mute"]};
  --gta-ink: {role["ink"]};

  --gta-pink: {role["pink"]};
  --gta-pink-hot: {role["pink_hot"]};
  --gta-pink-deep: {role["pink_deep"]};

  --gta-violet: {role["violet"]};
  --gta-violet-deep: {role["violet_deep"]};
  --gta-violet-glow: {role["violet_glow"]};

  --gta-cyan: {role["cyan"]};
  --gta-cyan-ink: {role["cyan_ink"]};
  --gta-green: {role["green"]};

  --gta-line: {role["line"]};
  --gta-line-soft: {role["line_soft"]};
}}
"""
for path in overlays:
    dest = Path(path)
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_text(css, encoding="utf-8")
print(theme)
PY
	printf '%s\n' "$theme" >"$STATE/mirrored-theme"
}

layout_is_real() {
	local name="$1" dir="$HOME/.config/waybar/themes/$1"
	[[ -n "$name" && -f "$dir/style.css" ]] || return 1
	[[ -f "$dir/config.jsonc" || -f "$dir/config" ]]
}

save_layout() {
	local current=""
	mkdir -p "$(dirname "$LAYOUT_STATE")" "$STATE"
	if [[ -f "$LAYOUT_STATE" ]]; then
		current=$(tr -d '[:space:]' <"$LAYOUT_STATE")
	fi
	if [[ "$current" != "gta" ]] && layout_is_real "$current"; then
		printf '%s\n' "$current" >"$PREV_LAYOUT"
	elif [[ ! -s "$PREV_LAYOUT" ]]; then
		printf '%s\n' "$DEFAULT_LAYOUT" >"$PREV_LAYOUT"
	fi
	printf 'gta\n' >"$LAYOUT_STATE"
}

restore_layout() {
	local prev="$DEFAULT_LAYOUT"
	if [[ -s "$PREV_LAYOUT" ]]; then
		prev=$(tr -d '[:space:]' <"$PREV_LAYOUT")
	fi
	layout_is_real "$prev" || prev="$DEFAULT_LAYOUT"
	mkdir -p "$(dirname "$LAYOUT_STATE")"
	printf '%s\n' "$prev" >"$LAYOUT_STATE"
	printf '%s\n' "$prev"
}

apply_outfit() {
	local mode="$1" layout="gta"
	mkdir -p "$STATE" "$OUTFIT_DIR"
	if [[ "$mode" == "on" ]]; then
		[[ -f "$OUTFIT_ON" ]] || return 0
		cp -a "$OUTFIT_ON" "$OUTFIT_LIVE"
		save_layout
		layout="gta"
	else
		[[ -f "$OUTFIT_OFF" ]] || return 0
		cp -a "$OUTFIT_OFF" "$OUTFIT_LIVE"
		layout=$(restore_layout)
	fi
	cat >"$DOCKET" <<EOF
GTA studio outfit
status: ${mode}
switched by: studio-theme.sh
waybar layout now: ${layout}
sheet: ${OUTFIT_LIVE}

On
  Waybar layout: gta
  Face: ${OUTFIT_ON}
  Pricedown, 22px, weight normal
  Track title: Oswald Light, 20px, weight 300
  Icons stay on the Nerd Font. Pricedown has no icon glyphs.

Off
  Waybar layout: $(tr -d '[:space:]' <"$PREV_LAYOUT" 2>/dev/null || printf '%s' "$DEFAULT_LAYOUT")
  Saved in: ${PREV_LAYOUT}
  Alchemy face: Agave Nerd Font Propo, DM Sans, JetBrainsMono Nerd Font Propo, bold
  File: ~/.config/waybar/themes/alchemy/style.css
  There is no waybar layout named gruvbox. gruv-blur is the gruv layout on the switcher.

Left alone. Each one already has its own static file:
  Obsidian notes: Oswald (vault appearance.json, snippet gta-oswald.css)
  Ghostty: JetBrainsMono Nerd Font (~/.config/ghostty/config)
  Soundboard: Teko headings, Barlow body (soundsbored panel.py)
EOF
}

apply_flavor() {
	local theme="$1"
	shift
	# shellcheck disable=SC2090
	env "$@" bash "$APPLY" "$theme"
}

cmd_on() {
	mkdir -p "$STATE"
	apply_outfit on
	if [[ -f "$THEME_ACTIVE" ]]; then
		# Studio session stays on the Frappé pastel. The desktop theme
		# (Gruvbox, Mocha, anything else) does not repaint the desk.
		write_surfaces frappe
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
		apply_outfit off
		write_surfaces leonida
		notify "Studio theme" "Catppuccin Frappé did not apply. Stream surfaces stayed Leonida."
		printf 'failed\n'
		return 1
	fi
	restore_mocha_seed
	trap - EXIT
	printf 'frappe\n' >"$THEME_ACTIVE"
	printf 'catppuccin\n' >"$STATE/studio-applied"
	sync_from_switcher
	notify "Studio theme" "Catppuccin Frappé. Bar face is Pricedown until this turns off."
	printf 'applied\n'
}

cmd_off() {
	mkdir -p "$STATE"
	apply_outfit off
	if [[ ! -f "$THEME_ACTIVE" ]]; then
		write_surfaces leonida
		printf 'kept\n'
		return 0
	fi
	local prev="catppuccin" applied="catppuccin" live=""
	if [[ -f "$PREVIOUS" ]]; then
		prev=$(tr -d '[:space:]' <"$PREVIOUS")
	fi
	[[ -n "$prev" ]] || prev="catppuccin"
	if [[ -f "$STATE/studio-applied" ]]; then
		applied=$(tr -d '[:space:]' <"$STATE/studio-applied")
	fi
	[[ -n "$applied" ]] || applied="catppuccin"
	if [[ -f "$CURRENT" ]]; then
		live=$(tr -d '[:space:]' <"$CURRENT")
	fi
	# Super+W changed the theme after this session turned on. Putting the
	# saved theme back would throw that choice away.
	if [[ -n "$live" && "$live" != "$applied" ]]; then
		rm -f "$THEME_ACTIVE" "$STATE/studio-applied" "$STATE/mirrored-theme"
		write_surfaces leonida
		notify "Studio theme" "Switcher is on ${live}. Left that in place. Stream surfaces are Leonida."
		printf 'left\n'
		return 0
	fi
	if [[ -f "$PALETTE_JSON" && ! -f "$MOCHA_SEED" ]]; then
		cp -a "$PALETTE_JSON" "$MOCHA_SEED"
	fi
	trap restore_mocha_seed EXIT
	apply_flavor "$prev" THEME_SKIP_WALLPAPER=1 || true
	restore_mocha_seed
	trap - EXIT
	rm -f "$THEME_ACTIVE" "$STATE/studio-applied" "$STATE/mirrored-theme"
	write_surfaces leonida
	notify "Studio theme" "Restored ${prev}. Bar layout is alchemy again. Stream surfaces are Leonida."
	printf 'restored\n'
}

usage() {
	echo "usage: studio-theme.sh on|off|sync" >&2
	exit 2
}

cmd=${1:-}
case "$cmd" in
	on) cmd_on ;;
	off) cmd_off ;;
	sync) sync_from_switcher ;;
	*) usage ;;
esac
