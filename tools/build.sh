#!/usr/bin/env bash
# Rustbound build helper. Everything is user-space; no root needed.
#   ./tools/build.sh check   import + boot headless (catches script/scene errors)
#   ./tools/build.sh apk     export debug APK -> build/rustbound-debug.apk
#   ./tools/build.sh art     regenerate all procedural art
#   ./tools/build.sh run     run the game in a window (desktop testing)
#   ./tools/build.sh install push APK to a connected device via adb
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-$HOME/.local/bin/godot}"
export JAVA_HOME="${JAVA_HOME:-$HOME/.local/opt/jdk17}"
export ANDROID_HOME="${ANDROID_HOME:-$HOME/Android/Sdk}"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
ADB="$ANDROID_HOME/platform-tools/adb"
APK="$ROOT/build/rustbound-debug.apk"

case "${1:-check}" in
  check)
    echo "== import =="
    "$GODOT" --headless --path "$ROOT" --import 2>&1 | grep -v -E '^\s*$|reimport \|' || true
    echo "== boot 30 frames =="
    out="$("$GODOT" --headless --path "$ROOT" --quit-after 30 2>&1)"
    echo "$out" | grep -v -E '^Godot Engine|^\s*$' || true
    if echo "$out" | grep -q -E 'SCRIPT ERROR|ERROR:|Parse Error'; then
      echo "FAIL: errors on boot"; exit 1
    fi
    echo "OK: boots clean"
    ;;
  apk)
    mkdir -p "$ROOT/build"
    "$GODOT" --headless --path "$ROOT" --export-debug "Android" "$APK" 2>&1 | grep -v -E '^\s*$' || true
    test -f "$APK" || { echo "FAIL: no APK produced"; exit 1; }
    ls -lh "$APK"
    "$ANDROID_HOME/build-tools/36.1.0/apksigner" verify --print-certs "$APK" | head -4
    "$ANDROID_HOME/build-tools/36.1.0/aapt2" dump badging "$APK" | grep -E "^package:|^application-label:|^sdkVersion|^targetSdkVersion|^native-code" || true
    ;;
  art)
    (cd "$ROOT/tools" && python3 gen_icon.py)
    ;;
  run)
    "$GODOT" --path "$ROOT"
    ;;
  install)
    "$ADB" install -r "$APK"
    ;;
  *)
    echo "usage: $0 {check|apk|art|run|install}"; exit 2
    ;;
esac
