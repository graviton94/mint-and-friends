출처: 지금 코드로 미리보기 앱 새 빌드, 저장소 9c49f67a416b0db9fe371b9a2ebe6870e186d964 (미리보기만 사용).

1. 저장소 루트에서 `tool/promo/sync_preview.sh <작업폴더>/app`.
2. `PROMO_PAR=1 node tool/promo/record.js docs/store/videos/<3편 폴더>/record.json ko <작업폴더>/rec` (실제 432×768 CSS 좌표, 2초 프리롤 포함).
3. 작업폴더에서 `MINT_PROMO_AUDIO=<저장소 절대경로>/assets/audio bash <저장소 절대경로>/docs/store/videos/<3편 폴더>/compose.sh rec/ko/merge final`.
4. 실제 동작 결과와 무음 시트 재확인. 스토어·서버·사용자 데이터는 건드리지 않음.
