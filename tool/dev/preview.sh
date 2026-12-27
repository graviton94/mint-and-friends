#!/usr/bin/env bash
# 지금 코드로 웹 미리보기를 만들어 http://localhost:8863 에 띄운다 (약 2분).
set -eu; . "$(dirname "$0")/env.sh"
PROMO_PORT="${P:-8863}" bash "$R/tool/promo/sync_preview.sh" "$T/app" > "$T/preview.log" 2>&1 || { tail -30 "$T/preview.log"; exit 1; }
echo "미리보기 :${P:-8863} $(date +%T)"
