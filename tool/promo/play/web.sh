#!/usr/bin/env bash
# web.sh 작업폴더 버전 빌드번호 : 지금 코드의 진짜 앱(lib/main.dart)을 웹으로 만든다 (녹화용 사본. 게임 코드는 그대로)
set -eu; D=$1 R="$(cd "$(dirname "$0")/../../.." && pwd)"; mkdir -p "$D"; rm -rf "${D:?}/lib" "$D/assets" "$D/web"
cp -r "$R/lib" "$R/assets" "$D/"; cp -r "$R/tool/promo/preview/web" "$D/web"; cp "$R/pubspec.yaml" "$R/pubspec.lock" "$R/analysis_options.yaml" "$D/"
# 사본에서만: 인터넷이 없으니 서버 시각 맞추기를 건너뛴다
sed -i 's/^  static Future<bool> sync() async {/&\n    return false;/' "$D/lib/services/time_guard.dart"
cd "$D"; flutter pub get >/dev/null; flutter build web -t lib/main.dart --no-web-resources-cdn
echo "{\"app_name\":\"mint_and_friends\",\"version\":\"$2\",\"build_number\":\"$3\",\"package_name\":\"mint_and_friends\"}" > build/web/version.json
