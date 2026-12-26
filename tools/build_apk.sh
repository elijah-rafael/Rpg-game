#!/bin/sh
# Builds the signed release APK.
#   KEYSTORE=/path/to.jks KEYPASS_FILE=/path/keystore-password.txt tools/build_apk.sh
# Needs Godot 4.6.3 with export templates, a JDK, and an Android SDK folder with
# build-tools (apksigner). Set both paths in Godot's editor settings.
# Raise version/code in export_presets.cfg for every build you hand out.
set -e
cd "$(dirname "$0")/.."
# the home screen shows the first of these and the phone shows the second
SHOWN="$(sed -n 's/^config\/version="\(.*\)"$/\1/p' project.godot)"
NAMED="$(sed -n 's/^version\/name="\(.*\)"$/\1/p' export_presets.cfg)"
if [ -z "$SHOWN" ] || [ "$SHOWN" != "$NAMED" ]; then
	echo "ERROR: project.godot says version $SHOWN and export_presets.cfg says $NAMED" >&2
	exit 1
fi
mkdir -p build
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KEYSTORE"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="$(sed -n 's/^alias=//p' "$KEYPASS_FILE")"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$(sed -n 's/^password=//p' "$KEYPASS_FILE")"
godot --headless --path . --export-release Android build/dangling-pointer.apk
