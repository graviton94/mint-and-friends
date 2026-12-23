#!/usr/bin/env bash
# 스토어 스샷 재료를 미리보기 앱에서 찍는다 (테스트 세이브만 씀, 실제 세이브 · 설정은 안 건드림).
# 먼저: tool/promo/sync_preview.sh <작업 폴더>   (지금 코드로 미리보기를 :8766 에 띄움)
# 사용: tool/promo/store/capture.sh <작업 폴더> [common] [언어...] [ev=<이벤트 id>]
#   common  : 언어와 상관없는 재료 (정원 9칸 · 계절 비교 · 친구 카드)
#   언어     : ko en ja es id vi 중 (기물 판 · 첫 만남 · 졸업 파티 · 이벤트 안내)
#   ev=cocoa : 이벤트 안내 화면만 그 이벤트로 다시 찍기 (매달 8번)
set -eu
D="${1:?작업 폴더}"; shift; H="$(cd "$(dirname "$0")" && pwd)"; P=8766
C="$D/cap"; mkdir -p "$C"
shot() { node "$H/shot.js" "$1" "$2" "$3" "$P" "$4"; }
EV=$(python3 -c "import json;print(json.load(open('$H/event.json'))['id'])")
LANGS=(); COMMON=0
for a in "$@"; do case "$a" in common) COMMON=1;; ev=*) EV="${a#ev=}";; *) LANGS+=("$a");; esac; done
if [ $COMMON = 1 ]; then
  for a in 0 1 2 3 4 5 6; do shot "$C/g$a.png" "s=main&site=g&gv=$a" '[["wait",11500]]' 2 & done; wait
  shot "$C/c_sum.png" "s=main&site=g&gv=4&season=summer&sky=day" '[["wait",11500]]' 2 &
  shot "$C/c_aut.png" "s=main&site=g&gv=6&season=autumn&sky=evening" '[["wait",11500]]' 2 &
  shot "$C/c_win.png" "s=main&site=g&gv=3&season=winter&sky=night" '[["wait",11500]]' 2 & wait
  i=0  # 3번 효과(시간)는 '+4분'처럼 글자가 찍혀 언어 공통으로 못 쓴다
  for c in bori:winter:snow_village:3 kwak:summer:seaside:2 nabi:pajama:starry_hill:2 dubu:autumn:orchard:1 kongtteok:chef:greenhouse:3 dotori:picnic:yard:2 danpung:ocean:pond:1 porong:winter:snow_village:2 mochi:picnic:orchard:3; do
    IFS=: read -r f o b g <<< "$c"
    shot "$C/cd$i.png" "s=carddet&site=x&f=$f&o=$o&b=$b&g=$g&e=$((i == 3 ? 0 : i % 7))" '[["wait",10000]]' 3 &
    i=$((i + 1)); if [ $((i % 3)) = 0 ]; then wait; fi
  done; wait
fi
for l in "${LANGS[@]}"; do
  shot "$C/${l}_board.png" "l=$l&s=main&site=board" '[["wait",8000]]' 3 &
  shot "$C/${l}_meet.png" "l=$l&s=talk&k=meet:2" '[["wait",6000],["click",180,250],["wait",3500]]' 3 &
  shot "$C/${l}_party.png" "l=$l&s=party&site=x" '[["wait",7000]]' 2 &
  shot "$C/${l}_ev_$EV.png" "l=$l&s=main&ev=$EV&site=x" '[["wait",11500]]' 2 & wait
done
echo "captured → $C"
