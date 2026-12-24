#!/usr/bin/env bash
# 사진관 시험 빌드(tool/probe/photo_probe.dart)를 설치 · 실행하고, 사진이 갤러리에 정말 남았는지 본다.
# 쓰는 법: photo_probe.sh <apk> <패키지> <API 단계>
set -u
APK="$1"; PKG="$2"; API="$3"
mkdir -p probe
adb install -r "$APK" || exit 1
adb logcat -c
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null
for i in $(seq 1 90); do
  adb logcat -d -s flutter:I > probe/flutter.txt
  if [ "$i" -gt 3 ] && grep -q "PHOTOPROBE shoot=" probe/flutter.txt && [ ! -s probe/window.png ]; then
    sleep 3; adb exec-out screencap -p > probe/window.png
  fi
  grep -q "PHOTOPROBE saved=" probe/flutter.txt && break
  sleep 1
done
adb exec-out screencap -p > probe/after.png
adb logcat -d > probe/logcat.txt
adb shell dumpsys activity activities | grep -E "ResumedActivity|topResumed" | head -3 > probe/top.txt
if [ "$API" -ge 29 ]; then COLS=_display_name:relative_path:_size:width:height:is_pending; else COLS=_display_name:_data:_size; fi
adb shell content query --uri content://media/external/images/media --projection $COLS > probe/media.txt 2>&1
adb pull /sdcard/Pictures/MintAndFriends probe/photos >/dev/null 2>&1 || true
R=FAIL
if [ "$API" -ge 29 ]; then
  # 저장됐다는 알림 · 갤러리 목록 · 온전한 1080×1350 PNG 셋 다
  F=$(ls probe/photos/*.png 2>/dev/null | head -1)
  grep -q "PHOTOPROBE saved=true" probe/flutter.txt && grep -q "Pictures/MintAndFriends" probe/media.txt &&
    grep -q "is_pending=0" probe/media.txt && [ -n "$F" ] && file "$F" | grep -q "PNG image data, 1080 x 1350" && R=PASS
else
  # 안드로이드 9 아래: 저장 대신 공유 창이 열린다
  grep -q "PHOTOPROBE saved=false" probe/flutter.txt && grep -qiE "Chooser|Resolver" probe/top.txt && R=PASS
fi
grep -qE "FATAL EXCEPTION|PHOTOPROBE error" probe/logcat.txt && R=FAIL
{
  echo "## Photo probe (Android API $API): $R"
  echo '```'
  grep -oE "PHOTOPROBE .*" probe/flutter.txt
  cat probe/media.txt probe/top.txt
  file probe/photos/*.png 2>/dev/null
  grep -E "FATAL EXCEPTION|photo not saved" -A6 probe/logcat.txt | head -30
  echo '```'
} | tee probe/summary.txt
[ "$R" = PASS ]
