# 개발 도구

결과는 모두 `$MINT_TMP`(없으면 `/tmp/mint`)에 생긴다. 커밋하지 않는다.

| 할 일 | 명령 |
|---|---|
| 새 컨테이너 준비 (Flutter 등) | `tool/dev/setup.sh` |
| 지금 코드로 미리보기 띄우기 (약 2분) | `tool/dev/preview.sh` → http://localhost:8863 |
| 사진 찍기 (넷씩 함께) | `node tool/dev/shoot.js "이름\|주소\|360x800\|ko" …` |
| 사진 이어 붙이기 | `python3 tool/dev/sheet.py 결과.png a b c` |
| 정원 위 자리 눈금 | `python3 tool/dev/sheet.py --grid 결과.png a b c` |
| 전체 시험 / 줄바꿈 시험 / 고른 시험 | `tool/dev/test.sh all` / `wrap` / `test/….dart` |
| GitHub 자동 작업 | `tool/dev/wf.sh run remote-config.yml values=show`, `tool/dev/wf.sh wait aab.yml "passed\|error"` |
| 경제 시뮬레이션 | `tool/dev/sim.sh <이름> <A,B,C> <씨앗 수> <날 수>` |
| 서버에 넣을 경제 값 시험 | `tool/dev/sim_econ.sh 90 "up_growth_autoMerge=1.62"` (네 유형, 약 1분 반) |
| 이벤트 이야기 영상 | `tool/promo/events/make.sh onsen` |

## 미리보기 주소
장면은 `s=` 로 고르고, 나머지는 `&` 로 더한다. 원본: `tool/promo/preview/main_preview.dart` (새 장면도 여기에).

- 자주 쓰는 값: `now=2027-01-05`(날짜) · `ch=12`(몇 번째 정원까지) · `lm=30`(랜드마크 레벨) · `gv=3`(그 정원 화면 열기) · `beds=0..3|mix`(화단) · `lamp=1`(정원 패스 사용 중) · `stars=` · `ev=onsen`(이벤트) · `seed=1`(친구 자리 고정)
- 정원 통째로: `s=scene&ch=12&lv=30&lm=30&solo=1&beds=3&lamp=1&sv=<0~11 또는 1001~1012>` 를 `600x400` 으로
- 창: `pass` `shop` `stamp` `stampday` `conflict` `trip` `tripsend` `tripgo` `levelup` `welcome` `renew` `settings` `share` `evhome` `evfull` `evgarden` `fieldhome` `photo` `visit` `mailbox` `book`
- 끝까지 가는 길 (1.4.0): `s=fin&k=wait|soon|flower|pour|ready|credits|end|seeds|helper|fxbuy|home|mochi|basket|mbook|mup`(뒤 넷은 떡, `ch=10` 부터) + `n=`(물 준 횟수) · `own=1`(배경 효과 켬) · `sea=1`(계절 효과 켬) · `at=0..1`(만든 사람들 자리)
- 화면 꾸미기: `skin=flower` · `ring=vine` · `dress=all`(모두 받음) · `wear=danbi:lab,porong:wind`(옷 입힘), 창은 `s=dress&tab=0|1` · `s=dressgift&k=set:pond|outfit:danbi:lab` · `s=avatar`, 받는 순간은 `s=home&dressev=ring:vine`
- 둘째 날에 열리는 메뉴: `s=home&day=1`(설치한 날) · `s=home&day=2&intro=1`(첫 세트 소개 창) · `intro=2`(친구 소개 카드)
- 이야기: `s=talk&k=meet:1`, `s=press&p=talk&k=ev:onsen:0`

## 알아 둘 것
- 시험이 도는 동안 `lib` · `assets` · `test` 를 고치지 않는다.
- 시험이 한꺼번에 `ink_sparkle.frag … Vulkan` 으로 실패하면 `build/unit_test_assets` 를 지우고 시험 하나를 먼저 돌린다.
- `gh` 는 `gh api` 만 된다 (GraphQL 막힘).
