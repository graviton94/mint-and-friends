#!/usr/bin/env bash
# 에뮬레이터 준비: 인터넷 끔(운영 서버 · 분석 · 광고에 아무것도 안 감) · 세로 9:16 · 한국 시각 · 시험 저장 넣기
# setup.sh app.apk 저장.json|- "MMDDhhmmYYYY.ss" 언어
set -u; APK=$1 SAVE=$2 WHEN=$3 L=$4; PKG=io.github.graviton94.mintandfriends
adb root >/dev/null; sleep 3; adb wait-for-device
adb shell svc wifi disable; adb shell svc data disable; adb shell cmd connectivity airplane-mode enable
adb shell wm size "$SIZE"; adb shell wm density "$DENS"
adb shell settings put system accelerometer_rotation 0; adb shell settings put system user_rotation 0
adb shell settings put system screen_off_timeout 2147483647; adb shell svc power stayon true
adb shell settings put global hide_error_dialogs 1; adb shell settings put global package_verifier_enable 0
adb shell settings put global policy_control "immersive.full=*"; adb shell settings put secure immersive_mode_confirmations confirmed
adb shell settings put global auto_time 0; adb shell cmd alarm set-timezone Asia/Seoul; adb shell "date $WHEN"; adb shell date
adb shell settings put global sysui_demo_allowed 1
D="adb shell am broadcast -a com.android.systemui.demo -e command"
$D enter >/dev/null; $D clock -e hhmm "${WHEN:4:4}" >/dev/null; $D notifications -e visible false >/dev/null; $D battery -e level 100 -e plugged false >/dev/null; $D network -e wifi show -e level 4 -e airplane hide >/dev/null
# 움직이는 화면에서도 글자 자리를 읽는 눈과 손
B=$(mktemp -d); J=$(ls -d "$ANDROID_HOME"/platforms/android-3[4-9]/android.jar | tail -1); T=$(ls -d "$ANDROID_HOME"/build-tools/3[4-9]* | tail -1)
javac -encoding UTF-8 -nowarn -source 8 -target 8 -cp "$J" -d "$B" "$(dirname "$0")/Eye.java" && "$T/d8" --release --min-api 30 --lib "$J" --output "$B/eye.jar" "$B"/Eye*.class
adb push "$B/eye.jar" /data/local/tmp/eye.jar >/dev/null
adb shell "CLASSPATH=/data/local/tmp/eye.jar nohup app_process / Eye > /data/local/tmp/eye.log 2>&1 &" & sleep 4
adb shell cat /data/local/tmp/eye.log
adb install -r -g "$APK" || exit 1
adb shell cmd locale set-app-locales $PKG --user 0 --locales "$L" || true
if [ "$SAVE" != "-" ]; then
  python3 - "$SAVE" > /tmp/prefs.xml <<'P'
import sys
from xml.sax.saxutils import escape
s = open(sys.argv[1]).read()
print("<?xml version='1.0' encoding='utf-8' standalone='yes' ?>\n<map>\n    <string name=\"flutter.save_v3\">%s</string>\n    <long name=\"flutter.tutorial_v1\" value=\"99\" />\n</map>" % escape(s, {'"': '&quot;'}))
P
  P=/data/data/$PKG; U=$(adb shell stat -c %u $P | tr -d '\r')
  adb push /tmp/prefs.xml /data/local/tmp/p.xml >/dev/null
  adb shell "mkdir -p $P/shared_prefs && cp /data/local/tmp/p.xml $P/shared_prefs/FlutterSharedPreferences.xml && chown -R $U:$U $P/shared_prefs && chmod 771 $P/shared_prefs && chmod 660 $P/shared_prefs/*.xml && restorecon -R $P"
fi
adb shell dumpsys package $PKG | grep -E "versionName|versionCode" | head -2
