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
# 사본에서만: 할 말이 없는 친구는 말풍선을 띄우지 않는다 (press_scenes.dart 가 친구를 자리에 세울 때).
sed -i "s/if (wk.speechLeft <= 0) continue;/if (wk.speechLeft <= 0 || wk.say.isEmpty) continue;/" "$D/lib/ui/garden/garden_scene.dart"
# 사본에서만: 가만히 둘 때 나오는 손가락 안내가 촬영 화면을 가리지 않게 한다 (s=press 와 site= 화면만).
sed -i "s/^  void _idleHint() {/  void _idleHint() {\n    if (Uri.base.queryParameters['s'] == 'press' || Uri.base.queryParameters['site'] != null) return;/" "$D/lib/ui/home_screen.dart"
# 사본에서만: ?seed=N 이면 친구들이 걷는 자리가 매번 같다 (언어마다 같은 구도로 찍기). 게임 코드는 그대로 둔다.
sed -i "s/= Random();/= Random(int.tryParse(Uri.base.queryParameters['seed'] ?? ''));/" "$D/lib/ui/garden/garden_scene.dart"
cd "$D"
flutter pub get >/dev/null
flutter build web -t lib/main_preview.dart --no-web-resources-cdn
pkill -f "^python3 -m http.server $P" || true
(cd build/web && setsid nohup python3 -m http.server "$P" </dev/null >/dev/null 2>&1 &)
echo "preview on :$P"
