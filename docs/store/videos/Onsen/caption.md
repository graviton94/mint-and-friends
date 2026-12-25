# 눈꽃 온천 다과회 (1월 이벤트, 31.6초 9:16): 독일어 · 터키어 올릴 글

나머지 여섯 언어의 글은 `source/youtube_publish.json` 에 있다 (이미 예약된 영상, 바꾸지 않는다). 게시 · 예약은 홍보 담당이 한다.

## Deutsch (`de`)

**제목** (1번 추천)
1. Winter-Teefest im Onsen | Januar-Event in Mint & Friends
2. Draußen schneit es. Eine Tasse Tee?

**설명**
```
Ab dem 1. Januar lädt dich Mint zum Winter-Teefest im Onsen ein. Schaff drei von vier Tagesaufgaben und rück jeden Tag einen Schritt vor. Beim zwanzigsten Schritt bekommst du das Mini-Yuzu-Fußbad. Schau dir auch Mint in der flauschigen Onsen-Robe an.

Mint & Friends: ein gemütliches Idle-Spiel, in dem du deine Farm gestaltest (Android)
Kostenlos installieren (enthält Werbung und In-App-Käufe)
https://play.google.com/store/apps/details?id=io.github.graviton94.mintandfriends&referrer=utm_source%3Dyoutube%26utm_medium%3Dorganic_video%26utm_campaign%3Donsen_january_de

#MintAndFriends #GemütlicheSpiele #IdleSpiel #MergeSpiel #Winter
```

**첫 댓글**
```
Was trinkst du am liebsten, wenn es draußen schneit?
```

## Türkçe (`tr`)

**제목** (1번 추천)
1. Karlı Kaplıca Çay Partisi | Mint & Friends Ocak etkinliği
2. Karlı bir günde bir fincan sıcak çay?

**설명**
```
1 Ocak'tan itibaren Mint seni Karlı Kaplıca Çay Partisi'ne davet ediyor. Günün dört görevinden üçünü tamamla, her gün bir adım ilerle. Yirminci adımda Mini Yuzulu Ayak Banyosu senin. Mint'in yumuşacık Kaplıca Bornozu'na da bir bak.

Mint & Friends: çiftliğini süslediğin dinlendirici idle oyun (Android)
Ücretsiz yükle (reklam ve uygulama içi satın alma içerir)
https://play.google.com/store/apps/details?id=io.github.graviton94.mintandfriends&referrer=utm_source%3Dyoutube%26utm_medium%3Dorganic_video%26utm_campaign%3Donsen_january_tr

#MintAndFriends #RahatlatıcıOyun #IdleOyun #BirleştirmeOyunu #Kış
```

**첫 댓글**
```
Kar yağarken en çok ne içmeyi seversin?
```

## 참고
- 나레이션은 구글 TTS (AI 목소리 Aoede). 원어민 확인은 아직 받지 않았다.
- 실제 게임과 맞춘 숫자: 퀘스트 장면의 방문은 2번 (D-352). 먼저 만든 여섯 언어 영상에는 옛 숫자인 3번으로 나온다. `Snowy-Onsen-{ko,en,ja,es,vi,id}-v2.mp4` 가 2번으로 고친 판이다 (그 줄만 다르고 소리 · 길이 · 다른 화면은 같다. 베트남어는 확인 표시에 가리던 글도 줄였다). 올릴 때는 이 v2 를 쓴다. de · tr 은 처음부터 2번이다. 보상 장면의 별 · 코인은 예시다: 별은 다음 장식 값의 10% (최소 5), 코인은 1시간치 수입이라 사람마다 다르다. 여섯 언어의 별 5, de · tr 의 별 10 모두 실제로 나오는 값이다.

## 다시 만들기
`python3 tool/promo/onsen/render.py <언어>`. 글은 `tool/promo/episodes/onsen.json`, 제목 그림은 `tool/promo/onsen/title.py`. 한국어를 다시 만들어 대조한 결과는 948 프레임 가운데 943 이 같고, 나머지 5 (20.5초 겹침)는 눈에 보이지 않는 차이다. 소리는 똑같지 않다: 한국어 나레이션 원본이 없어 최종 영상에서 뽑아 맞췄다.

## 방문 숫자만 고치기 (3번 → 2번)
완성본 mp4 만 있으면 된다. 원본과 옛 글자가 맞지 않으면 만들지 않고 멈춘다.
```
mkdir -p /tmp/onsen_old && git archive 7acda52 assets/i18n assets/fonts assets/art | tar -x -C /tmp/onsen_old
ONSEN_ASSETS=/tmp/onsen_old ONSEN_NOTO=<NotoSansCJK-Bold.ttc> python3 tool/promo/onsen/fix_visit.py ja <완성본.mp4> docs/store/videos/Onsen/Snowy-Onsen-ja-v2.mp4
```
