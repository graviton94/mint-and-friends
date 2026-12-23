# 4편: 오늘 뭐 입히지?

온천(유튜브 예약 중)과 씨앗의 성장(EP.2)은 채널에 이미 있어서, 겹치지 않는 옷 입히기를 4편으로 했다.

## 제목
1. 이 중에 제일 귀여운 친구는?
2. 토끼 옷이 이렇게 많다고?

## 게시 설명
민트의 옷장을 열어 봤어요. 별빛 요정, 온천 가운, 정원의 왕 바질까지!
제일 귀여운 친구를 댓글에 번호로 알려 주세요.

민트앤프렌즈는 안드로이드 힐링 머지 게임이에요. 무료 설치 (광고 · 인앱 구매 포함)
https://play.google.com/store/apps/details?id=io.github.graviton94.mintandfriends

#민트앤프렌즈 #힐링게임 #머지게임 #동물친구 #인디게임

## 첫 댓글
저는 3번 꿀벌 세이지요! 여러분은 몇 번이에요?

## 참고
- 옷장 화면은 옷을 다 가진 테스트 세이브다. 실제로는 다이아(계절 한정 포함) · 패키지 · 재단장 선물로 모은다.
- 나레이션 없음. 소리는 게임 안의 배경음악 · 효과음.

## 다시 만들기
1. `tool/promo/sync_preview.sh <작업폴더>/app`
2. `PROMO_PAR=2 node tool/promo/record.js docs/store/videos/KR04-Outfit/KR04.json ko <작업폴더>/rec`
3. `python3 tool/promo/motion.py docs/store/videos/KR04-Outfit/KR04.json ko <작업폴더>/rec <빈 폴더> <출력.mp4>`
4. 소리 키우기: `ffmpeg -i <출력.mp4> -c:v copy -af "volume=10dB,alimiter=limit=0.7:level=false" -c:a aac -b:a 192k -movflags +faststart KR04-Outfit-ko.mp4`
