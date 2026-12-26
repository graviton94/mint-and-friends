# 스토어 스크린샷 도구 (2~8번)

전체 홍보 자료 가이드: `docs/PROMO_GUIDE.md`

1번 표지는 `tool/store_cover_season.py`, 2~8번은 이 폴더 도구로 만든다.
결과는 `docs/store/season/<계절>/<언어>_<1~7>.jpg` (= 스토어 2~8번, 단 8번은 아래 '매달 8번만' 의 달별 그림을 올린다). 4계절 × 8개 언어.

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

- 하단 친구 스티커: 공개된 친구만 계절 옷을 입혀 다른 순서로 섞는다 (미공개 bangul · porong 제외).
- 문구: `text/<언어>.json` (상단 제목 · 소개만). 베트남어는 게임과 동일한 Jua.ttf를 사용한다. 너무 길면 글자 크기가 자동으로 줄어든다.

## 전체 다시 만들기 (계절 표지 · 화면이 크게 바뀌었을 때)
```
W=<작업 폴더>
tool/promo/sync_preview.sh $W/app                  # 지금 코드로 미리보기를 :8766 에 띄움
tool/promo/store/capture.sh $W common ko en ja es id vi
python3 tool/promo/store/gen.py $W                 # 4계절 × 8언어 → docs/store/season
```

## 매달 8번만 (이달의 이벤트, D-382)
스토어 마지막 장은 `docs/store/event/<YYYY-MM>/<언어>.jpg` 를 쓴다. 미리 넣어 두면 **그 전달 끝나기 이틀 전 한국 10시 23분에 저절로** 바뀐다
(Store season 워크플로 예약). 그 달 폴더가 없으면 바꾸지 않고 경고만 남긴다. 3 · 6 · 9 · 12월은 그달 1일에 Season release 가 계절 그림과 함께 바꾼다.
1. `event_<YYYY-MM>.json` 을 만든다: `id` (EventPass 이벤트 id), `sticker` (이벤트 옷 친구 그림 이름), 언어별 `dates` · `ribbon` · `badge`.
   제목의 이벤트 이름은 게임 번역(`event.name.<id>`)에서 자동으로 가져온다.
2. 이벤트 안내 화면을 언어마다 찍는다:
   `node tool/promo/store/shot.js $W/cap/<언어>_ev_<id>.png "l=<언어>&s=main&ev=<id>&site=x" '[["wait",11500]]' <포트> 2`
3. `python3 tool/promo/store/gen.py $W --season <그 달의 계절> --only 8 --event tool/promo/store/event_<YYYY-MM>.json --out $W/ev`
   → 나온 `<언어>_7.jpg` 를 `docs/store/event/<YYYY-MM>/<언어>.jpg` 로 넣는다.
4. `python3 tool/verify_season_assets.py all` 로 검사하고, 그림은 사용자에게 먼저 보인다.

## 터키어 tr · 독일어 de (D-380)
`docs/store/season` 에 다른 언어와 같이 들어 있다. Play 등록정보는 12-25 에 추가했다. 계절 교체 때 다른 언어와 함께 바뀐다.
표지(`shot_de` · `shot_tr`)는 다른 언어와 같은 설명형이라 `store_cover_season.py`(포스터형)로 덮어쓰지 않는다.
다시 만들 때:
```
tool/promo/store/capture.sh $W tr de
python3 tool/promo/store/gen.py $W --lang tr,de --out $W/out
node tool/promo/store/banner.js winter,spring,summer,autumn tr,de $W/out
```

## 파일
- `capture.sh` 재료 촬영 · `shot.js` 한 장 촬영 (360×640, 배율 2~3)
- `gen.py` 합성 (HTML) → `render.js` PNG → JPG
- 장면은 `tool/promo/preview/main_preview.dart` 의 `site=` · `s=carddet` · `s=party` · `ev=` 파라미터
