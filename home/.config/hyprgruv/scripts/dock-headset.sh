#!/usr/bin/env bash
# Room speakers on the Plugable UD-6950H aux jack.
#
# The onboard combo jack is the in-ear monitor. headset-stream.sh owns
# that mix (desktop, game, quiet mic) and this script does not touch it.
#
# This jack is the normal speaker output:
#   - the default sink, so ordinary apps play here
#   - a copy of StreamAudio, so Spotify and the soundboard are audible
#     in the room as well as in the headphones and on the stream
#
# The codec only makes sound on the 5.1 profile. Analog stereo stays silent.
# The mic is not copied here. Room speakers plus a live mic howl.
# Game audio stays in the headphones.
set -euo pipefail

PROFILE='output:analog-surround-51+input:analog-stereo'
SPEAKER_TAG='desk-speakers'
# Old earcup routes. This jack is speakers now, so drop them.
OLD_TAGS=(dock-headset-mic dock-headset-game desk-headset-mic)
LINE2='alsa_output.pci-0000_04_00.6.HiFi__Line2__sink'
QUIET=0
WATCH=0

for arg in "$@"; do
	case "$arg" in
	--quiet) QUIET=1 ;;
	--watch) WATCH=1 ;;
	*)
		echo "usage: dock-headset.sh [--quiet] [--watch]" >&2
		exit 2
		;;
	esac
done

say() {
	printf '%s\n' "$1"
	if [[ "$QUIET" -eq 0 ]] && command -v notify-send >/dev/null 2>&1; then
		notify-send -a dock-headset -t 5000 "Speakers" "$1" || true
	fi
}

card_name() {
	pactl list short cards | awk '/alsa_card\.usb-DisplayLink_Plugable/ { print $2; exit }'
}

active_profile() {
	local card="$1"
	pactl list cards | awk -v card="$card" '
		$0 ~ "Name: " card "$" { found=1 }
		found && /Active Profile:/ { print $3; exit }
	'
}

node_name() {
	local kind="$1" pattern="$2"
	pactl list short "$kind" | awk -v pattern="$pattern" '$2 ~ pattern { print $2; exit }'
}

module_id() {
	local tag="$1"
	pactl list short modules | awk -v tag="media.name=${tag}" '$2 == "module-loopback" && index($0, tag) { print $1; exit }'
}

module_line() {
	local id="$1"
	pactl list short modules | awk -v id="$id" '$1 == id { print; exit }'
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

# Pulse index of the StreamAudio sink OBS Desktop Audio is reading.
# Duplicate null sinks share that name. An idle copy is the wrong one.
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

load_loop() {
	local tag="$1" source="$2" volume="$3" sink_name="$4" id tries line
	id="$(module_id "$tag" || true)"
	if [[ -n "$id" ]]; then
		line="$(module_line "$id")"
		if [[ "$line" != *"source=${source}"* || "$line" != *"sink=${sink_name}"* ]]; then
			unload_tag "$tag"
			id=""
		fi
	fi
	if [[ -z "$id" ]]; then
		pactl load-module module-loopback \
			"source=${source}" \
			"sink=${sink_name}" \
			latency_msec=25 \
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
			pactl move-sink-input "$id" "$sink_name" >/dev/null 2>&1 || true
			return 0
		fi
		sleep 0.2
	done
	return 1
}

sink_name_for() {
	local id="$1"
	pactl list short sinks | awk -v id="$id" '$1 == id { print $2; exit }'
}

# Headphones keep the stream monitor. Ordinary playback goes to the speakers.
# StreamAudio stays put: OBS and the headphones already read it, and a copy
# of it is looped to the speakers.
route_playback() {
	local speaker="$1" id sink media app name
	while read -r id sink media app; do
		[[ -n "$id" && -n "$sink" ]] || continue
		case "$media" in
		headset-stream-* | desk-speakers) continue ;;
		esac
		name="$(sink_name_for "$sink")"
		if [[ "$app" == "OBS" ]]; then
			if [[ "$name" != "$LINE2" && "$sink" != "$LINE2" ]]; then
				pactl move-sink-input "$id" "$LINE2" >/dev/null 2>&1 || true
			fi
			continue
		fi
		case "$name" in
		StreamAudio | soundsbored | "$speaker") continue ;;
		esac
		case "$name" in
		"$LINE2" | alsa_output.pci-0000_04_00.1.*)
			pactl move-sink-input "$id" "$speaker" >/dev/null 2>&1 || true
			;;
		esac
	done < <(pactl list sink-inputs | awk '
		function flush() {
			if (id != "") print id, sink, media, app
		}
		/^Sink Input #/ {
			flush()
			id = $3
			sub(/^#/, "", id)
			sink = ""
			media = "-"
			app = "-"
		}
		/^[[:space:]]*Sink: / { sink = $2 }
		/media.name = / {
			media = $0
			sub(/.*media.name = "/, "", media)
			sub(/".*/, "", media)
		}
		/application.name = / {
			app = $0
			sub(/.*application.name = "/, "", app)
			sub(/".*/, "", app)
		}
		END { flush() }
	')
}

ensure_routes() {
	local card profile sink stream tag
	card="$(card_name || true)"
	if [[ -z "$card" ]]; then
		return 1
	fi

	profile="$(active_profile "$card" || true)"
	if [[ "$profile" != "$PROFILE" ]]; then
		pactl set-card-profile "$card" "$PROFILE" || true
	fi

	sink="$(node_name sinks 'alsa_output[.]usb-DisplayLink_Plugable.*[.]analog-surround-51$' || true)"
	if [[ -z "$sink" ]]; then
		unload_tag "$SPEAKER_TAG"
		return 1
	fi

	pactl set-sink-mute "$sink" 0 >/dev/null || true
	pactl set-sink-volume "$sink" 100% >/dev/null || true
	if [[ -e /proc/asound/UD6950H ]]; then
		amixer -c UD6950H sset 'Plugable Audio Playback' 100% unmute >/dev/null 2>&1 || true
	fi

	for tag in "${OLD_TAGS[@]}"; do
		unload_tag "$tag"
	done

	# The speaker jack often reads unplugged, so PipeWire will not keep
	# it as the active default. Ask anyway, then move ordinary playback.
	if [[ "$(pactl get-default-sink || true)" != "$sink" ]]; then
		pactl set-default-sink "$sink" >/dev/null || true
	fi
	route_playback "$sink"

	stream="$(stream_sink_index || true)"
	if [[ -z "$stream" ]]; then
		stream="$(pactl list short sinks | awk '$2 == "StreamAudio" && $NF == "RUNNING" { print $1; exit }')"
	fi
	if [[ -z "$stream" ]]; then
		stream="$(pactl list short sinks | awk '$2 == "StreamAudio" { print $1; exit }')"
	fi
	if [[ -n "$stream" ]]; then
		load_loop "$SPEAKER_TAG" "$stream" 100 "$sink" || true
	else
		unload_tag "$SPEAKER_TAG"
	fi
	return 0
}

if [[ "$WATCH" -eq 1 ]]; then
	told=0
	while true; do
		if ensure_routes; then
			if [[ "$told" -eq 0 ]]; then
				say "Speakers are the hub aux. Headphones still monitor the stream."
				told=1
			fi
		else
			told=0
		fi
		# Wake on a new playback stream instead of waiting out the full pause.
		if read -r -t 10 _; then
			:
		fi
	done < <(pactl subscribe 2>/dev/null | grep --line-buffered -E "Event 'new' on (sink-input|sink|card) ")
fi

if ! ensure_routes; then
	echo "Plugable speaker jack is not available yet."
	exit 0
fi

say "Speakers are the hub aux. Headphones still monitor the stream."
