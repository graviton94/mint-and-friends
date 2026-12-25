# 3편: 빈 땅이 정원이 되기까지 (독일어 · 터키어 올릴 글)

장면 · 시간은 `script-ko.md`. 다른 언어는 올릴 글이 이 폴더에 없다.

영상: `Garden-Story-<언어>.mp4` (de tr, 1080×1920). 미리보기 그림: `Garden-Story-<언어>-sheet.jpg`. 영상은 8개 언어 모두 있다.

## Deutsch (`de`)

**제목** (1번 추천)
1. Vom leeren Fleck zum eigenen Garten
2. Ein Garten, vier Jahreszeiten

**설명**
```
Aus einem leeren Fleck wird Stück für Stück dein eigener Garten. Und jede Jahreszeit bringt ihm ein neues Kleid.

Mint & Friends: ein gemütliches Idle-Spiel, in dem du deine Farm gestaltest (Android)
Kostenlos installieren (enthält Werbung und In-App-Käufe)
https://play.google.com/store/apps/details?id=io.github.graviton94.mintandfriends&referrer=utm_source%3Dyoutube%26utm_medium%3Dorganic_video%26utm_campaign%3Dep3_garden_de

#MintAndFriends #GemütlicheSpiele #IdleSpiel #FarmSpiel #Garten
```

**첫 댓글**
```
Welche Jahreszeit würdest du für deinen Garten wählen?
```

## Türkçe (`tr`)

**제목** (1번 추천)
1. Boş bir köşeden kendi bahçene
2. Bir bahçe, dört mevsim

**설명**
```
Boş bir köşe, birer birer yerleştirdiğin süslerle kendi bahçen oluyor. Üstelik her mevsim yenileniyor.

Mint & Friends: çiftliğini süslediğin dinlendirici idle oyun (Android)
Ücretsiz yükle (reklam ve uygulama içi satın alma içerir)
https://play.google.com/store/apps/details?id=io.github.graviton94.mintandfriends&referrer=utm_source%3Dyoutube%26utm_medium%3Dorganic_video%26utm_campaign%3Dep3_garden_tr

#MintAndFriends #RahatlatıcıOyun #IdleOyun #ÇiftlikOyunu #Bahçe
```

**첫 댓글**
```
Bahçen için hangi mevsimi seçerdin?
```

## 참고
- 나레이션은 구글 TTS, AI 목소리 Aoede.
- 링크 끝의 `utm_source` 는 올리는 곳에 맞게 바꾼다.

## 다시 만들기
1. `PROMO_PORT=8845 tool/promo/sync_preview.sh <작업폴더>` (포트를 안 주면 8766)
2. `PROMO_BASE=http://localhost:8845 PROMO_PAR=2 node tool/promo/record.js tool/promo/episodes/ep3.json <언어> <녹화폴더>/ep3`
3. `python3 tool/promo/motion.py tool/promo/episodes/ep3.json <언어> <녹화폴더> tool/promo/tts/Aoede Garden-Story-<언어>.mp4`
