#!/usr/bin/env bash
# Put an image on the Wayland clipboard as image/png + file URI.
# Electron (Obsidian) ignores image/png-only wl-copy offers.
set -euo pipefail
exec python3 "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/clipboard-image.py" "$@"
