#!/bin/sh
# The test for a full phone: a 1 MB disk of its own. Needs root on Linux.   sh tests/playtest/full.sh
d=$(mktemp -d)
mount -t tmpfs -o size=1m tmpfs "$d" || exit 2
XDG_DATA_HOME="$d" godot --headless --path "$(dirname "$0")/../.." res://tests/playtest/full.tscn -- fill 2>&1 | grep -a "disk\|SCRIPT"
XDG_DATA_HOME="$d" godot --headless --path "$(dirname "$0")/../.." res://tests/playtest/full.tscn -- after 2>&1 | grep -a "^ok\|^FAIL\|SCRIPT"
umount "$d"; rmdir "$d"
