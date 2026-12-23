# 4편: 바질의 첫 겨울옷

눈 오는 저녁, 추워하는 바질에게 민트가 찾아온다. 같이 겨울옷을 입고, 친구들이 모닥불 앞에 모인다. 28초, 컷 없이 한 장면.

## 제목
1. 바질의 첫 겨울옷
2. 눈 오는 날, 민트가 바질을 찾아왔어요

## 게시 설명
눈 오는 저녁, 바질은 아직 겨울옷이 없어요. 민트랑 같이 따뜻하게 입고 모닥불 앞에 모였어요.
오늘 하루도 따뜻하게 보내세요.

민트앤프렌즈는 안드로이드 힐링 머지 게임이에요. 무료 설치 (광고 · 인앱 구매 포함)
https://play.google.com/store/apps/details?id=io.github.graviton94.mintandfriends

#민트앤프렌즈 #힐링게임 #머지게임 #겨울 #인디게임

## 첫 댓글
모닥불 앞에서 제일 먼저 하고 싶은 건 뭐예요? 바질은 코코아부터래요.

## 참고
- 게임 안의 그림(친구, 겨울옷, 장식, 배경)으로 만든 이야기 영상이다. 게임 화면 녹화는 아니다.
- 나레이션 (구글 TTS, AI 목소리): A = 이야기꾼 한 목소리(Aoede, EP.1~3 과 같음), B = 민트(Leda) · 바질(Puck) 대사만 다른 목소리. 문장은 `tool/promo/episodes/kr04.json`.
- 게임 음악 · 효과음에 바람과 모닥불 소리를 더했다. 음악 크기는 처음부터 끝까지 같다.
- 겨울 이야기라 12월 말 ~ 2월에 올리기 좋다.

## 다시 만들기
1. 문장을 바꿨으면 Actions 의 Promo TTS 를 `langs=ko`, `voice=Aoede,Leda,Puck`, `sample=true` 로 돌린다 (kr04 문장만 만든다)
2. `node tool/promo/stage.js docs/store/videos/KR04-Outfit/scene.js v.mp4`
3. `python3 docs/store/videos/KR04-Outfit/sound.py 28 s.wav A` (또는 B)
4. `ffmpeg -i v.mp4 -i s.wav -c:v copy -c:a aac -b:a 192k -movflags +faststart -shortest KR04-Outfit-ko-A.mp4`
