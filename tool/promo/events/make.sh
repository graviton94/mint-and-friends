#!/usr/bin/env bash
# 이벤트 이야기 영상 (열두 달, 한국어, 864×1536): tool/promo/events/make.sh onsen cocoa …   → $MINT_TMP/events/<달>.mp4
# 진짜 게임 화면을 녹화해서 제목 카드 · 소리와 합친다. 먼저 tool/dev/preview.sh 로 미리보기를 띄운다. 한 달에 3~4분.
set -eu; H="$(cd "$(dirname "$0")" && pwd)"; . "$H/../../dev/env.sh"; O="$T/events"; mkdir -p "$O"
for ev in "$@"; do
  case $ev in rain|leafy|rainbow) m=make_amj.py ;; *) m=make.py ;; esac
  PROMO_BASE="${PROMO_BASE:-http://localhost:8863}" PROMO_PAR=4 PROMO_DPR=2 node "$H/../record.js" "$H/ep.json" ko "$O" ${ev}0 ${ev}1a ${ev}1 ${ev}2
  python3 "$H/$m" "$ev"
  for a in 0 1a 1 2; do rm -r "${O:?}/ko/$ev$a"; done   # 녹화한 낱장은 크다
done
