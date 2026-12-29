#!/usr/bin/env bash
# Put soundsbored on the stream without restarting OBS.
#
# mpv plays to a virtual sink named "soundsbored". A loopback copies that
# sink onto the StreamAudio mix OBS Desktop Audio is actually reading.
# The headset hears that same mix. Several sinks share the name StreamAudio,
# and the idle copy is silent in the earcups.
#
# Super+Shift+A opens the board and runs this check.
# Super+Ctrl+A runs the check without opening the board.
# Super+Alt+Shift+A fades the current clips.
# Super+Ctrl+Shift+A stops the current clips.
set -euo pipefail

SINK=soundsbored
LINE2='alsa_output.pci-0000_04_00.6.HiFi__Line2__sink'
QUIET=0
if [[ "${1:-}" == "--quiet" ]]; then
  QUIET=1
fi

say() {
  printf '%s\n' "$1"
  if [[ "$QUIET" -eq 0 ]] && command -v notify-send >/dev/null 2>&1; then
    notify-send -a soundsbored -t 8000 "Soundsbored" "$1"
  fi
}

# Pulse index of the StreamAudio sink OBS Desktop Audio is reading.
stream_sink_index() {
  python3 - <<'PY'
import json, subprocess
data = json.loads(subprocess.check_output(["pw-dump"], text=True))
nodes = {}
for obj in data:
    if obj.get("type") == "PipeWire:Interface:Node":
        nodes[obj["id"]] = obj.get("info", {}).get("props", {})
chosen = None
for obj in data:
    if obj.get("type") != "PipeWire:Interface:Link":
        continue
    info = obj["info"]
    dest = nodes.get(info.get("input-node-id"), {})
    src = nodes.get(info.get("output-node-id"), {})
    if dest.get("media.name") == "Desktop Audio" and src.get("node.name") == "StreamAudio":
        chosen = src.get("object.serial")
        break
if chosen is None:
    sinks = []
    for props in nodes.values():
        if props.get("node.name") == "StreamAudio" and props.get("media.class") == "Audio/Sink":
            sinks.append(props.get("object.serial"))
    if len(sinks) == 1:
        chosen = sinks[0]
if chosen is not None:
    print(chosen)
PY
}

loop_module_id() {
  pactl list short modules | awk '$2 == "module-loopback" && index($0, "source=soundsbored.monitor") { print $1; exit }'
}

loop_targets() {
  local id="$1"
  pactl list short modules | awk -v id="$id" '$1 == id {
    if (match($0, /sink=[^ ]+/)) print substr($0, RSTART + 5, RLENGTH - 5)
    exit
  }'
}

if ! command -v pactl >/dev/null 2>&1; then
  say "pactl is missing. PipeWire is not available."
  exit 1
fi

if ! pactl list short sinks | awk '{print $2}' | grep -qx "$SINK"; then
  pactl load-module module-null-sink \
    sink_name="$SINK" \
    channels=2 \
    rate=48000 \
    sink_properties="device.description=Soundsbored session.suspend-timeout-seconds=0" \
    >/dev/null
fi

dest="$(stream_sink_index || true)"
if [[ -z "$dest" ]]; then
  say "Headset cannot hear the board. The stream mix is missing."
  exit 0
fi

loop="$(loop_module_id || true)"
if [[ -n "$loop" ]]; then
  target="$(loop_targets "$loop" || true)"
  if [[ "$target" != "$dest" ]]; then
    pactl unload-module "$loop" >/dev/null
    loop=""
  fi
fi
if [[ -z "$loop" ]]; then
  pactl load-module module-loopback \
    "source=${SINK}.monitor" \
    "sink=${dest}" \
    latency_msec=40 \
    source_dont_move=true \
    sink_dont_move=true \
    "sink_input_properties=media.name=soundsbored-board" \
    >/dev/null
  loop="$(loop_module_id || true)"
fi

pactl set-sink-mute "$dest" 0 >/dev/null || true
pactl suspend-sink "$SINK" 0 >/dev/null 2>&1 || true

if [[ -n "$loop" ]]; then
  input="$(pactl list sink-inputs | awk -v mod="$loop" '
    /^Sink Input #/ { id = $3; sub(/^#/, "", id) }
    /Owner Module:/ { owner = $3 }
    owner == mod && id != "" { print id; exit }
  ')"
  if [[ -n "${input:-}" ]]; then
    pactl set-sink-input-mute "$input" 0 >/dev/null || true
    pactl set-sink-input-volume "$input" 100% >/dev/null || true
    pactl move-sink-input "$input" "$dest" >/dev/null 2>&1 || true
  fi
fi

board_ok=0
if [[ -n "${input:-}" ]]; then
  state="$(pactl list sink-inputs | awk -v id="$input" '
    /^Sink Input #/ { cur = $3; sub(/^#/, "", cur) }
    cur == id && /^[[:space:]]*Sink: / { sink = $2 }
    cur == id && /^[[:space:]]*Mute: / { mute = $2 }
    END { print sink, mute }
  ')"
  [[ "$state" == "$dest no" ]] && board_ok=1
fi

game_ok=0
line2_id="$(pactl list short sinks | awk -v name="$LINE2" '$2 == name { print $1; exit }')"
game_state="$(pactl list sink-inputs | awk '
  /^Sink Input #/ { id = $3; sub(/^#/, "", id); sink = ""; mute = "" }
  /^[[:space:]]*Sink: / { sink = $2 }
  /^[[:space:]]*Mute: / && mute == "" { mute = $2 }
  /media.name = "headset-stream-game"/ { print sink, mute; exit }
')"
[[ -n "$line2_id" && "$game_state" == "$line2_id no" ]] && game_ok=1

if [[ "$board_ok" -eq 1 && "$game_ok" -eq 1 ]]; then
  say "Headset can hear the board and the game."
elif [[ "$board_ok" -eq 1 ]]; then
  say "Headset can hear the board. Game audio is not on the headset."
else
  say "Headset cannot hear the board."
fi
