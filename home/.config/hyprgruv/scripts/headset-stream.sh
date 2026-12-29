#!/usr/bin/env bash
# Play the stream mix in the combo-jack headphones.
#
# The mic stays on the PipeWire source headset_mic. OBS already records
# that source, and this script does not retarget it.
#
# Desktop Audio in OBS records the StreamAudio monitor, not the headphone
# jack, so this playback is not captured back into the stream.
# The earcup gets:
#   - StreamAudio (Spotify and the soundboard, the desktop half of the mix)
#   - the UGREEN capture card (game audio)
#   - a quiet copy of headset_mic so you can hear yourself
# A full-level copy of the mic into this jack howls. 10% is the self-check.
set -euo pipefail

DESK_TAG='headset-stream-desk'
GAME_TAG='headset-stream-game'
MIC_TAG='headset-stream-mic'
MIC_PERCENT=10
LINE2='alsa_output.pci-0000_04_00.6.HiFi__Line2__sink'
QUIET=0
WATCH=0

for arg in "$@"; do
	case "$arg" in
	--quiet) QUIET=1 ;;
	--watch) WATCH=1 ;;
	*)
		echo "usage: headset-stream.sh [--quiet] [--watch]" >&2
		exit 2
		;;
	esac
done

say() {
	printf '%s\n' "$1"
	if [[ "$QUIET" -eq 0 ]] && command -v notify-send >/dev/null 2>&1; then
		notify-send -a headset-stream -t 5000 "Headset" "$1" || true
	fi
}

module_id() {
	local tag="$1"
	pactl list short modules | awk -v tag="media.name=${tag}" '$2 == "module-loopback" && index($0, tag) { print $1; exit }'
}

sink_input_id() {
	local tag="$1"
	pactl list sink-inputs | awk -v tag="$tag" '
		/^Sink Input #/ { id = $3; sub(/^#/, "", id) }
		$0 ~ "media.name = \"" tag "\"" { print id; exit }
	'
}

unload_tag() {
	local tag="$1" id
	while id="$(module_id "$tag")" && [[ -n "$id" ]]; do
		pactl unload-module "$id" >/dev/null
	done
}

load_loop() {
	local tag="$1" source="$2" volume="$3" latency="$4" id tries
	if [[ -z "$source" ]]; then
		unload_tag "$tag"
		return 0
	fi
	if [[ -z "$(module_id "$tag")" ]]; then
		pactl load-module module-loopback \
			"source=${source}" \
			"sink=${LINE2}" \
			"latency_msec=${latency}" \
			remix=true \
			source_dont_move=true \
			sink_dont_move=true \
			"sink_input_properties=media.name=${tag}" \
			>/dev/null
	fi
	for tries in 1 2 3 4 5 6 7 8; do
		id="$(sink_input_id "$tag" || true)"
		if [[ -n "$id" ]]; then
			pactl set-sink-input-mute "$id" 0 >/dev/null || true
			pactl set-sink-input-volume "$id" "${volume}%" >/dev/null || true
			pactl move-sink-input "$id" "$LINE2" >/dev/null 2>&1 || true
			return 0
		fi
		sleep 0.2
	done
	return 1
}

# Pulse index of the StreamAudio sink OBS Desktop Audio is actually reading.
# Duplicate null sinks share the name StreamAudio. The idle copy is the wrong one.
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

ensure_stream_sink() {
	local idx
	idx="$(stream_sink_index || true)"
	if [[ -n "$idx" ]]; then
		printf '%s\n' "$idx"
		return 0
	fi
	if pactl list short sinks | awk '$2 == "StreamAudio" { found = 1 } END { exit !found }'; then
		pactl list short sinks | awk '$2 == "StreamAudio" { print $1; exit }'
		return 0
	fi
	pactl load-module module-null-sink \
		sink_name=StreamAudio \
		channels=2 \
		rate=48000 \
		sink_properties='device.description=Stream_Audio' \
		>/dev/null
	pactl list short sinks | awk '$2 == "StreamAudio" { print $1; exit }'
}

# Several null sinks were named StreamAudio. OBS listens to one of them.
# Spotify on a different copy never reached the stream. Move those copies
# onto the sink OBS records. Leave Spotify alone if it is on the speakers.
heal_stream_inputs() {
	local chosen="$1" id sink name
	while read -r id sink; do
		[[ -n "$id" && -n "$sink" && "$sink" != "$chosen" ]] || continue
		name="$(pactl list short sinks | awk -v id="$sink" '$1 == id { print $2; exit }')"
		# Spotify only moves between StreamAudio copies. The soundboard
		# loop follows the default sink unless it is pinned here.
		if [[ "$name" == "StreamAudio" ]]; then
			pactl move-sink-input "$id" "$chosen" >/dev/null || true
		fi
	done < <(pactl list sink-inputs | awk '
		/^Sink Input #/ { id = $3; sub(/^#/, "", id) }
		/^[[:space:]]*Sink: / { sink = $2 }
		/media.name = "Spotify"/ { kind = "spotify" }
		/media.name = "loopback-998-13 output"/ { kind = "board" }
		kind != "" && sink != "" { print id, sink, kind; kind = "" }
	')
	# Pin the board onto the sink OBS records, wherever it wandered.
	id="$(pactl list sink-inputs | awk '
		/^Sink Input #/ { id = $3; sub(/^#/, "", id) }
		/^[[:space:]]*Sink: / { sink = $2 }
		/media.name = "loopback-998-13 output"/ { print id, sink; exit }
	')"
	if [[ -n "$id" ]]; then
		set -- $id
		if [[ "${2:-}" != "$chosen" ]]; then
			pactl move-sink-input "$1" "$chosen" >/dev/null || true
		fi
	fi
}

# A volume-key mute flips this sink off and also opens the codec Master
# switch. The speaker watcher turns the hub back on and never this jack,
# so the ears stay dead until Master is on again.
keep_jack_on() {
	pactl set-sink-mute "$LINE2" 0 >/dev/null || true
	if [[ -e /proc/asound/Generic_1 ]]; then
		amixer -c Generic_1 sset Master unmute >/dev/null 2>&1 || true
		amixer -c Generic_1 sset Front unmute >/dev/null 2>&1 || true
		amixer -c Generic_1 sset Headphone unmute >/dev/null 2>&1 || true
	fi
}

ensure_routes() {
	local stream game
	if ! pactl list short sinks | awk -v sink="$LINE2" '$2 == sink { found = 1 } END { exit !found }'; then
		return 1
	fi
	keep_jack_on
	stream="$(ensure_stream_sink || true)"
	if [[ -z "$stream" ]]; then
		return 1
	fi
	heal_stream_inputs "$stream"
	# A muted mix, or a muted copy of the board into it, leaves the
	# earcups with only the mic. Opening the board checks this too.
	pactl set-sink-mute "$stream" 0 >/dev/null || true
	board_loop="$(pactl list short modules | awk '$2 == "module-loopback" && index($0, "source=soundsbored.monitor") { print $1; exit }')"
	if [[ -n "$board_loop" ]]; then
		board_input="$(pactl list sink-inputs | awk -v mod="$board_loop" '
			/^Sink Input #/ { id = $3; sub(/^#/, "", id) }
			/Owner Module:/ { owner = $3 }
			owner == mod && id != "" { print id; exit }
		')"
		if [[ -n "${board_input:-}" ]]; then
			pactl set-sink-input-mute "$board_input" 0 >/dev/null || true
			pactl move-sink-input "$board_input" "$stream" >/dev/null 2>&1 || true
		fi
	fi
	game="$(pactl list short sources | awk '$2 ~ /^alsa_input\.usb-MACROSILICON_UGREEN_.*\.analog-stereo$/ { print $1; exit }')"
	load_loop "$DESK_TAG" "$stream" 100 25 || true
	if [[ -n "$game" ]]; then
		load_loop "$GAME_TAG" "$game" 100 25 || true
	else
		unload_tag "$GAME_TAG"
	fi
	if pactl list short sources | awk '$2 == "headset_mic" { found = 1 } END { exit !found }'; then
		load_loop "$MIC_TAG" headset_mic "$MIC_PERCENT" 10 || true
	else
		unload_tag "$MIC_TAG"
	fi
	return 0
}

if [[ "$WATCH" -eq 1 ]]; then
	while true; do
		ensure_routes || true
		sleep 10
	done
fi

if ! ensure_routes; then
	echo "Headphone jack is not available yet."
	exit 0
fi

say "Headphones are playing the stream mix. The mic input is unchanged."
