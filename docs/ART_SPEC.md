# 아트 명세

파일 이름 규칙에 맞는 PNG 를 아래 경로에 넣으면 **코드 수정 없이** 바로 반영됩니다.
없는 파일은 이모지 임시 그림으로 그려집니다 (`lib/art/art.dart`).
`pubspec.yaml` 의 `assets:` 에 폴더를 한 번만 등록하면 됩니다 (아트를 처음 넣을 때 같이 등록).

> 시트는 격자선이 아니라 그림 덩어리 단위로 자른다 (`cells_by_blobs`): 덩어리 중심이 속한 칸에 배정하므로 격자선에 걸친 발 · 꼬리가 잘리지 않는다. 배경은 원본 1536x1024 그대로.
> 앱에 들어가는 그림은 WebP(q90, 알파 보존)로 저장된다. `tool/import_art.py` 가 출력 경로 확장자에 맞춰 자동 변환하므로 받은 시트는 PNG/JPG 그대로 넣으면 된다.

## 발주 방식 (시트)
비슷한 에셋은 한 장의 그리드 이미지(스프라이트 시트)로 받습니다. 그래야 그림체와 크기가 서로 맞습니다.
발주서 아티팩트에 14장의 시트 프롬프트가 있습니다 (꽃 5×3, 간식 5×3, 친구 기본 3×3, 친구 기쁨 4×2, 장식 구역별 4×2 ×4, 배경 4장, UI 3×2, 앱 아이콘).
받은 시트는 `tool/slice_sheet.py` 로 흰 배경을 지우고 칸별로 잘라 아래 파일 이름으로 넣습니다.

```bash
python3 tool/slice_sheet.py flower_sheet.png 5 3 assets/art/items/flower_{01..15}.webp
python3 tool/slice_sheet.py yard.png 1 1 assets/art/areas/yard_bg.webp --keep-bg
```

## 공통 규칙
- 형식: PNG, 투명 배경 (배경 이미지 제외), sRGB
- 스타일 (확정): **B 말랑 스티커**. 굵은 짙은 갈색 외곽선, 밝은 파스텔 단색 면, 셀 음영 1단 + 작은 흰 하이라이트, 통통한 형태. 기준 이미지 = `assets/art/friends/bori_idle.webp`
- 배경만 **C 플랫 파스텔** (외곽선 없음). 선 있는 캐릭터·장식이 앞으로 떠 보이게 하기 위함
- 여백: 캔버스 가장자리에서 약 6% 띄우기 (칸 안에서 꽉 차 보이지 않게)
- 시선/방향: 캐릭터는 **왼쪽을 바라보게**. 오른쪽으로 걸을 때는 코드가 좌우 반전합니다

## 렌더링 레이어

정원 씬 (`lib/ui/garden/garden_scene.dart`). 아래에서 위 순서로 그립니다:

| 레이어 | 내용 | 아트 |
|---|---|---|
| L0 배경 | 하늘 + 땅 | `areas/<구역>_bg.webp` 한 장 (없으면 단색) |
| L1 월드 | 장식, 친구, 손님. 발 위치(y) 기준으로 앞뒤를 정렬 | `decor/*`, `friends/*` |
| L2 이펙트 | 말풍선, 하트·코인 숫자 | 코드 |
| L3 UI | 구역 이름, 메뉴 버튼 | `ui/*` |

머지 보드 (`lib/ui/board/board_view.dart`):

| 레이어 | 내용 | 아트 |
|---|---|---|
| L0 칸 | 바닥 타일, 잠긴 칸 자물쇠 | `ui/lock.webp` |
| L1 아이템 | 아이템, 비눗방울, 선택 테두리 | `items/*`, `ui/bubble.webp` |
| L2 드래그 | 손가락을 따라오는 아이템 | 같은 아이템 그림 |
| L3 이펙트 | 합치기 반짝임 | 코드 |

## 파일 목록

### 아이템 (30개): `assets/art/items/`
512×512. 대상이 캔버스의 약 80% 를 차지하게.

| 파일 | 내용 |
|---|---|
| `flower_01.png` ~ `flower_15.png` | 씨앗, 새싹, 클로버, 어린 잎, 화분, 데이지, 튤립, 벚꽃, 장미, 히비스커스, 해바라기, 연꽃, 꽃다발, 무지개꽃, 황금 꽃 |
| `snack_01.png` ~ `snack_15.png` | 체리, 딸기, 사과, 복숭아, 레몬, 쿠키, 컵케이크, 도넛, 팬케이크, 파이, 푸딩, 조각 케이크, 파르페, 생일 케이크, 피크닉 도시락 |

레벨이 올라갈수록 크기감과 장식(반짝임, 리본 등)이 조금씩 화려해지게.

### 친구 (8명 × 2장 + 손님 1장): `assets/art/friends/`
512×512, 2등신 SD, 전신, 바닥에 서 있는 자세. 발이 캔버스 아래 8% 지점에 닿게 (그림자는 코드가 그림).

| 파일 | 캐릭터 |
|---|---|
| `bori_idle.png`, `bori_happy.png` | 보리 (토끼) |
| `dubu_idle.png`, `dubu_happy.png` | 두부 (곰) |
| `kwak_idle.png`, `kwak_happy.png` | 꽥이 (오리) |
| `nabi_idle.png`, `nabi_happy.png` | 나비 (고양이) |
| `dotori_idle.png`, `dotori_happy.png` | 도토리 (다람쥐) |
| `mochi_idle.png`, `mochi_happy.png` | 모찌 (판다) |
| `danpung_idle.png`, `danpung_happy.png` | 단풍 (여우) |
| `kongtteok_idle.png`, `kongtteok_happy.png` | 콩떡 (햄스터) |
| `visitor` · `yuja` · `jasmine` · `clove` 의 `_idle` `_walk` `_happy` `_wave` `_sleep` `_gift` | 깜짝 손님 넷 (512, D-455) |

`idle` 은 기본 표정, `happy` 는 눈을 감고 웃는 표정 + 양팔을 든 자세. 두 장의 크기와 위치가 같아야 바꿔 그려도 흔들리지 않습니다.

**손과 물건 검사 (D-337)**: 새 옷 시트를 받으면 넣기 전에 네 자세를 크게 보고 확인합니다.
1. 손은 언제나 두 개. 양손을 든 자세에 물건을 쥔 손이 하나 더 있으면 안 됩니다.
2. 양손을 들면 물건은 셋 중 하나: 든 손에 쥔다 · 팔이나 어깨끈에 건다 · 그 자세에서는 뺀다. 허공에 뜨면 안 됩니다.
3. 발주 프롬프트에 "exactly two arms; if both paws are raised, the prop is held in one raised paw or hangs on a visible strap" 를 넣습니다.
4. 잘못 온 그림은 먼저 같은 옷의 다른 자세와 합쳐 고쳐 보고(예: 손 흔들기 몸 + 기쁨 얼굴), 안 되면 다시 발주합니다.

### 장식 (32개): `assets/art/decor/`
512×512, 3/4 정면 시점(살짝 위에서 내려다봄). 물체의 바닥이 캔버스 아래쪽 10% 지점에 오게.

| 구역 | 파일 |
|---|---|
| 햇살 앞마당 | `big_tree` `bench` `mailbox` `veggie_patch` `lantern` `bird_feeder` `hut` `fountain` |
| 반짝 연못 | `stepping_stones` `water_lily` `fishing_spot` `rowboat` `reeds` `log_chair` `tent` `wooden_bridge` |
| 햇살 텃밭 | `glasshouse` `cactus` `mushroom_bed` `watering_can` `sunflower_field` `tea_table` `bamboo` `wind_chime` |
| 별빛 언덕 | `telescope` `camp_tent` `campfire` `ferris_wheel` `carousel` `moon_statue` `little_castle` `fireworks` |

(각각 `.png`)

### 구역 배경 (4장): `assets/art/areas/`
1080×720 (3:2), 투명 아님. 위쪽 28% 는 하늘, 그 아래는 땅. 장식 자리 위치는 `lib/game/config.dart` 의 `DecorDef(x, y)` 를 따릅니다. 배경에는 물체를 그리지 말고 지형(잔디, 길, 물가)만 그립니다.

`yard_bg.png`, `pond_bg.png`, `greenhouse_bg.png`, `starry_hill_bg.png`

### UI (6개): `assets/art/ui/`
256×256.

`coin.png` `star.png` `basket.png` `lock.png` `bubble.png`(투명한 비눗방울 테두리만) `gift.png`

### 앱 아이콘
1024×1024 한 장을 주시면 Android 적응형 아이콘(전경/배경)으로 변환해 넣습니다.

## UI 아이콘·프레임 (2차 발주)

### 아이콘: `assets/art/icons/<id>.webp` (192px, 투명)
문구와 화면에서 이모지를 쓰지 않는다. 문구(assets/i18n)에는 `[[id]]` 토큰을 쓰고 `IconText` 가 그림으로 바꾼다.
그림 파일이 없으면 `Art.iconFallback` 의 이모지로 대신 그리고, 파일이 들어오면 코드 수정 없이 바뀐다.

| 시트 | id |
|---|---|
| UI 아이콘 20종 (5×4) | energy ad settings no_ads book upgrade decorate heart refresh sparkle letter unknown arrow_left arrow_right check trophy party moon auto timer |
| 강화·구역 6종 (3×2) | coinbag quality area_yard area_pond area_greenhouse area_starry_hill |
| 공식 로고 (직접 다운로드) | kakao google — AI 생성 금지, 각 사 브랜드 가이드 파일 사용 |

동적 토큰: `[[item:flower:3]]`, `[[friend:bori]]`, `[[decor:bench]]`.
`test/i18n_test.dart` 가 문구 속 이모지와 모르는 토큰을 잡아낸다.

### 프레임: `assets/art/frames/<id>.webp` (384×384, 9-slice)
가장자리 116px 는 고정, 가운데만 늘어난다 (`Art.frameCenter`). 가운데는 무늬 없는 단색이어야 한다.

| id | 쓰는 곳 |
|---|---|
| panel | 대화상자(GameDialog), 아래에서 올라오는 시트 |
| ribbon | 대화상자 제목 |
| button_green / button_purple / button_white | 기본 버튼 / 광고 버튼 / 외곽선 버튼 (테마에서 자동 적용) |
| card / card_ready | 부탁 카드 / 전달 가능한 부탁 카드 |
| capsule | 상단 코인·별·에너지 바 |
| tile | 메뉴 버튼 |
| toast | 알림 |
| speech | 친구 말풍선 |
| slot | 정원의 빈 장식 자리 |

브랜드 색 버튼(카카오, Google)과 경고 버튼(판매, 삭제)은 `plainButton` 으로 프레임을 쓰지 않는다.

## 렌더 레이어 점검 결과 (2026-11)
- 정원: L0 배경 → L1 월드(장식·친구·손님, **바닥 닿는 높이**로 앞뒤 정렬) → L2 빈 자리 표시(탭 대상) → L3 이펙트(말풍선·떠오르는 숫자, 터치 없음) → L4 UI(구역 이름·메뉴·알림)
- 보드: L0 칸 → L1 아이템(선택 테두리 < 그림 < 비눗방울 < 레벨 배지 < 편지 표시) → L2 합치기 반짝임 → L3 드래그 중인 아이템은 **화면 최상단 Overlay** (부탁 카드·정보 줄·버튼보다 위)
- 대화상자·시트는 Navigator Overlay 로 항상 게임 화면 위

## UI 부품 (D-091): 회색 몸통 + 코드에서 색 입히기

- 발주: 평평한 벡터 UI 부품, 배경 마젠타 `#FF00FF` 또는 투명 PNG, 가로 1024px 이상.
- 몸통은 무채색만: 기본 `#C8C8C8` · 위 광택 `#FFFFFF` · 아래 그늘 `#9E9E9E`. 외곽선 `#5A3A22` 고정 (두께 일정).
- 코드에서 몸통 회색의 밝기를 기준 색 계단으로 바꿔(그라디언트 맵) 색을 입힌다. 채도가 있는 픽셀(외곽선 · 잎사귀)은 그대로.
- 기준 색: 초록 `#8CCB3A` · 금색 `#FFC83D` · 보라 `#B48CF0` · 크림 `#FFF6E3` · 빨강 `#F0604A` · 하늘 `#6CB8F0`.
- 늘림: 버튼 · 알약은 3조각(둥근 끝 + 곧은 가운데), 패널 · 카드 · 말풍선 몸통 · 칸은 9조각(장식은 모서리 20% 안쪽), 리본은 가운데 띠(가로 반복) + 꼬리(좌우 뒤집기), 말풍선 꼬리는 따로 붙인다.
- 부품 10종: ui_button_base · ui_capsule_base · ui_panel_base · ui_ribbon_center · ui_ribbon_tail · ui_speech_body · ui_speech_tail · ui_card_base · ui_slot_base · ui_glow_ring.
