#!/usr/bin/env bash
# Pick a note in the GTA vault and open it in Obsidian.
# This is not nydragon/rofi-obsidian. That program lists vaults.
# This lists notes in the one vault the show already uses.
set -euo pipefail

VAULT="${HOME}/Documents/HorrorShowGTA/assets/GTA 6"
THEME="${HOME}/.config/rofi/config-launcher.rasi"
VAULT_NAME="GTA 6"

if [[ ! -d "$VAULT" ]]; then
	echo "Vault is missing: $VAULT" >&2
	exit 1
fi

mapfile -t notes < <(
	find "$VAULT" \
		\( -name .obsidian -o -name Attachments \) -prune -o \
		-type f -name '*.md' -printf '%T@\t%P\n' |
		sort -nr |
		cut -f2- |
		sed 's/\.md$//'
)

if [[ ${#notes[@]} -eq 0 ]]; then
	echo "No notes in $VAULT" >&2
	exit 1
fi

pkill -x rofi 2>/dev/null || true
choice="$(printf '%s\n' "${notes[@]}" | rofi -dmenu -i -p "Note" -config "$THEME")" || exit 0
[[ -n "$choice" ]] || exit 0

file="$(python3 -c 'import urllib.parse, sys; print(urllib.parse.quote(sys.argv[1], safe="/"))' "$choice")"
vault="$(python3 -c 'import urllib.parse, sys; print(urllib.parse.quote(sys.argv[1], safe=""))' "$VAULT_NAME")"
exec /usr/bin/obsidian "obsidian://open?vault=${vault}&file=${file}"
