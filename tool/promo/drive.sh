#!/usr/bin/env bash
# 홍보 영상용: 에뮬레이터에서 실제 릴리스 APK 를 adb 입력만으로 조작한다 (앱 코드 · 테스트 하네스 없음).
# PLAN (한 줄에 하나): w 초 | t x y | d x1 y1 x2 y2 ms | s 이름 | rec | stop
# 사용: tool/promo/drive.sh <apk> <패키지>
set -u
APK="$1"; PKG="$2"; OUT="$PWD/promo-out"
mkdir -p "$OUT/frames" "$OUT/shots"
# 녹화 화면: 세로 1080x1920, 회전 고정, 밝은 테마
adb shell wm size 1080x1920
adb shell wm density 440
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
adb install -r "$APK" || exit 1
adb shell pm grant "$PKG" android.permission.POST_NOTIFICATIONS || true
adb logcat -c
# 위치 찾기용 화면 (1.5초마다, 작게)
(
  n=0
  while [ ! -f "$OUT/.done" ]; do
    adb exec-out screencap -p > "$OUT/frames/f$(printf %03d $n).png" 2>/dev/null
    n=$((n + 1)); sleep 1.2
  done
) &
SHOOTER=$!
T0=$(date +%s.%N)
log() { printf '%6.1f %s\n' "$(echo "$(date +%s.%N) - $T0" | bc)" "$*" | tee -a "$OUT/steps.txt"; }
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null
log launch
while IFS= read -r line; do
  set -- $line
  [ $# -eq 0 ] && continue
  case "$1" in
    w) sleep "$2" ;;
    t) adb shell input tap "$2" "$3" ;;
    d) adb shell input swipe "$2" "$3" "$4" "$5" "$6" ;;
    s) adb exec-out screencap -p > "$OUT/shots/$2.png" ;;
    rec)
      adb shell touch /sdcard/rec.on
      adb shell 'i=0; while [ -f /sdcard/rec.on ]; do screenrecord --size 1080x1920 --bit-rate 12000000 --time-limit 170 /sdcard/rec$i.mp4; i=$((i+1)); done' &
      REC=$! ;;
    stop)
      adb shell rm -f /sdcard/rec.on
      adb shell pkill -INT screenrecord || true
      wait "${REC:-}" 2>/dev/null || true ;;
    *) ;;
  esac
  log "$line"
done <<< "$PLAN"
touch "$OUT/.done"; wait "$SHOOTER" 2>/dev/null
adb shell rm -f /sdcard/rec.on; adb shell pkill -INT screenrecord 2>/dev/null || true; sleep 2
for f in $(adb shell ls /sdcard/ | tr -d '\r' | grep '^rec[0-9]*\.mp4$'); do adb pull "/sdcard/$f" "$OUT/$f"; done
# 찾기용 화면은 작게 (아티팩트 크기)
for f in "$OUT"/frames/*.png; do [ -s "$f" ] && ffmpeg -nostdin -v error -y -i "$f" -vf scale=360:-1 "${f%.png}.jpg" && rm "$f"; done
adb logcat -d | grep -E "flutter|AndroidRuntime" | tail -300 > "$OUT/logcat.txt" || true
ls -la "$OUT"
