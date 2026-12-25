# 1편: 정원사가 남긴 씨앗 상자 (독일어 · 터키어)

정원사가 떠난 뒤 남은 씨앗 상자와 민트, 그리고 이제 상자를 받는 사람은 당신.

영상: `EP1-Seed-Box-<언어>.mp4` (de tr, 1080×1920). 미리보기 그림: `EP1-Seed-Box-<언어>-sheet.jpg`. ko en ja es 문장은 에피소드 파일에 있지만 완성본은 저장소에 없다 (id vi 문장은 없음).

## Deutsch (`de`)

**제목** (1번 추천)
1. Auf wen hat diese Kiste gewartet?
2. Eine Samenkiste und ein leerer Garten

**설명**
```
Als die Gärtnerin ging, blieben Tagebuch und Samenkiste zurück. Und Mint, die diesen Ort nie vergessen hat.
Jetzt gehört die Kiste dir.

Mint & Friends: ein gemütliches Idle-Spiel, in dem du deine Farm gestaltest (Android)
Kostenlos installieren (enthält Werbung und In-App-Käufe)
https://play.google.com/store/apps/details?id=io.github.graviton94.mintandfriends&referrer=utm_source%3Dyoutube%26utm_medium%3Dorganic_video%26utm_campaign%3Dep1_seedbox_de

#MintAndFriends #GemütlicheSpiele #IdleSpiel #FarmSpiel #Garten
```

**첫 댓글**
```
Was würdest du als Erstes in den leeren Garten pflanzen?
```

## Türkçe (`tr`)

**제목** (1번 추천)
1. Bu kutu kimi bekliyordu?
2. Bir tohum kutusu ve bomboş bir bahçe

**설명**
```
Bahçıvan gidince eski bir günlük ve bir kutu tohum kaldı. Bir de burayı hiç unutmayan Mint.
Artık bu kutu senin.

Mint & Friends: çiftliğini süslediğin dinlendirici idle oyun (Android)
Ücretsiz yükle (reklam ve uygulama içi satın alma içerir)
https://play.google.com/store/apps/details?id=io.github.graviton94.mintandfriends&referrer=utm_source%3Dyoutube%26utm_medium%3Dorganic_video%26utm_campaign%3Dep1_seedbox_tr

#MintAndFriends #RahatlatıcıOyun #IdleOyun #ÇiftlikOyunu #Bahçe
```

**첫 댓글**
```
Bu boş bahçeye ilk ne ekerdin?
```

## 참고
- 나레이션은 구글 TTS, AI 목소리 Aoede.
- 링크 끝의 `utm_source` 는 올리는 곳에 맞게 바꾼다.

## 다시 만들기
1. `PROMO_PORT=8845 tool/promo/sync_preview.sh <작업폴더>` (포트를 안 주면 8766)
2. `PROMO_BASE=http://localhost:8845 PROMO_PAR=2 node tool/promo/record.js tool/promo/episodes/ep1.json <언어> <녹화폴더>/ep1`
3. `python3 tool/promo/motion.py tool/promo/episodes/ep1.json <언어> <녹화폴더> tool/promo/tts/Aoede EP1-Seed-Box-<언어>.mp4`
