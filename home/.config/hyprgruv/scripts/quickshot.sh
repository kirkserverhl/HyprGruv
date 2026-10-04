#!/usr/bin/env bash
# Fast region screenshot → clipboard.
# Copies PNG + file URI so Electron apps (Obsidian) can paste. hyprshot's
# wl-copy --type image/png is not enough: Obsidian's paste handler ignores
# image-only Wayland offers. --format/--quality are not hyprshot options.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT="${XDG_RUNTIME_DIR:-/tmp}/hyprgruv-clipboard.png"

geo="$(slurp -d)" || exit 0
[[ -z "${geo:-}" ]] && exit 0
grim -g "$geo" "$OUT"

"$SCRIPT_DIR/clipboard-image.sh" "$OUT"
notify-send -e -u low -t 5000 -i "$OUT" -a Hyprshot \
    "Screenshot copied" "Image copied to the clipboard"
