# 터키어 · 독일어 언어 모듈 키트 V2 (검수용 초안)

2026-12-24 · 기준 브랜치 `ccr-dfef2a86-bm7r83` · 원본 커밋 `f1baf78e09d503ae4803bedc736eccd0d306f194`.

| 파일 | 터키어 (tr / tr-TR) | 독일어 (de / de-DE) |
|---|---|---|
| 전체 인게임 문구 | [tr.json](tr/tr.json) | [de.json](de/de.json) |
| Play 등록 및 상품 문구 | [store-tr-TR.json](tr/store-tr-TR.json) | [store-de-DE.json](de/store-de-DE.json) |
| 스토어 원고 | [LISTING-tr-TR.md](tr/LISTING-tr-TR.md) | [LISTING-de-DE.md](de/LISTING-de-DE.md) |
| 스크린샷 2–8 문구 | [promo-store-text-tr.json](tr/promo-store-text-tr.json) | [promo-store-text-de.json](de/promo-store-text-de.json) |
| 1·2월 이벤트 문구 | [promo-event-tr.json](tr/promo-event-tr.json) | [promo-event-de.json](de/promo-event-de.json) |
| 4계절 표지/배너 문구 | [TR](tr/promo-season-text-tr.json) | [DE](de/promo-season-text-de.json) |
| 용어집 | [TR](tr/GLOSSARY-tr.md) | [DE](de/GLOSSARY-de.md) |
| 검증 | [qa-tr.json](tr/qa-tr.json) | [qa-de.json](de/qa-de.json) |

V2: v1 대비 TR 851개 + DE 482개 = 총 1,333개 문구 실질 수정. 시작 안내, 결제/환불/계정, 아이템, 정원/계절/여행/친구 대사, 신버전 패치, 고정 이름 및 수치 오류를 집중 교정했다. 원본 번역 기준에 이어 v2의 비교 기준은 6f28193fbb6f0495880bc771bcc0426d22203e23이다.

두 언어 각각 영어 기준 3,764개 문자열과 변수/아이콘 925개 출현을 보존했다. 구조적으로 누락·추가·빈 문자열·토큰 불일치·허용되지 않은 UI 이모지는 0건. 자동 번역+수동 교정으로 작성했으며 원어민 감수, 게임 실행, 레이아웃 검증은 아직 하지 않았다. 출시 가능한 번역이라고 판단하지 말 것.

## 개발 세션에 전달할 내용

**[복사해서 쓸 개발 세션 프롬프트](DEVELOPMENT_HANDOFF.md)** — 실기기 검수, 기존 6언어 회귀, 앱 적용, 시즌 자동 업로드 분리 및 출시 게이트.

- python3 docs/localization/verify_locale_kit.py: 키·변수·아이콘·줄바꿈·일회성 상품 ID·구독·스크린샷/계절 문구 구조 검사. 현재 원본에서 두 언어 통과.
- [실제 폰트 글리프 검사](font-coverage.json): Jua는 터키어·독일어 필수 글자 일부 누락. 기존 NunitoVi는 모든 언어권 액센트 지원; →/①②③ fallback 렌더 검수 필요. (D-376: 빠진 글자를 Jua 에 넣어 두 언어도 Jua 로 그린다)

## 개발 세션 적용 순서 (추후 별도 승인)
1. 최신 브랜치 fetch/merge 후 EN/KO 키 변경점 비교. 출시되지 않은 스토리와 상품/정원 명칭 포함 전체 번역을 원어민이 감수한다. 이름 및 용어 통일, 플레이어 호칭, 안내 및 대사, 개인정보/결제/구독 조건을 확인한다.
2. 감수한 `tr.json`, `de.json`을 `assets/i18n/`으로 복사한다. `lib/i18n/l10n.dart`의 지원 언어 목록에 `tr: Türkçe`, `de: Deutsch`를 추가하고 언어 선택/기기 언어/영어 fallback 및 앱 에셋 포함 여부를 검증한다. 기존 6언어는 보존한다.
3. `flutter test test/i18n_test.dart` 및 전체 테스트. 테스트 저장으로 튜토리얼, 부탁, 스토리, 상점, 재단장, 여행, 이벤트, 알림, 도감, 결제 안내를 확인한다. 실제 사용자 저장은 사용하지 않는다. 터키어 İ/ı/ş/ğ/ç/ö/ü, 독일어 ä/ö/ü/ß, 긴 라벨·단어 줄바꿈 확인. 실제 기기에서 언어 변경 후 재시작, 기본 언어 fallback, 자리표시자/아이콘, 다국어 알림 확인.
4. 각 `store-*.json`의 locale은 `docs/store/store.json`의 `langs`에, `productText`는 기존 동일 상품 ID의 언어 값으로 병합한다. 전체 객체 덮어쓰기 금지. Play에 실제 공개된 정원/시스템/상품 조건 확인 후 제목 30, 짧은 설명 80, 전체 설명 4000자 한도 재확인.
5. 각 스크린샷 문구를 `tool/promo/store/text/<lang>.json`으로 복사. 이벤트는 해당 월에 맞춰 `tool/promo/store/event.json`의 `dates`, `ribbon`, `badge`에 병합한다. `docs/PROMO_GUIDE.md` 기준으로 preview 새로 빌드 후 언어별 실제 화면, 로고, feature 이미지, 계절 이미지 1~8번을 별도 제작/검수한다. 기존 6개 언어 에셋과 적용 상태 보존.
6. 최신 출시 및 사용자 동의 후 공식 소개/개발일지, SNS, 영상, 스토어의 언어 확장 작업 별도 진행. 현재 패키지에 실제 새 스크린샷/로고/영상/사이트는 포함하지 않음.

이 커밋은 문서 및 번역 초안만 추가한다. 실제 게임 코드, Remote Config, Play 등록정보나 출시 상태, 라이브 세이브는 변경하지 않는다.
