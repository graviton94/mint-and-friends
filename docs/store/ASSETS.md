# 언어별 홍보 · 스토어 자료

`python3 tool/store_assets_index.py` 가 만든다. 손으로 고치지 말 것.

## 어디에 있나

| 자료 | 자리 | 이름 규칙 |
|---|---|---|
| 스토어 글(제목 · 짧은 · 자세한 설명) | `docs/store/store.json` → `langs` | Play 언어 코드. 스토어에서 받아 올 때: Actions → Store listing (apply=dump) |
| 스토어 스크린샷 · 그래픽 (계절별, 지금 쓰는 것) | `docs/store/season/<계절>/` | 1번 표지 `shot_<언어>.jpg`, 2~8번 `<언어>_<1~7>.jpg`, 그래픽 `<언어>.png` |
| 출시 때 스크린샷 · 그래픽 (보관용, 4개 언어) | `docs/store/screenshots/<언어>/`, `docs/store/feature/` | |
| 인앱 상품 그림 | `docs/store/products/` | 상품 id |
| 홍보 영상 (세로 1080×1920 · 30fps · H.264) | `docs/store/videos/<영상 이름>/` | `<영상 이름>-<언어>.mp4`, 확인용 밑그림 `<영상 이름>-<언어>-sheet.jpg` (3초마다 한 장) |
| 영상 촬영 대본 · 도구 | `tool/promo/episodes/`, `tool/promo/README.md` | |

## 언어별 현황

| 언어 | 코드 | 스토어 글 | 계절 스크린샷 (봄 · 여름 · 가을 · 겨울) | 영상: First-Decoration |
|---|---|---|---|---|
| 한국어 | ko | 있음 민트앤프렌즈: 정원 꾸미기 머지 퍼즐 | sp 8/8 · su 8/8 · au 8/8 · wi 8/8 | 있음 |
| 영어 | en | 있음 Mint & Friends: Merge Garden | sp 8/8 · su 8/8 · au 8/8 · wi 8/8 | 있음 |
| 일본어 | ja | 있음 ミント＆フレンズ：マージで庭づくり | sp 8/8 · su 8/8 · au 8/8 · wi 8/8 | 있음 |
| 스페인어 | es | 있음 Mint & Friends: Jardín Fusión | sp 8/8 · su 8/8 · au 8/8 · wi 8/8 | 있음 |
| 인도네시아어 | id | 있음 Mint & Friends: Kebun Santai | sp 8/8 · su 8/8 · au 8/8 · wi 8/8 | 있음 |
| 베트남어 | vi | 있음 Mint & Friends: Vườn Bình Yên | sp 8/8 · su 8/8 · au 8/8 · wi 8/8 | 있음 |
| 독일어 | de | 있음 Mint & Friends: Merge-Garten | sp 8/8 · su 8/8 · au 8/8 · wi 8/8 | 없음 |
| 터키어 | tr | 있음 Mint & Friends: Bahçe Oyunu | sp 8/8 · su 8/8 · au 8/8 · wi 8/8 | 없음 |

## 빠진 자료

- de: 영상 videos/First-Decoration/First-Decoration-de.mp4
- tr: 영상 videos/First-Decoration/First-Decoration-tr.mp4
