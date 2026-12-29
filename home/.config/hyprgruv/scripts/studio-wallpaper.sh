#!/usr/bin/env bash
# studio-wallpaper.sh — per-monitor HorrorShowGTA plates for the studio session.
#
# Waypaper is set to "monitors = All", and a plain `awww img` paints every
# output. This talks to awww with one output at a time, and only while the
# studio session is up. It does not write last_wallpaper, default_wp, or the
# waypaper config, so login restore stays on the wallpaper you had before.
#
#   studio-wallpaper.sh on      snapshot each output, then set the plates
#   studio-wallpaper.sh off     put that snapshot back
#   studio-wallpaper.sh status
#
# Plates, matched to the desk in conf/monitors.lua (the TV is left alone):
#   24CN65 portrait     HorrorShowGTA_Left_Portrait_1080x1920.jpg
#   LG FULL HD          HorrorShowGTA_Center_1920x1080.jpg
#   LG Monitor          HorrorShowGTA_Right_1920x1080.jpg
set -uo pipefail

STATE="${XDG_STATE_HOME:-$HOME/.local/state}/hyprgruv/studio-fill"
SNAP="$STATE/wallpapers.tsv"
ACTIVE="$STATE/wallpapers.active"
LOG=/tmp/studio-wallpaper.log

notify() {
	command -v notify-send >/dev/null 2>&1 || return 0
	notify-send -a "Studio" -u low -t 2500 "$1" "$2" || true
}

log() {
	printf '%s %s\n' "$(date -Is)" "$*" >>"$LOG"
}

plate_path() {
	local name="$1" dir cand
	local dirs=(
		"$HOME/Documents/HorrorShowGTA/assets/images/wallpapers"
		"$HOME/Downloads"
	)
	for dir in "${dirs[@]}"; do
		cand="$dir/$name"
		if [[ -f "$cand" ]]; then
			printf '%s\n' "$cand"
			return 0
		fi
	done
	return 1
}

ensure_awww() {
	if awww query >/dev/null 2>&1; then
		return 0
	fi
	if ! pgrep -x awww-daemon >/dev/null 2>&1; then
		log "starting awww-daemon"
		nohup awww-daemon >>"$LOG" 2>&1 &
		disown 2>/dev/null || true
	fi
	local i
	for i in $(seq 1 40); do
		if awww query >/dev/null 2>&1; then
			return 0
		fi
		sleep 0.1
	done
	log "awww not ready"
	return 1
}

# stdout: role<TAB>output<TAB>description  for the three desk panels that are connected
assign_outputs() {
	hyprctl monitors -j | python3 -c '
import json, sys
mons = json.load(sys.stdin)
taken = set()

def emit(role, mon):
    if role in taken:
        return
    taken.add(role)
    desc = (mon.get("description") or "").replace("\t", " ")
    mon_name = mon.get("name") or ""
    print(role + "\t" + mon_name + "\t" + desc)

for mon in mons:
    desc = mon.get("description") or ""
    if "24CN65" in desc:
        emit("left", mon)
    elif "LG FULL HD" in desc:
        emit("center", mon)
    elif "LG Monitor" in desc and "TV" not in desc:
        emit("right", mon)

if {"left", "center", "right"} <= taken:
    raise SystemExit

# Geometry fallback when a description is missing. Skip the TV.
rest = [m for m in mons if "TV" not in (m.get("description") or "")]
portraits = [m for m in rest if m.get("transform") in (1, 3, 5, 7)]
landscapes = [m for m in rest if m.get("transform") not in (1, 3, 5, 7)]
landscapes.sort(key=lambda m: m.get("x") or 0)
if "left" not in taken and portraits:
    emit("left", portraits[0])
if len(landscapes) >= 2:
    if "center" not in taken:
        emit("center", landscapes[0])
    if "right" not in taken:
        emit("right", landscapes[-1])
elif len(landscapes) == 1 and "center" not in taken and "right" not in taken:
    emit("center", landscapes[0])
'
}

snapshot_current() {
	local tmp
	tmp=$(mktemp "$STATE/wallpapers.tsv.XXXXXX")
	# name, description, image. Description is how the desk identifies a panel
	# after a cable swap changes DP-1 / HDMI-A-1.
	if ! python3 -c '
import json, re, subprocess, sys
query = subprocess.check_output(["awww", "query"], text=True)
mons = json.loads(subprocess.check_output(["hyprctl", "monitors", "-j"], text=True))
desc_of = {}
for mon in mons:
    name = mon.get("name") or ""
    desc_of[name] = (mon.get("description") or "").replace("\t", " ")
pat = re.compile(r"^: ([^:]+): .*currently displaying: (?:image: (.+)|color: (\S+))\s*$")
rows = []
for line in query.splitlines():
    match = pat.match(line)
    if not match:
        continue
    name, image, color = match.group(1).strip(), match.group(2), match.group(3)
    value = image if image else "color:" + color
    rows.append(name + "\t" + desc_of.get(name, "") + "\t" + value)
if not rows:
    raise SystemExit(1)
print("\n".join(rows))
' >"$tmp"; then
		rm -f "$tmp"
		log "could not read awww query"
		return 1
	fi
	if [[ ! -s "$tmp" ]]; then
		rm -f "$tmp"
		log "awww query had no images"
		return 1
	fi
	mv "$tmp" "$SNAP"
	log "saved $(wc -l <"$SNAP") outputs"
}

apply_image() {
	local output="$1" image="$2"
	awww img -o "$output" --resize crop --transition-type none "$image" >>"$LOG" 2>&1
}

cmd_on() {
	local left center right missing=() applied=() changed=() line role output desc image current=""
	mkdir -p "$STATE"
	if ! ensure_awww; then
		notify "Studio wallpapers" "awww is not running, so the plates were not set."
		return 1
	fi
	left=$(plate_path "HorrorShowGTA_Left_Portrait_1080x1920.jpg") || missing+=("left portrait")
	center=$(plate_path "HorrorShowGTA_Center_1920x1080.jpg") || missing+=("center")
	right=$(plate_path "HorrorShowGTA_Right_1920x1080.jpg") || missing+=("right")
	if [[ ${#missing[@]} -eq 3 ]]; then
		log "no plate files found"
		notify "Studio wallpapers" "The three HorrorShowGTA plates are not on disk."
		return 1
	fi
	if [[ ! -f "$SNAP" ]]; then
		if ! snapshot_current; then
			notify "Studio wallpapers" "Could not save the current wallpaper on each monitor."
			return 1
		fi
	else
		log "snapshot already stored, leaving it"
	fi

	current=$(awww query 2>/dev/null || true)
	while IFS=$'\t' read -r role output desc; do
		[[ -n "$role" && -n "$output" ]] || continue
		case "$role" in
			left) image=$left ;;
			center) image=$center ;;
			right) image=$right ;;
			*) continue ;;
		esac
		if [[ -z "$image" ]]; then
			log "skip $role ($output): file missing"
			continue
		fi
		if grep -F ": ${output}:" <<<"$current" | grep -F -q "image: ${image}"; then
			applied+=("$role $output")
			log "already $role on $output"
			continue
		fi
		if apply_image "$output" "$image"; then
			applied+=("$role $output")
			changed+=("$role")
			log "set $role on $output ($desc) <- $image"
		else
			missing+=("$role")
			log "awww img failed for $output"
		fi
	done < <(assign_outputs)

	if [[ ${#applied[@]} -eq 0 ]]; then
		log "no monitor matched a plate"
		# Keep the snapshot only when we still have one from an earlier success.
		if [[ ! -f "$ACTIVE" ]]; then
			rm -f "$SNAP"
		fi
		notify "Studio wallpapers" "No desk monitor matched the left, center, and right plates."
		return 1
	fi
	printf '1\n' >"$ACTIVE"
	if [[ ${#changed[@]} -gt 0 ]]; then
		notify "Studio wallpapers" "Set ${applied[*]}."
	fi
	printf 'on\n'
}

restore_one() {
	local output="$1" value="$2"
	if [[ "$value" == color:* ]]; then
		awww img -o "$output" --transition-type none "${value#color:}" >>"$LOG" 2>&1
	else
		awww img -o "$output" --resize crop --transition-type none "$value" >>"$LOG" 2>&1
	fi
}

cmd_off() {
	local name desc value output failed=0
	if [[ ! -f "$SNAP" ]]; then
		rm -f "$ACTIVE"
		printf 'unchanged\n'
		return 0
	fi
	if ! ensure_awww; then
		log "awww not ready for restore; keeping snapshot"
		notify "Studio wallpapers" "awww is not running, so the previous wallpapers are still saved."
		return 1
	fi
	declare -A now_name=()
	while IFS=$'\t' read -r output desc; do
		[[ -n "$output" && -n "$desc" ]] || continue
		now_name["$desc"]=$output
	done < <(hyprctl monitors -j | python3 -c '
import json, sys
for mon in json.load(sys.stdin):
    desc = (mon.get("description") or "").replace("\t", " ")
    name = mon.get("name") or ""
    if name and desc:
        print(f"{name}\t{desc}")
')
	while IFS=$'\t' read -r name desc value; do
		[[ -n "$name" && -n "$value" ]] || continue
		output=$name
		if [[ -n "$desc" && -n "${now_name[$desc]:-}" ]]; then
			output=${now_name[$desc]}
		fi
		if [[ "$value" != color:* && ! -f "$value" ]]; then
			log "missing saved image for $output: $value"
			failed=1
			continue
		fi
		if restore_one "$output" "$value"; then
			log "restored $output <- $value"
		else
			log "restore failed for $output"
			failed=1
		fi
	done <"$SNAP"
	if [[ "$failed" -ne 0 ]]; then
		notify "Studio wallpapers" "Some monitors did not take the previous image. The snapshot was kept."
		return 1
	fi
	rm -f "$SNAP" "$ACTIVE"
	printf 'restored\n'
}

cmd_status() {
	if [[ -f "$ACTIVE" && -f "$SNAP" ]]; then
		printf 'on\n'
	else
		printf 'off\n'
	fi
}

usage() {
	echo "usage: studio-wallpaper.sh [on|off|status]" >&2
	exit 2
}

cmd=${1:-on}
case "$cmd" in
	on) cmd_on ;;
	off) cmd_off ;;
	status) cmd_status ;;
	*) usage ;;
esac
