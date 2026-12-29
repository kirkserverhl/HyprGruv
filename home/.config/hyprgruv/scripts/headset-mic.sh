#!/usr/bin/env bash
# Arm the combo-jack headset mic on the ALC897.
#
# The Beelink has one TRRS headset jack. The codec calls the mic contact
# "Rear Mic". PipeWire only publishes the internal digital mic, so OBS opens
# front:CARD=Generic_1,DEV=0 itself. This script turns that capture on.
set -euo pipefail

card=""
for id_path in /proc/asound/card*/id; do
	if [[ "$(cat "$id_path")" == "Generic_1" ]]; then
		card="${id_path#/proc/asound/card}"
		card="${card%/id}"
		break
	fi
done

if [[ -z "$card" ]]; then
	echo "ALC897 card Generic_1 not found" >&2
	exit 1
fi

amixer -c "$card" sset 'Input Source' 'Rear Mic' >/dev/null
amixer -c "$card" sset 'Input Source',1 'Rear Mic' >/dev/null || true
amixer -c "$card" sset Capture 48 cap >/dev/null
amixer -c "$card" sset 'Rear Mic Boost' 2 >/dev/null

# Publish a 48 kHz PipeWire source. The raw ALSA "front" device opened at
# 44100 inside OBS and the mic landed ~750 ms late.
if ! pactl list short sources | awk '{print $2}' | grep -qx 'headset_mic'; then
	pactl load-module module-alsa-source \
		device=hw:CARD=Generic_1,DEV=0 \
		source_name=headset_mic \
		rate=48000 \
		format=s16le \
		channels=2 \
		fragments=2 \
		fragment_size=1920 \
		source_properties="device.description=Headset\ Mic" \
		>/dev/null
fi
