# 4편: 민트랑 맞춰 입고 싶은 오리

바질이 민트를 따라 갈아입을 때마다 민트는 벌써 다음 옷. 마지막에는 다 같이 겨울옷을 맞춰 입는다.
옷장 화면은 넣지 않는다. 점수를 매기거나 누구를 깎아내리는 설정도 쓰지 않는다 (사용자 의견 12-23).

## 제목
1. 민트랑 맞춰 입고 싶은 오리
2. 한 발씩 늦는 오리의 옷 갈아입기

## 게시 설명
바질은 오늘 민트랑 옷을 맞춰 입고 싶었어요. 그런데 민트가 너무 빨라요!
누구랑 맞춰 입고 싶은지 댓글로 불러 주세요.

민트앤프렌즈는 안드로이드 힐링 머지 게임이에요. 무료 설치 (광고 · 인앱 구매 포함)
https://play.google.com/store/apps/details?id=io.github.graviton94.mintandfriends

#민트앤프렌즈 #힐링게임 #머지게임 #동물친구 #인디게임

## 첫 댓글
바질이 이제 다음 계절 옷도 미리 골라 놨대요. 다음엔 무슨 옷으로 맞출까요?

## 참고
- 게임 그림으로 만든 짧은 이야기 영상이다. 게임 화면 녹화는 없다.
- 나오는 옷은 모두 게임에 있는 옷이다. 나레이션 없음, 소리는 게임 안의 음악 · 효과음.

## 다시 만들기
1. `python3 tool/promo/motion.py docs/store/videos/KR04-Outfit/KR04.json ko <빈 폴더> <빈 폴더> <출력.mp4>`
2. `ffmpeg -i <출력.mp4> -c:v copy -af "volume=9dB,alimiter=limit=0.7:level=false" -c:a aac -b:a 192k -movflags +faststart KR04-Outfit-ko.mp4`
