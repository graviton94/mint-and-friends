# 인수인계 (2026-12-27)

새로 맡는 세션이 처음 읽는 글. 규칙은 [CLAUDE.md](../CLAUDE.md), 결정의 이유는 [BIBLE.md](BIBLE.md) 11장.
일이 끝날 때마다 '지금 상태'와 '남은 일'을 고친다. 매출 · 유저 지표 · 개인정보는 여기 적지 않는다.

## 지금 상태
- 앱: **1.3.6 (1126)** — 정원마다 다른 배경음, 화단 가꾸기, 정원 등불, 광고 줄이기, 여행 비용 절반 (D-414 ~ D-417).
- 12-27 에 정식 · 비공개 테스트 두 트랙에 올렸다. 12-27 19:07 확인: 1.3.6 은 **심사 중**, 정식에 공개된 것은 1.3.5 (1125).
- 강제 업데이트 기준은 1122. 1123 이후로는 허락받은 적이 없다.
- 원격 설정: `trip_cost_hours=0.1`, `trip_coin_return=5` (12-27).
- 열린 정원은 7장까지. 8장(버섯 숲) ~ 12장은 앱에 들어 있고 원격으로 연다.
- 1 ~ 12월 이벤트의 이야기 · 정원 · 그림 · 배경음이 모두 앱에 있다. 1월 온천은 1월 1일에 저절로 시작한다.
- 아트 발주 110장은 모두 받았다.

## 자동화
전체 설명과 예약의 글 전문은 **[AUTOMATION.md](AUTOMATION.md)**.
- GitHub 이 돌리는 4개(환불 확인 · 최신 버전 값 · 이달의 스토어 그림 · 계절 배포)는 계정과 상관없이 계속 돈다.
- Claude 예약 6개는 12-27 에 새 계정의 개발 세션이 만들었다. 옛 계정의 7개는 같은 날 모두 껐으므로 두 번 울리지 않는다.
- 만든 예약의 글이 AUTOMATION.md 의 B 와 다르면 그쪽에 맞춘다 (특히 주간 지표의 도구와 읽기만 하는 조건).

날짜순: 매주 월 10:07 지표 보고 · 12-30 21:06 App Check · 12-31 10:00 저장소 비공개 알림 · 1-02 10:00 버섯 숲 초대장 · 1-15 10:00 버섯 숲 열기 · 1-30 11:10 스토어 그림.
예약이 없는 일: 9장 구름 정원은 2월 중순 준비가 목표이고, 레몬밤이 8월 이벤트에 나오므로 늦어도 8월 전에 연다.

## 새 계정에서 처음 할 준비
1. 새 Claude 계정에 GitHub 를 연결하고 Claude GitHub App 이 이 저장소에 설치돼 있는지 본다 (https://claude.ai/connect-github). 읽기 · 쓰기와 Actions 실행이 되어야 한다.
2. 세션을 열 때 이 저장소를 고른다. 환경은 기본값이면 된다: 제한된 네트워크 + 패키지 저장소 허용. 따로 넣은 주소 · 변수 · 비밀 값은 없다.
3. `tool/dev/setup.sh` (약 1분 20초). 매번 하기 번거로우면 환경의 설치 스크립트로 저장한다.
4. Play · Firebase · 광고 · 카카오 열쇠는 모두 GitHub Secrets 에 있다. 새 계정이나 대화에 붙여 넣을 것은 없다. 확인은 `secrets-check.yml`.

## 남은 일
1. 1.3.6 심사가 끝나 공개됐는지(`remote-latest.yml apply=false` 는 검사만), `latest_version_code` 가 1126 이 됐는지(12-27 저녁 1124), 오류가 늘지 않았는지 확인 (`play-check.yml`). 오류 지표는 이틀쯤 늦게 쌓여 1.3.6 것은 아직 없다.
2. 재단장 8회 이후의 목표: 사용자가 나중으로 미뤘다. 먼저 꺼내지 않는다.
3. 1.3.3 개발일지에 '부드러워진 화면 · 새 완성 순서' 줄을 더할지: 제안만 했고 답을 받지 못했다.
4. 사용자가 직접 할 일: 광고 예산 알림, 실제 폰에서 소리 크기 · 진동 · 업적 창 보기, (선택) 독일어 · 터키어 · 베트남어 원어민 검수, (선택) AdMob 의 '참여도 높은 광고' 끄기.
5. 다음 판에 들어갈 것 (코드는 올림, 출시는 아직. 버전 · 패치 노트 · 출시는 사용자에게 묻는다):
   - 전면 광고 10분 간격을 앱을 다시 켜도 지키기 (D-420)
   - 옛 버전 기기와 같은 계정을 쓸 때 화단 기록이 사라지지 않게 합치기 (D-421)

## 코드 길잡이
- 규칙과 숫자 `lib/game/` : 상태는 `game_state.dart`, 정원 · 장식 표는 `config.dart`, 원격으로 바꾸는 값은 `tuning.dart` + `lib/services/remote_tuning.dart` + `tool/remote_config_set.py` (셋을 함께).
- 화면 `lib/ui/` : 첫 화면 `home_screen.dart`, 정원 `garden/garden_screen.dart` · `garden_scene.dart`, 큰 창 모음 `sheets.dart`, 이야기 `story_*.dart` · `later_scenes.dart`.
- 1.3.6 에서 새로 생긴 것: `beds.dart` · `bed_panel.dart`(화단), `pass_lamp.dart`(정원 → 등불 번호와 자리), `music_place.dart`(지금 보이는 정원의 곡), `rest_ad_count.dart`(하루 전면 광고 수).
- 배경음은 코드로 만든다: `tool/bgm`. 그림 반입은 `tool/import_art.py` → `tool/defringe.py`. 안쪽 빈 곳이 하얗게 남지 않았는지 꼭 확대해서 본다.
- 정원 번호 0 ~ 11 = yard pond greenhouse starry_hill seaside snow_village orchard mushroom_forest cloud_garden bamboo_garden candy_village hot_spring. 이벤트 정원은 `ev_<id>`, 번호 1001 ~ 1012.
- 이벤트 id 1 ~ 12월 = onsen cocoa bloom rain leafy rainbow beach meteor moon harvest camp snowfest.

## 걸려 넘어지기 쉬운 곳
- 저장 형식을 바꾸면 옛 저장을 읽는 시험을 함께 넣는다. 저장이 갈릴 때 묻는 창은 `showSaveConflict` 한 곳뿐이고 꼭 답을 받아야 닫힌다.
- 정원 이름은 언어마다 길이가 크게 다르다. 새 칸에 이름을 넣으면 독일어 · 일본어부터 본다.
- `proseLayout` 은 낱말이 셋보다 적으면 줄을 나누지 않는다. 들어가는지는 `TextPainter` 로 그려서 잰다.
- 등불 · 장식 자리는 휴대폰 첫 화면에 보이는 가로 0.27 ~ 0.73 안에서 고르고, 정원 전체를 펼친 사진(`s=scene`)으로 스물네 곳을 모두 본다.
- 이벤트 이야기 대사를 바꾸면 영상도 다시 만든다: `tool/promo/events/seq.json` 을 고치고 `plan.py` → `make.sh`.

## 다른 자료
- 옛 계정의 아티팩트 두 개(아트 발주서, 게임 시안 정리판)는 새 계정에서 열리지 않는다. BIBLE 에 남은 링크도 마찬가지다. 확정된 내용은 모두 게임과 `docs/` 에 들어 있다.
- 아트 발주서의 발주 글 110장은 파일로 뽑아 사용자에게 주었다. 새로 발주할 때 형식을 참고한다. 친구 참고 그림은 `docs/art_refs/`, 규격은 `docs/ART_SPEC.md`.
- 홍보는 다른 세션이 맡는다: `docs/PROMO_GUIDE.md`. 언어 검수: `docs/localization/`.
