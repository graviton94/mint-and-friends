#!/usr/bin/env bash
# 홍보 영상용: 에뮬레이터에서 실제 릴리스 APK 를 adb 입력만으로 조작한다 (앱 코드 · 테스트 하네스 없음).
# PLAN (한 줄에 하나): w 초 | t x y | k 키코드 | u 글자 | clear | d x1 y1 x2 y2 ms | s 이름 | rec | stop
# 사용: tool/promo/drive.sh <apk> <패키지>
set -u
APK="$1"; PKG="$2"; OUT="$PWD/promo-out"
mkdir -p "$OUT/frames" "$OUT/shots"
# 녹화 화면: 세로 1080x1920, 회전 고정, 밝은 테마
# 화면 크기는 SIZE/DENS 로 바꿀 수 있다 (720x1280 · 293 이면 dp 배치는 1080x1920 · 440 과 같다)
SIZE="${SIZE:-1080x1920}"; DENS="${DENS:-440}"
adb shell wm size "$SIZE"
adb shell wm density "$DENS"
adb shell settings put system accelerometer_rotation 0
adb shell settings put system user_rotation 0
adb shell cmd uimode night no || true
# 운영 서버에 새 계정 · 분석 · 광고 요청이 가지 않게 오프라인 (새 게스트는 기기 안에만)
adb shell svc wifi disable || true
adb shell svc data disable || true
adb shell cmd connectivity airplane-mode enable || true
# 상태 표시줄: 데모 모드 (알림 아이콘 · 배터리 경고 없음)
adb shell settings put global sysui_demo_allowed 1
adb shell am broadcast -a com.android.systemui.demo -e command enter >/dev/null
adb shell am broadcast -a com.android.systemui.demo -e command clock -e hhmm 0930 >/dev/null
adb shell am broadcast -a com.android.systemui.demo -e command notifications -e visible false >/dev/null
adb shell am broadcast -a com.android.systemui.demo -e command battery -e level 100 -e plugged false >/dev/null
# 에뮬레이터 시스템 오류 창(런처 응답 없음 등)이 화면을 가리지 않게
adb shell settings put global hide_error_dialogs 1 || true
adb shell settings put global anr_show_background 0 || true
sleep 15
anr() {
  command adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 </dev/null
  local xml; xml=$(command adb shell cat /sdcard/ui.xml </dev/null 2>/dev/null)
  if echo "$xml" | grep -q "isn't responding"; then
    local b; b=$(echo "$xml" | grep -o 'text="Wait"[^>]*bounds="\[[0-9]*,[0-9]*\]\[[0-9]*,[0-9]*\]"' | grep -o '\[[0-9]*,[0-9]*\]\[[0-9]*,[0-9]*\]' | head -1)
    if [ -n "$b" ]; then
      local n; n=$(echo "$b" | grep -o '[0-9]*')
      set -- $n
      command adb shell input tap $(( ($1 + $3) / 2 )) $(( ($2 + $4) / 2 )) </dev/null
      echo "anr dismissed"
    fi
  fi
}
# 화면 글자(접근성 트리)로 버튼 찾기: 찾으면 가운데를 탭하고 0, 없으면 1
tapText() {
  command adb shell uiautomator dump /sdcard/ui.xml >/dev/null 2>&1 </dev/null
  local xml; xml=$(command adb shell cat /sdcard/ui.xml </dev/null 2>/dev/null | sed 's/<node/\n<node/g')
  local want b
  for want in "$@"; do
    b=$(echo "$xml" | grep -E "(text|content-desc)=\"$want\"" | grep -o 'bounds="\[[0-9]*,[0-9]*\]\[[0-9]*,[0-9]*\]"' | head -1 | grep -o '[0-9]*')
    if [ -n "$b" ]; then
      set -- $b
      command adb shell input tap $(( ($1 + $3) / 2 )) $(( ($2 + $4) / 2 )) </dev/null
      echo "tapped $want"
      return 0
    fi
  done
  echo "$xml" | grep -oE '(text|content-desc)="[^"]+"' | head -20 | tr '\n' ' '; echo
  return 1
}
anr
adb install -r "$APK" || exit 1
adb shell pm grant "$PKG" android.permission.POST_NOTIFICATIONS || true
adb logcat -c
# 위치 찾기용 화면 (1.5초마다, 작게)
(
  n=0
  while [ ! -f "$OUT/.done" ]; do
    timeout 10 adb exec-out screencap -p > "$OUT/frames/f$(printf %03d $n).png" 2>/dev/null </dev/null
    n=$((n + 1)); sleep 1.2
  done
) &
SHOOTER=$!
T0=$(date +%s.%N)
log() { printf '%6.1f %s\n' "$(echo "$(date +%s.%N) - $T0" | bc)" "$*" | tee -a "$OUT/steps.txt"; }
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null
log launch
# adb 가 표준 입력을 먹어 PLAN 나머지가 사라지지 않게 adb 는 모두 </dev/null
adb() { command adb "$@" </dev/null; }
while IFS= read -r line; do
  set -- $line
  [ $# -eq 0 ] && continue
  case "$1" in
    w) sleep "$2" ;;
    t) adb shell input tap "$2" "$3" ;;
    d) adb shell input swipe "$2" "$3" "$4" "$5" "$6" ;;
    k) adb shell input keyevent "$2" ;;
    u) shift; tapText "$*" || echo "not found: $*" ;;
    # 안내 창을 더 없을 때까지 닫는다 (최대 8개)
    clear) for _ in 1 2 3 4 5 6 7 8; do tapText "Got it" "Let's go!" "Let's find them!" "OK" || break; sleep 1.5; done ;;
    s) adb exec-out screencap -p > "$OUT/shots/$2.png" ;;
    a) anr ;;
    rec)
      adb shell touch /sdcard/rec.on
      command adb shell 'i=0; while [ -f /sdcard/rec.on ]; do screenrecord --size '"$SIZE"' --bit-rate 8000000 --time-limit 170 /sdcard/rec$i.mp4; i=$((i+1)); done' </dev/null &
      REC=$! ;;
    stop)
      adb shell rm -f /sdcard/rec.on
      adb shell pkill -INT screenrecord || true
      # 녹화 셸이 안 끝나도 멈추지 않게: 최대 10초 기다리고 끊는다
      for _ in $(seq 1 20); do kill -0 "${REC:-0}" 2>/dev/null || break; sleep 0.5; done
      kill "${REC:-0}" 2>/dev/null || true ;;
    *) ;;
  esac
  log "$line"
done <<< "$PLAN"
log plan-done
touch "$OUT/.done"; sleep 3; kill "$SHOOTER" 2>/dev/null || true
adb shell rm -f /sdcard/rec.on; adb shell pkill -INT screenrecord 2>/dev/null || true; sleep 2
for f in $(timeout 20 adb shell ls /sdcard/ </dev/null | tr -d '\r' | grep '^rec[0-9]*\.mp4$'); do adb pull "/sdcard/$f" "$OUT/$f"; done
# 찾기용 화면은 작게 (아티팩트 크기)
for f in "$OUT"/frames/*.png; do [ -s "$f" ] && ffmpeg -nostdin -v error -y -i "$f" -vf scale=360:-1 -q:v 6 "${f%.png}.jpg" && rm "$f"; done
# 아티팩트를 못 받는 곳에서도 보게 실행 기록에 base64 로 남긴다
for f in "$OUT"/frames/*.jpg "$OUT"/shots/*.png; do
  [ -s "$f" ] || continue
  echo "B64FILE $(basename "$f") $(base64 -w 0 "$f")"
done
if ls "$OUT"/rec*.mp4 >/dev/null 2>&1; then
  ls "$OUT"/rec*.mp4 | sort -V | sed "s/^/file '/; s/$/'/" > "$OUT/list.txt"
  ffmpeg -nostdin -v error -y -f concat -safe 0 -i "$OUT/list.txt" -c copy "$OUT/raw.mp4"
  ffprobe -v error -show_entries stream=width,height,codec_name -show_entries format=duration -of compact "$OUT/raw.mp4"
  # 로그로 옮길 사본: 같은 해상도, 용량만 줄임
  ffmpeg -nostdin -v error -y -i "$OUT/raw.mp4" -c:v libx264 -preset fast -crf 24 -pix_fmt yuv420p -an -movflags +faststart "$OUT/log.mp4"
  ls -la "$OUT/log.mp4"
  base64 -w 76 "$OUT/log.mp4" | sed 's/^/B64VID /'
fi
adb logcat -d | grep -E "flutter|AndroidRuntime" | tail -300 > "$OUT/logcat.txt" || true
ls -la "$OUT"
