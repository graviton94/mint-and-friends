# 공식 Google Play 트레일러 — 독일어·터키어 제작 인수인계

기존 30초 가로 영상만을 기준으로 재생성한다. `Official-Trailer-en.mp4`, `Official-Trailer-ko.mp4`는 12/12 공개한 원래 1920×1080, 30fps, H.264 영상이다. 기존 6개 언어의 AAC 오디오 패킷 SHA256은 모두 동일(`be12dc2a9c35f8e650f8161d12584d7291aa18eb044617bf79185373bba8b3bd`). **언어별 나레이션은 없었던 것으로 판단되며**, 자막만 현지화한다. 녹음 대본은 별도로 확인되지 않았으므로 새 더빙을 붙이지 않는다.

## 보관 상태
무자막·무로고 클린 비디오, 편집 원본 프로젝트/스크립트, 실제 장면별 촬영 프레임 원본은 복구되지 않았다. 따라서 영어·한국어 배포 완성본, 원본에서 직접 뽑은 프레임 비교 시트, 프레임 기반 장면 경계와 원래 화면 문구를 보관한다. `reference/` 시트는 **완성본에서 추출한 비교 자료이지 클린 촬영 원본이 아니다.** 화면을 실제 게임으로 다시 찍으려면 저장소의 `tool/promo/sync_preview.sh`, `record.js`, `virt.js`를 사용한다. 옛 16:9 합성기는 미확보이며 현재 렌더러와 동일하다고 단정하지 않는다. 100% 동일 연출 검증 전 성공 선언 금지.

## 실제 영상 타임라인 (30fps; 프레임 차이/자막 변경으로 검출)
| 구간 | 한글 화면 문구 | 영어 화면 문구 |
|---|---|---|
| 0.000–3.067 | 힐링 정원 / 씨앗 두 알로 나만의 정원을. | COZY GARDEN / Two little seeds. One garden to grow. |
| 3.067–11.000 | 머지 퍼즐 / 꽃을 합쳐 한 단계 더 키워요. | MERGE PUZZLE / Merge flowers, then watch them grow. |
| 11.000–17.200 | 정원 꾸미기 / 빈 정원에 첫 장식을 놓아요. | DECORATING / Make the garden feel like yours. |
| 17.200–19.233 | 사계절 / 봄 · 꽃이 피는 정원 | FOUR SEASONS / Spring · A garden in bloom |
| 19.233–21.267 | 여름 · 햇살 가득한 해변 | Summer · A sunny day by the sea |
| 21.267–23.300 | 가을 · 단풍이 물드는 밤 | Autumn · Leaves turn golden |
| 23.300–25.400 | 겨울 · 눈이 소복한 마을 | Winter · Snow blankets the garden |
| 25.400–30.000 | 민트앤프렌즈 / 정원 꾸미기 머지 퍼즐 | Mint & Friends / Merge Garden |

※ 큰 문구/자막 변경 프레임을 추출 검증한 값이며 페이드의 첫 프레임이나 스티커 교체 상세 위치는 재현시 원본 모션을 프레임 대조한다. 4계절 세부 경계는 영어 좌측 텍스트 변화 시점, 한국어도 공통 장면 순서; ±1~3프레임 확인.

## 실제 하단 자막 (KO / EN; 눈으로 읽은 최종본)
- 0.000–3.067: 작은 씨앗에서 시작해 나만의 정원을 만들어요. / Start with a seed and grow a garden of your own.
- 3.067–11.000: 같은 기물 두 개를 합치면 다음 단계로 자라요. / Merge two matching items to make something new.
- 11.000–17.200: 마음에 드는 장식을 골라 정원을 꾸며요. / Choose a decoration and see your garden change.
- 17.200–25.400: 계절이 바뀌면 정원의 풍경과 장식도 달라져요. / The scenery and decorations change with each season.
- 25.400–30.000: 꽃을 합치고 사계절 정원을 꾸며요. / Merge flowers and decorate your garden through all four seasons.

## 오디오
- `Trailer-original-audio.m4a`: 영어 최종본에서 AAC 스트림을 무손실 재포장한 것(새 인코딩/생성 금지). 6개 언어에 공통인 **기존 BGM+효과음 믹스**, 그대로 새 언어 영상에 붙이면 전체 음향 타이밍 보존 가능.
- `source/audio/bgm_garden.ogg`: 저장소 `assets/audio/bgm_garden.ogg` 원본. 기존 트레일러 1, 8, 18, 26초 구간 파형 비교에서 같은 시작점·높은 일치도 확인. 개별 효과음의 정확한 파일/시간표 원 편집 자료는 미확보(전체 믹스는 확보). 새 영상에 별도 BGM/SFX 중복 삽입하지 말 것.
- 원본 로고/캐릭터/배경은 `assets/art/`. DE/TR는 `assets/art/title/logo_de.webp` / `logo_tr.webp` 및 현지 게임 UI로 변경. 글자 영역 외 기존 화면 구도·크기·전환·모션 그대로. 사용자가 승인한 영상 외 변경/게시 금지.

## 파일 무결성
`SHA256SUMS.txt` 참조. 기존 6개 공개/예약 영상은 변경하지 않는다. 먼저 KO 재현 후 최종 MP4 프레임·변경 영역 외 차이·색/크롭·음향을 비교하고 DE/TR를 생성한다. 정확히 재현되지 않은 부분과 원본 누락을 보고한다.
