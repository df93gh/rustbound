#!/usr/bin/env bash
# Rustbound build helper. Everything is user-space; no root needed.
#   ./tools/build.sh check    import + boot headless (catches script/scene errors)
#   ./tools/build.sh apk      export debug APK -> build/rustbound-debug.apk
#   ./tools/build.sh art      regenerate all procedural art
#   ./tools/build.sh run      run the game in a desktop window
#   ./tools/build.sh emulator boot the Android emulator headless and wait for it
#   ./tools/build.sh deploy   apk + install on emulator/device + launch
#   ./tools/build.sh shot [name]  screenshot device -> build/shots/<name>.png
#   ./tools/build.sh view     live mirror window of the emulator (scrcpy)
#   ./tools/build.sh install  push APK to a connected device via adb
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-$HOME/.local/bin/godot}"
export JAVA_HOME="${JAVA_HOME:-$HOME/.local/opt/jdk17}"
export ANDROID_HOME="${ANDROID_HOME:-$HOME/Android/Sdk}"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
ADB="$ANDROID_HOME/platform-tools/adb"
APK="$ROOT/build/rustbound-debug.apk"
PKG="com.rustbound.game"
ACTIVITY="$PKG/com.godot.game.GodotAppLauncher"
AVD="${AVD:-rustbound}"

case "${1:-check}" in
  check)
    echo "== import =="
    "$GODOT" --headless --path "$ROOT" --import 2>&1 | grep -E 'ERROR|WARNING|failed' || true
    echo "== boot 30 frames =="
    out="$("$GODOT" --headless --path "$ROOT" --quit-after 30 2>&1)"
    echo "$out" | grep -v -E '^Godot Engine|^\s*$|cannot connect to daemon' || true
    if echo "$out" | grep -q -E 'SCRIPT ERROR|ERROR:|Parse Error'; then
      echo "FAIL: errors on boot"; exit 1
    fi
    echo "OK: boots clean"
    ;;
  apk)
    mkdir -p "$ROOT/build"
    "$GODOT" --headless --path "$ROOT" --export-debug "Android" "$APK" 2>&1 | grep -E 'ERROR|error|FAILED|Signing' || true
    test -f "$APK" || { echo "FAIL: no APK produced"; exit 1; }
    ls -lh "$APK"
    "$ANDROID_HOME/build-tools/36.1.0/apksigner" verify --print-certs "$APK" | head -2
    "$ANDROID_HOME/build-tools/36.1.0/aapt2" dump badging "$APK" 2>/dev/null | grep -E "^package:|^application-label:|^targetSdkVersion|^native-code" || true
    ;;
  art)
    (cd "$ROOT/tools" && for g in gen_*.py; do python3 "$g"; done)
    ;;
  run)
    "$GODOT" --path "$ROOT"
    ;;
  smoke)
    # Headless gameplay smoke test (no display, no device): real main scene,
    # simulated sticks, damage, respawn, pause, teardown, restart.
    "$GODOT" --headless --path "$ROOT" -s res://tools/smoke_test.gd 2>&1 | grep -v -E '^Godot Engine|^\s*$|cannot connect to daemon'
    ;;
  emulator)
    if "$ADB" devices | grep -q 'emulator-.*device'; then
      echo "emulator already running"; exit 0
    fi
    # Headless emulator cannot get a GL display, so -gpu host fails with
    # "Failed to get EGL display"; swiftshader_indirect is the working mode.
    # AVD is 720x1600@320 (software GL is fill-rate bound; smaller = faster).
    nohup "$ANDROID_HOME/emulator/emulator" -avd "$AVD" -no-window -no-audio -no-boot-anim \
      -gpu swiftshader_indirect -no-snapshot -memory 3072 -cores 4 \
      > "$ROOT/build/emulator.log" 2>&1 &
    "$ADB" wait-for-device
    for i in $(seq 1 60); do
      [ "$("$ADB" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ] && { echo "emulator booted"; exit 0; }
      sleep 5
    done
    echo "FAIL: emulator did not boot"; exit 1
    ;;
  deploy)
    "$0" apk
    "$ADB" install -r "$APK" | tail -1
    # Suppress Android's fullscreen "Got it" hint dialog so it never covers the game.
    "$ADB" shell settings put secure immersive_mode_confirmations confirmed || true
    "$ADB" shell am force-stop "$PKG" || true
    "$ADB" shell am start -n "$ACTIVITY" | tail -1
    sleep "${WAIT:-6}"
    echo "deployed; use: $0 shot <name> | $0 view"
    ;;
  shot)
    mkdir -p "$ROOT/build/shots"
    name="${2:-shot}"
    "$ADB" exec-out screencap -p > "$ROOT/build/shots/$name.png"
    echo "$ROOT/build/shots/$name.png"
    ;;
  view)
    # Live mirror window on the desktop (scrcpy); mouse = touch, scroll = swipe-ish keys.
    exec scrcpy -s "${2:-emulator-5554}" --window-title="Rustbound (emulator)" --max-size=1280
    ;;
  install)
    "$ADB" install -r "$APK"
    ;;
  *)
    echo "usage: $0 {check|apk|art|run|emulator|deploy|shot|view|install}"; exit 2
    ;;
esac
