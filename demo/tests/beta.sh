#!/bin/bash
# Many beta testers, several at a time: tests/beta.sh FROM TO OUT_DIR [JOBS]
# Each gets their own save folder, screen shape, frame rate and personality. Then a summary of what they ran into.
cd "$(dirname "$0")/.." || exit 1
from=$1 to=$2 out=$3 jobs=${4:-4}
mkdir -p "$out"
one() {
	shapes=(720x1600 720x1280 1080x2400 960x1280 720x1520)
	rates=(30 24 30 20 30 24 60 30 20)
	d=$(mktemp -d); s=$SECONDS
	XDG_DATA_HOME=$d timeout 900 stdbuf -oL godot --headless --fixed-fps "${rates[$(($1 % 9))]}" --path . res://tests/beta.tscn -- "$1" "${shapes[$(($1 % 5))]}" >"$2/$1.log" 2>&1
	[ $? = 124 ] && echo "STUCK: ran out of real time" >>"$2/$1.log"
	echo "wall $((SECONDS - s))s" >>"$2/$1.log"; rm -rf "$d"
}
export -f one
seq "$from" "$to" | xargs -P "$jobs" -I{} bash -c 'one {} '"$out"
echo "runs $(ls "$out"/*.log | wc -l)  finished $(grep -l '^FINISHED' "$out"/*.log | wc -l)  stuck $(grep -l '^STUCK' "$out"/*.log | wc -l)"
grep -hoE '^BUG [A-Z]+: .*   \[|SCRIPT ERROR: .*|^ERROR: .*' "$out"/*.log | grep -vE 'in use at exit|leaked at exit' | sed 's/   \[$//' | sort | uniq -c | sort -rn | head -60
