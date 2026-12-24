# 스토어 스크린샷 도구 (2~8번)

전체 홍보 자료 가이드: `docs/PROMO_GUIDE.md`

1번 표지는 `tool/store_cover_season.py`, 2~8번은 이 폴더 도구로 만든다.
결과는 `docs/store/season/<계절>/<언어>_<1~7>.jpg` (= 스토어 2~8번). 4계절 × 6개 언어.

GitHub Actions 는 쓰지 않는다. Claude 세션(또는 로컬)에서 돌리면 Actions 시간이 들지 않는다.
테스트 세이브만 쓰는 미리보기 앱으로 찍으니 실제 세이브 · 원격 설정은 건드리지 않는다.

| 번호 | 내용 | 재료 (capture.sh) |
|---|---|---|
| 2 | 합치고 건네고 별 모으기 | `<언어>_board` |
| 3 | 친구 첫 만남 이야기 | `<언어>_meet` |
| 4 | 정원 7곳 + 곧 열릴 정원 2곳 | `g0~g6` (공통) |
| 5 | 계절 · 시간 비교 | `c_sum` `c_aut` `c_win` (공통) |
| 6 | 옷 입은 친구 카드 9장 | `cd0~cd8` (공통) |
| 7 | 친구 사진관 (고르는 화면 + 나온 사진) | `<언어>_pose_<옷>` `<언어>_card_<옷>` |
| 8 | 이달의 이벤트 (매달 교체) | `<언어>_ev_<이벤트 id>` + `event.json` |

- 하단 친구 스티커: 계절 옷을 입은 13친구를 계절마다 다른 순서로 섞는다 (한 세트 안에서 겹치지 않음).
- 문구: `text/<언어>.json` (상단 제목 · 소개만). 너무 길면 글자 크기가 자동으로 줄어든다.

## 전체 다시 만들기 (계절 표지 · 화면이 크게 바뀌었을 때)
```
W=<작업 폴더>
tool/promo/sync_preview.sh $W/app                  # 지금 코드로 미리보기를 :8766 에 띄움
tool/promo/store/capture.sh $W common ko en ja es id vi
python3 tool/promo/store/gen.py $W                 # 4계절 × 6언어 → docs/store/season
```

## 매달 8번만 (이달의 이벤트)
1. `event.json` 을 이번 달로 바꾼다: `id` (EventPass 이벤트 id), `sticker` (이벤트 옷 친구 그림 이름), 언어별 `dates` · `ribbon` · `badge`.
   제목의 이벤트 이름은 게임 번역(`event.name.<id>`)에서 자동으로 가져온다.
2. 이벤트 안내 화면만 찍는다: `tool/promo/store/capture.sh $W ko en ja es id vi`
   (`ev=<id>` 를 붙이면 event.json 과 다른 이벤트도 찍을 수 있음)
3. 8번만 만든다: `python3 tool/promo/store/gen.py $W --only 8` → 4계절 × 6언어의 `<언어>_7.jpg` 만 바뀜.
4. 스토어 올리기는 따로 확인받고 한다 (`docs/PROMO_GUIDE.md` 4번: Store season 워크플로).

예) 2월 코코아: `"id": "cocoa", "sticker": "dubu_cocoa_happy"`, 날짜 2월 1일 ~ 2월 28일.

## 검수 중인 언어 (터키어 tr · 독일어 de, D-375)
승인 전에는 `docs/store/season` 에 넣지 않는다 (자동 업로드 목록 `tool/verify_season_assets.py` 와도 분리).
미리보기는 `--dart-define=REVIEW_LANGS=true` 로 만들고, 출력은 다른 폴더로:
```
tool/promo/store/capture.sh $W tr de
python3 tool/promo/store/gen.py $W --lang tr,de --out $W/out
node tool/promo/store/banner.js winter,spring,summer,autumn tr,de $W/out
OUT=$W/out python3 tool/store_cover_season.py winter tr de
```

## 파일
- `capture.sh` 재료 촬영 · `shot.js` 한 장 촬영 (360×640, 배율 2~3)
- `gen.py` 합성 (HTML) → `render.js` PNG → JPG
- 장면은 `tool/promo/preview/main_preview.dart` 의 `site=` · `s=carddet` · `s=party` · `ev=` 파라미터
