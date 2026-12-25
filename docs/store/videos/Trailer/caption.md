# 공식 트레일러 (30초 16:9): 독일어 · 터키어 올릴 글

나레이션은 없다 (배경음과 효과음만). 게시는 홍보 담당이 한다.

## Deutsch (`de`)

**제목** (1번 추천)
1. Mint & Friends | Offizieller Trailer
2. Aus zwei Samen wird dein Garten | Mint & Friends

**설명**
```
Füg zwei Samen zusammen, lass Blumen wachsen und schmück deinen Garten durch Frühling, Sommer, Herbst und Winter.

Mint & Friends: ein gemütliches Idle-Spiel, in dem du deine Farm gestaltest (Android)
Kostenlos installieren (enthält Werbung und In-App-Käufe)
https://play.google.com/store/apps/details?id=io.github.graviton94.mintandfriends&referrer=utm_source%3Dyoutube%26utm_medium%3Dorganic_video%26utm_campaign%3Dtrailer_de

#MintAndFriends #GemütlicheSpiele #IdleSpiel #MergeSpiel
```

**첫 댓글**
```
In welcher Jahreszeit würdest du deinen Garten am liebsten schmücken?
```

## Türkçe (`tr`)

**제목** (1번 추천)
1. Mint & Friends | Resmi Fragman
2. İki minik tohumdan kendi bahçene | Mint & Friends

**설명**
```
İki tohumu birleştir, çiçekler büyüt ve bahçeni ilkbahar, yaz, sonbahar ve kış boyunca süsle.

Mint & Friends: çiftliğini süslediğin dinlendirici idle oyun (Android)
Ücretsiz yükle (reklam ve uygulama içi satın alma içerir)
https://play.google.com/store/apps/details?id=io.github.graviton94.mintandfriends&referrer=utm_source%3Dyoutube%26utm_medium%3Dorganic_video%26utm_campaign%3Dtrailer_tr

#MintAndFriends #RahatlatıcıOyun #IdleOyun #BirleştirmeOyunu
```

**첫 댓글**
```
Bahçeni en çok hangi mevsimde süslemek isterdin?
```

## 참고
- 영상: `Official-Trailer-<언어>.mp4` (de tr, 1920×1080, 30fps, 30초), 2초마다 한 장씩 모은 시트 `-sheet.jpg`. 원어민 확인은 아직 받지 않았다.
- 소리는 `Trailer-original-audio.m4a` 를 다시 인코딩하지 않고 그대로 붙였다.

## 다시 만들기
`python3 tool/promo/trailer/render.py <언어>`. 글은 `tool/promo/trailer/text.json`. ja · es · id · vi 는 최종본의 화면 글을 여기에 옮겨 적으면 같은 도구로 만들 수 있다. 로고는 `assets/art/title/logo_<언어>.webp`.

편집 원본이 없어 한국어 최종본에서 글 · 로고만 지우고 다시 쓴다. 글 뒤의 배경은 같은 배경을 쓰는 다른 장면과 영어판에서 가져온다.

한국어 · 영어판을 다시 만들어 원본과 900 프레임을 모두 대조한 결과 (100% 같지는 않다):
- 글 밖: 눈에 띄게 다른 화소가 프레임마다 0.0002% (ko) · 0.0007% (en) 이하. 남은 차이는 다시 압축해서 생긴 것이다.
- 글이 바뀌는 프레임 (92 · 330 · 516 · 577 · 638 · 699 · 762)과 화면이 겹쳐 바뀌는 구간이 같다. 소리는 똑같다.
- 글자는 새로 쓴 것이라 자리가 몇 픽셀, 알약 너비가 약 5픽셀까지 다르다.
- 여름 · 가을 · 겨울 장면에서 두 언어의 글이 모두 덮은 작은 자리는 원본에 없어서 둘레 색으로 매끈하게 메웠다.
