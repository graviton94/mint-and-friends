# 홍보 자료 제작 가이드 (스토어 · 영상 · 업로드)

홍보용 자료는 모두 이 문서에서 시작한다. 세부는 각 폴더 README.

## 0. 지킬 것
- 실제 사용자 세이브, 원격 설정, 출시 상태는 건드리지 않는다. 화면은 **미리보기 앱의 테스트 세이브**로만 찍는다.
- 스토어 업로드, 원격 설정 변경, 출시 같은 바깥으로 나가는 일은 **사장님 확인을 받고** 한다.
- 화면은 **지금 코드로 새로 빌드한** 미리보기로 찍는다 (`tool/promo/sync_preview.sh`).
- 문서 · 이미지 · 도구 커밋은 `[skip ci]`.
- GitHub Actions 는 꼭 필요할 때만 쓴다 (비공개 저장소 무료 한도 월 2,000분). 촬영 · 합성은 세션에서 한다.
- 8개 언어: ko en ja es id vi de tr. 언어마다 그 언어로 찍은 화면과 로고를 쓴다 (`assets/art/title/logo_<언어>.webp`. es · id · vi · de · tr 은 영어 로고 아래에 그 나라 말 제목이 있다, D-377).
- 글자만 있는 빈 칸을 만들지 않는다. 상단 제목 · 소개 문구 외에는 게임 화면, 친구, 아이템 스티커로 채운다.

## 1. 미리보기 앱
```
tool/promo/sync_preview.sh <작업 폴더>     # 지금 코드로 빌드, :8766 에 띄움 (5~10분)
```
- 장면은 `tool/promo/preview/main_preview.dart` 의 URL 파라미터 (`l=` 언어, `s=` 장면, `site=` 상태, `ev=` 이벤트 등).
- 새 장면이 필요하면 여기에 넣고 커밋한다.

## 2. 스토어 스크린샷 (휴대전화 8장)
| 번호 | 파일 | 도구 |
|---|---|---|
| 1 표지 | `docs/store/season/<계절>/shot_<언어>.jpg` | `tool/store_cover_season.py` |
| 2~8 | `docs/store/season/<계절>/<언어>_<1~7>.jpg` | `tool/promo/store/` (README) |
| 그래픽 이미지 | `docs/store/season/<계절>/<언어>.png` | `node tool/promo/store/banner.js` |

2~8번 전체:
```
W=<작업 폴더>
tool/promo/sync_preview.sh $W/app
tool/promo/store/capture.sh $W common ko en ja es id vi
python3 tool/promo/store/gen.py $W            # 4계절 × 6언어
python3 tool/verify_season_assets.py winter   # 업로드 전 검사 (계절마다)
python3 tool/store_assets_index.py            # docs/store/ASSETS.md 갱신
```

### 매달 8번 (이달의 이벤트)
1. `tool/promo/store/event.json`: `id`, `sticker`, 언어별 `dates` · `ribbon` · `badge`.
2. `tool/promo/store/capture.sh $W ko en ja es id vi` (이벤트 안내 화면만 다시 찍힘)
3. `python3 tool/promo/store/gen.py $W --only 8`
4. 눈으로 확인 → 커밋 `[skip ci]` → 사장님 확인 → 업로드 (아래 4번)

## 3. 홍보 영상
- `tool/promo/README.md` (가상 시계 녹화기, 확인 목록, 합치기 · 저장).
- 완성본은 `docs/store/videos/<이름>/<이름>-<언어>.mp4`.
- 영상 언어: 8개 (ko en ja es id vi de tr). 독일어 · 터키어는 1 ~ 7편, 눈꽃 온천, 공식 트레일러가 있다. 1 · 2편 완성본은 `EP1-Seed-Box`, `EP2-Seed-Merge` (de tr), 3편은 `Garden-Story`.
- 언어를 더할 때: 눈꽃 온천은 `python3 tool/promo/onsen/render.py <언어>` (글 `tool/promo/episodes/onsen.json`), 트레일러는 `python3 tool/promo/trailer/render.py <언어>` (글 `tool/promo/trailer/text.json`). 둘 다 컷 · 움직임 · 길이는 그대로 두고 글 · 로고 · 목소리만 바꾼다. 원본과 다른 점은 각 폴더의 `caption.md`.
- 언어마다 소리 크기가 한국어판과 1 LU 안쪽인지 잰다 (`motion.py ... <out.wav> --sound` 로 소리만 만들어 `ffmpeg -af ebur128`). 목소리만 크거나 작으면 에피소드의 `vo_db` 로 맞춘다 (1 ~ 3편 터키어가 그렇다).

### 이야기 영상 규칙 (사용자 의견 12-23)
- **천천히**: 장소 하나, 한 장면에 한 가지 일. 빠른 컷 · 화면 흔들림 · 튀어나오는 글자로 재미를 만들지 않는다. 자막은 한 번에 두 줄까지, 2초 넘게 보인다.
- **친구는 이름으로 부른다** (바질, 민트). "오리", "토끼"라고 쓰지 않는다. 제목 · 설명 · 자막 모두.
- **누구도 깎아내리지 않는다.** 점수 매기기, 놀리기, 지는 사람이 있는 설정은 쓰지 않는다.
- 옷장 같은 **메뉴 화면을 길게 보여 주지 않는다.**
- 친구 그림(512px)을 화면에서 600px 넘게 키우지 않는다. 배경 · 장식 · 그림자 · 빛을 함께 써서 정원처럼 만든다.
- 도구: `node tool/promo/stage.js <scene.js> <out.mp4>` (한 장면을 부드럽게 그린다, 26초 영상에 45초쯤). 본보기는 `docs/store/videos/KR04-Outfit/`. 언어별 문장은 장면 폴더의 `text.json`, 언어는 `--lang`.
- 끝 화면: 로고 → "방치형 힐링 농장꾸미기 게임" → Google Play. 가운데 줄은 글자만, 읽지 않는다 (사용자 결정 12-23).

## 4. Play 스토어 업로드
- 워크플로 **Store season** (`.github/workflows/store-season.yml`): 그 계절의 그래픽 이미지 + 스크린샷 8장을 6개 언어 등록정보에 한 번에 올린다.
- 먼저 `apply=false` 로 돌려 확인만 하고 로그를 본 뒤, 사장님 확인을 받고 `apply=true`.
```
gh api -X POST repos/graviton94/mint-and-friends/actions/workflows/store-season.yml/dispatches \
  -f ref=ccr-dfef2a86-bm7r83 -f 'inputs[season]=winter' -f 'inputs[apply]=false'
```
- 계절 첫날(3 · 6 · 9 · 12월 1일)에는 **Season release** 가 자동으로 그 계절 자료를 올린다 (`docs/store/season/AUTO` 있을 때). 그때는 따로 안 올려도 된다.
- 매달 8번만 바꾼 경우: 지금 계절로 Store season 을 한 번 돌린다 (같은 계절 8장이 통째로 바뀜).
- 업로드는 검사(`verify_season_assets`)가 통과해야만 진행되고, 실패하면 아무것도 바뀌지 않는다.

## 5. 일정
- 1월 1일: 눈꽃 온천 다과회 시작. 겨울 스샷 새 틀 올리기 (Store season, winter, 확인 후 apply).
- 2월 1일: 달콤 코코아 공방 (`"id": "cocoa", "sticker": "dubu_cocoa_happy"`). 8번 교체 후 업로드.
- 3월 1일: 봄 자동 교체 (Season release). 그 전에 봄 8번이 그달 이벤트인지 확인.
