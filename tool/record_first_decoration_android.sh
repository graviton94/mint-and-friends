#!/usr/bin/env bash
set -euo pipefail
output="$PWD/android-first-decoration"
mkdir -p "$output/diagnostics"
adb shell cmd uimode night no || true
adb shell wm size 720x1280
adb shell wm density 320
adb shell settings put system accelerometer_rotation 0
adb shell settings put system user_rotation 0
# Prevent any login, metrics, ads or remote-config request from reaching production.
adb shell svc wifi disable
adb shell svc data disable
adb shell cmd connectivity airplane-mode enable
adb logcat -c
rec_pid=''
phase='start'
cleanup() {
  if [[ -n "$rec_pid" ]]; then
    # Signal Android screenrecord, not adb, to flush the MP4 index.
    adb shell pkill -INT screenrecord 2>/dev/null || true
    wait "$rec_pid" || true
  fi
  adb logcat -d -b crash > "$output/diagnostics/crash.txt" 2>/dev/null || true
  adb exec-out screencap -p > "$output/diagnostics/screen.png" 2>/dev/null || true
  printf '%s\n' "$phase" > "$output/diagnostics/phase.txt"
}
trap cleanup EXIT
flutter test integration_test/android_first_decoration_test.dart -d emulator-5554 \
  --no-pub --reporter expanded > >(tee "$output/diagnostics/flutter.txt") 2>&1 &
test_pid=$!
ready=false
for i in $(seq 1 540); do
  if grep -q MINT_EDITOR_CAPTURE_READY "$output/diagnostics/flutter.txt" 2>/dev/null; then
    ready=true; break
  fi
  kill -0 "$test_pid" 2>/dev/null || break
  sleep 1
done
if [[ "$ready" != true ]]; then
  phase='never reached tutorial capture checkpoint'
  kill "$test_pid" 2>/dev/null || true
  exit 1
fi
phase='recording'
adb shell screenrecord --size 720x1280 --bit-rate 8000000 --time-limit 65 /sdcard/mint-editor.mp4 > "$output/diagnostics/screenrecord.txt" 2>&1 &
rec_pid=$!
wait "$test_pid"
adb shell pkill -INT screenrecord 2>/dev/null || true
wait "$rec_pid" || true
rec_pid=''
for mark in MERGE REQUEST DECOR; do
  grep -q "MINT_EDITOR_${mark}_OK" "$output/diagnostics/flutter.txt"
done
adb pull /sdcard/mint-editor.mp4 "$RUNNER_TEMP/mint-editor-source.mp4"
ffprobe -v error -select_streams v:0 -show_entries stream=width,height,codec_name \
  -show_entries format=duration -of json "$RUNNER_TEMP/mint-editor-source.mp4" > "$output/diagnostics/probe.json"
python3 - "$output/diagnostics/probe.json" <<'PY'
import json,sys
p=json.load(open(sys.argv[1]))
assert [p['streams'][0][k] for k in ('width','height','codec_name')] == [720,1280,'h264']
assert 8 <= float(p['format']['duration']) < 65
PY
ffmpeg -nostdin -v error -xerror -i "$RUNNER_TEMP/mint-editor-source.mp4" -f null -
mkdir -p "$output/verified"
ffmpeg -nostdin -v error -i "$RUNNER_TEMP/mint-editor-source.mp4" -map 0:v:0 -c copy \
  -movflags +faststart "$output/verified/Mint-Friends-Android-First-Decoration.mp4"
phase='complete: Android screen recording and all three checkpoints'
