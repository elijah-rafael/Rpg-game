#!/bin/sh
# Builds the signed release APK.
#   KEYSTORE=/path/to.jks KEYPASS_FILE=/path/keystore-password.txt tools/build_apk.sh
# Needs Godot 4.6.3 with export templates, a JDK, and an Android SDK folder with
# build-tools (apksigner). Set both paths in Godot's editor settings.
# Raise version/code in export_presets.cfg for every build you hand out.
set -e
cd "$(dirname "$0")/.."
mkdir -p build
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KEYSTORE"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="$(sed -n 's/^alias=//p' "$KEYPASS_FILE")"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$(sed -n 's/^password=//p' "$KEYPASS_FILE")"
godot --headless --path . --export-release Android build/dangling-pointer-demo.apk
