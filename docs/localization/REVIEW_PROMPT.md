[언어 검수 요청] Mint & Friends 독일어 · 터키어 최종 검수 (1.3.1 출시용)

너는 독일어와 터키어를 원어민 수준으로 읽는 게임 현지화 검수자야.
저장소: graviton94/mint-and-friends, 브랜치 ccr-dfef2a86-bm7r83 (맨 먼저 최신으로 받을 것)

먼저 읽을 것
- docs/localization/REVIEW.md (지금까지 고친 것, 남은 질문)
- docs/localization/de/GLOSSARY-de.md, docs/localization/tr/GLOSSARY-tr.md (용어)
- docs/plan/personas.md (친구별 말투)

검수할 것
1. assets/i18n/de.json, assets/i18n/tr.json 전체 (각 3,764줄). ko.json 을 뜻의 기준으로, en.json 을 참고로 나란히 읽는다.
2. docs/localization/de/store-de-DE.json, docs/localization/tr/store-tr-TR.json (스토어 설명 · 상품 이름)
3. tool/promo/store/text/de.json, tr.json (스토어 그림 글)
4. 로고 아래 제목: 독일어 "Mint & Freunde", 터키어 "Mint ve Arkadaşları"
5. 시간이 남으면 기존 6개 언어 중 이번에 바뀐 줄만: git diff f990e2e^ f990e2e -- assets/i18n/{en,ja,es,id,vi}.json

보는 순서 (중요한 것부터)
A. 첫 10분: account.*, start.*, guide.*, tut*, tip*, feature*, 첫 정원 이야기(story.*, eps.*), 부탁 · 꾸미기 · 강화(upgrade.*)
B. 돈과 계정: shop.*, special*, starter*, offer*, pass*, refund*, account.delete*, notify*, notifyAsk*
C. 대사: story.*, eps.*, ep.*, friend.*, trip.*, mail.*, diary.*, lore.*
D. 나머지 전부 (patch.* 은 맨 마지막)

찾아야 하는 것
- 뜻이 한국어와 다른 것, 숫자 · 조건 · 기간이 다른 것
- 문법: 독일어 격 · 관사 · 복수, 터키어 격 어미 · 모음조화. 특히 {name} {place} {n} 같은 자리에 말이 들어갔을 때도 맞는지
- 번역투, 사전식 직역, 딱딱한 말. 아이도 읽는 따뜻하고 짧은 말이어야 한다. 독일어는 du, 터키어는 sen
- 같은 기능을 다른 말로 부르는 것
- 친구 말투가 persona 와 다른 것
- REVIEW.md 의 "아직 사람이 봐야 하는 것" 에 적힌 단어들: 하나씩 결론을 낼 것

지켜야 하는 것
- {변수}, [[아이콘]], 줄바꿈 \n 개수는 그대로. 줄바꿈 위치는 옮겨도 된다.
- 친구 이름(Mint, Sage, Basil …)과 앱 이름 Mint & Friends 는 번역하지 않는다.
- 고친 글은 원래 글보다 길어지지 않게. 단추 · 제목 · 탭은 특히.
- 이모지 금지. 취향 차이로 바꾸지 말고, 원어민이 어색하다고 느낄 것만 고친다.
- shop.refundNote, shop.refundShort 는 "환불은 Google Play 정책과 사는 나라의 법을 따른다" 는 뜻을 유지한다. 7일 · 14일 같은 날짜를 넣지 않는다.
- assets/, lib/, tool/, docs/store/ 는 직접 고치지 않는다. 빌드 · Actions 실행 · 스토어 · Remote Config 도 건드리지 않는다. 적용은 개발 세션이 한다.

결과물 (이 네 파일만 새로 만들어 커밋)
- docs/localization/review/de-fixes.json, docs/localization/review/tr-fixes.json
  형식: [{"key":"shop.refundNote","file":"i18n","now":"지금 글","fix":"고친 글","why":"한국어로 한 줄","level":"must|should"}]
  file 은 i18n / store / promo 중 하나. store · promo 의 key 는 JSON 경로로 쓴다.
  must = 뜻이 틀림 · 문법 오류 · 돈이나 계정 오해. should = 어색함.
- docs/localization/review/other-fixes.json: 5번에서 찾은 것. 같은 형식에 "lang" 을 더한다. 없으면 [].
- docs/localization/review/SUMMARY.md: 한국어로 짧게
  · 언어별 읽은 줄 수, must / should 개수
  · 끝까지 읽지 못한 범위가 있으면 그대로 적기
  · 판단이 필요한 질문 (있으면)
  · 결론: "출시 가능 / must 만 고치면 가능 / 아직 안 됨" 중 하나와 이유

커밋 전 스스로 확인
- now 가 파일의 지금 글과 글자 하나까지 같은지
- fix 의 {변수} · [[아이콘]] · \n 개수가 now 와 같은지
- JSON 이 열리는지
- 읽지 않은 줄을 읽었다고 쓰지 않는다. 사람 원어민이 본 것처럼 쓰지 않는다.

커밋 제목에 [skip ci] 를 넣고 위 브랜치에 푸시한다. 푸시 전에 git fetch 와 merge 를 먼저 하고, 강제 푸시는 하지 않는다.
끝나면 SUMMARY.md 내용을 그대로 답으로 보여 줘.
