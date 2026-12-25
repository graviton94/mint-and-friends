#!/usr/bin/env bash
# 홍보 영상용 미리보기 앱을 지금 코드로 다시 만든다 (옛 사본으로 찍지 않게 매번 실행).
# 사용: tool/promo/sync_preview.sh <작업 폴더>   → <작업 폴더>/build/web 를 8766 에 띄운다 (다른 포트: PROMO_PORT=8845, record.js 는 PROMO_BASE)
set -eu
P="${PROMO_PORT:-8766}"
D="${1:?작업 폴더}"; R="$(cd "$(dirname "$0")/../.." && pwd)"
mkdir -p "$D"
rm -rf "${D:?}/lib" "${D:?}/assets"
cp -r "$R/lib" "$R/assets" "$D/"
rm -rf "${D:?}/web"; cp -r "$R/tool/promo/preview/web" "$D/web"
cp "$R/pubspec.yaml" "$R/pubspec.lock" "$R/analysis_options.yaml" "$D/"
cp "$R/tool/promo/preview/"*.dart "$D/lib/"
cd "$D"
flutter pub get >/dev/null
flutter build web -t lib/main_preview.dart --no-web-resources-cdn
pkill -f "^python3 -m http.server $P" || true
(cd build/web && setsid nohup python3 -m http.server "$P" </dev/null >/dev/null 2>&1 &)
echo "preview on :$P"
