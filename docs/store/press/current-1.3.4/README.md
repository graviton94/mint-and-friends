# 1.3.4 홍보 원본 (8개 언어)

- 기준: **1.3.4 (versionCode 1124)**, 게임 코드 커밋 `325daf3`. Google Play 공개 버전과 같은 코드다.
- 찍은 방법: 같은 코드를 테스트 세이브 미리보기(`tool/promo/preview`)로 새로 빌드해 화면을 그대로 저장했다.
  실제 휴대전화 녹화가 아니라서 위쪽 상태 표시줄이 없다. 실제 유저 저장 · 서버 · 원격 설정은 쓰지 않았다.
- 가공: 01 ~ 12, 14 ~ 16, `s*`, `common` 은 자르기 · 문구 얹기 · 보정이 없다. 13번 카드만 합성이다.
- 언어: ko en ja es id vi de tr. 폴더마다 같은 이름, 같은 장면, 같은 구도다.
- 한눈에 보기: 폴더마다 `contact_sheet.jpg`.

## 뺀 것
- 아직 열리지 않은 정원(버섯 숲부터)과 그 친구들 (타임 · 레몬밤 · 진저 · 히비스커스 · 루이보스).
- 이야기 결말, 결말과 이어지는 캐모마일. 도감 숫자(친구 10/11)에만 한 칸 비어 보인다.
  09 일기 그림 속 양은 게임의 첫 장 그대로이고 이름은 나오지 않는다.
- 1.3.4 에 없는 이벤트 (2월 이후).

## 미리보기에서만 다른 점
- 친구들이 언어마다 같은 자리에 서 있게 고정했다 (`seed`). 실제 게임에서는 돌아다닌다.
- 정원 전경에서는 친구 말풍선을 숨겼다.
- 02 · 04 는 움직임 도중의 한 순간이라 시간을 멈추고 찍었다. 연출 자체는 게임과 같다.
- 눈 · 꽃잎 · 낙엽은 계속 움직여서 언어마다 위치가 조금씩 다르다.
- 01 · 02 오른쪽 위 동그란 버튼은 게임에서 두 그림이 번갈아 나온다. 언어마다 다를 수 있다.
- 가만히 둘 때 나오는 손가락 안내와 첫 강화 안내 창을 껐다 (01 · 02 · s2 화면을 가려서). 합칠 짝을 알려 주는 초록 칸은 게임 그대로다.

## 언어별 파일 (`<언어>/`)
세로 1080×1920 (`s8_*` 만 스토어 틀에 맞춘 720×1280). 값은 모두 `s=press&seed=3&l=<언어>` 뒤에 붙는다. 전체 목록은 `tool/promo/press/jobs.py`.

| 파일 | 장면 | 촬영 값 |
|---|---|---|
| 01_merge_board | 합치기 판과 친구 부탁 말풍선 (전달할 수 있는 부탁 2개, 아직 만드는 부탁 1개) | `p=play&a=1` |
| 02_deliver_stars | 팬케이크를 전달한 뒤 별이 별 칸으로 날아가는 순간, 친구의 대답과 코인 · 하트 | `p=play&a=1`, 말풍선을 누르고 0.86초 |
| 03_decor_window | 꾸미기 창 (눈꽃 마을 4/9) | `p=decor&a=5&st=3&on=1,2,6,7&stars=2480` |
| 04a_landmark_replay | 랜드마크 완성 연출 앞부분: 장식이 차례로 놓이고 친구들이 모인다 | `p=done&a=5`, 세우고 5.5초 |
| 04b_landmark_done | 랜드마크 완성 연출 끝: 완성 리본과 도장, 다음 정원 안내 | 같은 장면 14.5초 |
| 05_starry_autumn_night | 별빛 언덕 가을 밤, 가을 옷 친구들 | `p=garden&a=3&st=6&sky=night&of=autumn` |
| 06a_starry_winter_snow | 05 와 같은 정원 · 같은 구도, 겨울 눈 | `st=3&sky=snow&of=winter` |
| 06b_yard_spring_day | 햇살 앞마당 봄 낮 | `p=garden&a=0&st=4&sky=day&of=picnic` |
| 06c_yard_winter_night | 06b 와 같은 정원 · 같은 구도, 겨울 밤 | `st=3&sky=night&of=winter` |
| 07a_wardrobe | 민트의 옷장 | `p=wear&a=3` |
| 07b_photo_studio | 친구 사진관 | `p=studio&a=4&of=picnic&at=0` |
| 08a_meet_basil | 바질 첫 만남 | `p=talk&k=meet:2`, 한 번 눌러 바질의 첫 대사 |
| 08b_meet_sage | 세이지 첫 만남 | `p=talk&k=meet:1`, 첫 대사 |
| 09_diary_first_page | 그림 일기 첫 장 | `p=diary&a=0` |
| 10_collection | 도감 | `p=book&a=5` |
| 11a_graduation_garden | 졸업 정원 편집 | `p=field&a=5` |
| 11b_renewal_party | 정원 재단장 기념 (두 번째 졸업) | `p=party&a=4` |
| 12a_trip | 친구 여행 | `p=trip&a=5` |
| 12b_postcards | 여행 수첩 | `p=postcards&a=5` |
| 12c_photo_cards | 사진 카드 | `p=cards&a=5` |
| 13_card_16x9 | 홍보 카드 1920×1080 (장식 선택 → 랜드마크 완성) | `tool/promo/press/card.js` |
| 13_card_4x5 | 홍보 카드 1080×1350 | 〃 |
| 14_onsen_notice | 1월 이벤트 안내 (눈꽃 온천 다과회) | `p=evnotice&a=3&ev=onsen` |
| 15_onsen_quests | 이벤트 창. 오늘의 퀘스트에 **정원에 2번 들르기 (2시간 간격) 0/2** 가 보인다 | `p=evquest&a=3&ev=onsen` |
| 16_onsen_garden | 다 꾸민 온천 정원 | `p=evgarden&a=3&ev=onsen&of=winter` |

13번 카드의 글은 언어별 로고와 게임 안 문구 하나(`landmark.finish`)뿐이다. 새로 그린 그림은 없다.
온천 정원은 1월 1일 ~ 1월 31일에만 열린다.

## 언어 없는 파일 (`common/`)
- 사계절 정원 전경 1920×1280, 글자 · 버튼 없음: `spring_1~3`, `summer_1~3`, `autumn_1~3`, `winter_1~3`.
- 스토어 4 · 5 · 6번 재료 `s4_*`, `s5_*`, `s6_*`. 위쪽 정원 이름과 카드 창 글자는 한국어지만 스토어 틀이 잘라 내는 부분이라 모든 언어에 그대로 쓴다.

## 스토어 2 ~ 8번 다시 만들기
`s<번호>_` 를 떼면 `tool/promo/store/gen.py` 가 찾는 이름이 된다.
```
W=<작업 폴더>; P=docs/store/press/current-1.3.4; mkdir -p $W/cap
for f in $P/common/s[4-6]_*.png; do n=${f##*/}; cp $f $W/cap/${n#s?_}; done
for l in ko en ja es id vi de tr; do for f in $P/$l/s[2-8]_*.png; do n=${f##*/}; cp $f $W/cap/${l}_${n#s?_}; done; done
python3 tool/promo/store/gen.py $W --out $W/out      # --season winter --lang ko 처럼 좁힐 수 있다
```
6번의 8번째 카드(`s6_cd7`)는 레몬밤에서 **바닐라**로 바꿔 찍었다. 레몬밤은 아직 게임에 나오지 않은 친구다.
함께 바꿀 곳: `tool/promo/store/gen.py` 의 `CARD_SPRITES` 여덟 번째를 `pposong_winter_happy` 로,
아래쪽 친구 스티커 목록 `FRIENDS` 에서도 아직 안 나온 `bangul`(타임) · `porong`(레몬밤)을 뺀다.

## 다시 찍기
```
tool/promo/sync_preview.sh <작업 폴더>/app                                       # 지금 코드로 미리보기를 :8766 에 띄움
python3 tool/promo/press/jobs.py <폴더> ko en ja es id vi de tr common store-common > jobs.json
node tool/promo/press/shoot.js jobs.json 4
node tool/promo/press/card.js <폴더> ko en ja es id vi de tr                       # 13번 카드
python3 tool/promo/press/finish.py <폴더> docs/store/press/current-<버전>           # 크기 줄이기 + contact sheet
```
