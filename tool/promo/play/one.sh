#!/usr/bin/env bash
# one.sh app.apk 장면 출력폴더 : 준비 → 녹화 → 소리 합치기 → 정보 적기 (에뮬레이터가 켜진 뒤)
set -u; cd "$(dirname "$0")/../../.."; APK=$1 SCENE=$2 OUT=$3; D=tool/promo/play; mkdir -p "$OUT"
SAVE=$(node -p "(require('./$D/scenes')['$SCENE']||{}).save||'-'"); [ "$SAVE" = "-" ] || SAVE="$D/saves/$SAVE.json"
WHEN=$(node -p "(require('./$D/scenes')['$SCENE']||{}).when||'010309302027.00'")
bash $D/setup.sh "$APK" "$SAVE" "$WHEN" ko-KR 2>&1 | tee "$OUT/setup.txt"
adb logcat -c; sleep 5
node $D/run.js "$SCENE" "$OUT"
adb logcat -d | grep -v uiautomator | grep -E "flutter|Flutter|AndroidRuntime|FATAL|MediaPlayer|AudioTrack|ExoPlayer" | tail -300 > "$OUT/logcat.txt"
{ echo "장면 $SCENE · 저장 $SAVE"; adb shell getprop ro.build.fingerprint; echo "Android $(adb shell getprop ro.build.version.release) · $(adb shell getprop ro.product.model)"; adb shell wm size; adb shell wm density; adb shell dumpsys package io.github.graviton94.mintandfriends | grep -E "versionName|versionCode" | head -2
  ffprobe -v error -show_entries stream=codec_name,width,height,nb_frames,avg_frame_rate -show_entries format=duration,size,bit_rate -of default=nw=1 "$OUT/raw.mp4"; } | tee "$OUT/info.txt"
# 소리를 녹화 시작 시각에 맞춰 붙인 사본 (그림은 원본 그대로 복사). REC=sc 면 처음부터 한 파일이다
if [ "${REC:-sr}" = "sc" ]; then cp "$OUT/raw.mp4" "$OUT/play.mp4"
elif [ -s "$OUT/sound.m4a" ]; then
  S=$(python3 -c "print(max(0,(int(open('$OUT/t_video').read())-int(open('$OUT/t_sound').read()))/1000))")
  ffmpeg -nostdin -v error -y -i "$OUT/raw.mp4" -ss "$S" -i "$OUT/sound.m4a" -map 0:v -map 1:a -c copy -shortest -movflags +faststart "$OUT/play.mp4"
fi
ffmpeg -nostdin -hide_banner -i "$OUT/play.mp4" -vn -af volumedetect -f null - 2>&1 | grep -E "mean_volume|max_volume" | tee -a "$OUT/info.txt"
ls -la "$OUT"
