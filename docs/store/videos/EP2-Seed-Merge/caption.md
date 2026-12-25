# 2편: 씨앗 하나가 어디까지 자랄까? (독일어 · 터키어)

작은 씨앗을 합쳐 1단계부터 30단계까지 올라가고, 합친 것으로 친구를 돕고 정원을 꾸민다.

영상: `EP2-Seed-Merge-<언어>.mp4` (de tr, 1080×1920). 미리보기 그림: `EP2-Seed-Merge-<언어>-sheet.jpg`. ko en ja es 문장은 에피소드 파일에 있지만 완성본은 저장소에 없다 (id vi 문장은 없음).

## Deutsch (`de`)

**제목** (1번 추천)
1. Was wird aus diesem kleinen Samen?
2. Vom Samen bis zur letzten Stufe

**설명**
```
Zwei gleiche zusammen, fertig ist die nächste Stufe. Wie weit wächst ein kleiner Samen?
Erfülle Wünsche, sammle Sterne und schmücke deinen Garten.

Mint & Friends: ein gemütliches Idle-Spiel, in dem du deine Farm gestaltest (Android)
Kostenlos installieren (enthält Werbung und In-App-Käufe)
https://play.google.com/store/apps/details?id=io.github.graviton94.mintandfriends&referrer=utm_source%3Dyoutube%26utm_medium%3Dorganic_video%26utm_campaign%3Dep2_seedmerge_de

#MintAndFriends #GemütlicheSpiele #IdleSpiel #FarmSpiel #MergeSpiel
```

**첫 댓글**
```
Was hättest du auf der letzten Stufe erwartet?
```

## Türkçe (`tr`)

**제목** (1번 추천)
1. Bu minik tohum sonunda ne olur?
2. Bir tohum nereye kadar büyür?

**설명**
```
İki aynı öğeyi birleştir, bir üst seviyeye geçsin. Minik bir tohum nereye kadar büyür?
Arkadaşlarına yardım et, yıldızlarla bahçeni süsle.

Mint & Friends: çiftliğini süslediğin dinlendirici idle oyun (Android)
Ücretsiz yükle (reklam ve uygulama içi satın alma içerir)
https://play.google.com/store/apps/details?id=io.github.graviton94.mintandfriends&referrer=utm_source%3Dyoutube%26utm_medium%3Dorganic_video%26utm_campaign%3Dep2_seedmerge_tr

#MintAndFriends #RahatlatıcıOyun #IdleOyun #ÇiftlikOyunu #BirleştirmeOyunu
```

**첫 댓글**
```
Son seviyede ne çıkmasını beklerdin?
```

## 참고
- 나레이션은 구글 TTS, AI 목소리 Aoede.
- 링크 끝의 `utm_source` 는 올리는 곳에 맞게 바꾼다.

## 다시 만들기
1. `PROMO_PORT=8845 tool/promo/sync_preview.sh <작업폴더>` (포트를 안 주면 8766)
2. `PROMO_BASE=http://localhost:8845 PROMO_PAR=2 node tool/promo/record.js tool/promo/episodes/ep2.json <언어> <녹화폴더>/ep2`
3. `python3 tool/promo/motion.py tool/promo/episodes/ep2.json <언어> <녹화폴더> tool/promo/tts/Aoede EP2-Seed-Merge-<언어>.mp4`
