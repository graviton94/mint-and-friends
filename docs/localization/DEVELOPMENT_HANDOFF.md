# 개발 세션에 전달할 프롬프트 (복사해서 사용)

민트앤프렌즈에 터키어·독일어를 기존 여섯 언어와 동일한 수준으로 통합할 준비를 해 주세요. 저장소 graviton94/mint-and-friends, 브랜치 ccr-dfef2a86-bm7r83. 먼저 최신 fetch + merge 후 docs/localization/TR_DE_KIT.md, docs/localization/tr/GLOSSARY-tr.md, docs/localization/de/GLOSSARY-de.md, docs/PROMO_GUIDE.md를 읽어 주세요.

**목표는 새 언어의 실제 앱 적용 및 테스트 빌드입니다. 프로덕션·Play Console·Remote Config·실사용자 데이터는 변경하지 말고, 검수 결과를 먼저 제출하세요.**

## 1. 번역 모듈 검증
- docs/localization/tr/tr.json, docs/localization/de/de.json은 2차 검수 초안입니다. v1 대비 TR 851개, DE 482개 문구 수정. 최신 EN/KO와 모든 키·빈값·중복·변수·아이콘 토큰·줄바꿈을 검사하세요. 초안 기준 3,764 문자열/925 토큰이지만 개발이 진행돼 원문이 바뀌면 키와 값 변경분을 보완하세요. 오래된 번역을 일괄 덮어쓰지 마세요.
- python3 docs/localization/verify_locale_kit.py 부터 실행하세요. 숫자/시간/레벨/비용/보상/구독 조건과 한글 원문 의미를 비교하세요. 원어민 검수는 아직 안 끝났습니다. 긴 대사·편지·여행 대사·도감, 스토리, 결제·환불·계정 안내를 특히 점검하세요. 미공개 스토리는 홍보물에 넣지 마세요.
- 정식 친구 이름 16개, 기술 ID·아이템 ID·이미지 ID 유지. Turkish sen, German du 호칭을 지향하고 용어집대로 UI·스토어·홍보 용어 통일.

## 2. 기존 앱에 두 언어 연결 (비프로덕션)
- 검수본을 assets/i18n/tr.json, assets/i18n/de.json으로 복사하고 lib/i18n/l10n.dart supported에 'tr': 'Türkçe', 'de': 'Deutsch' 추가. 기존 ko/en/ja/es/id/vi 및 영어 fallback 유지. lib/main.dart는 supportedLocales를 해당 목록에서 만들며 pubspec.yaml은 assets/i18n/을 이미 포함하므로 중복 등록하지 말 것.
- lib/ui/theme.dart languageFont/languageFontFallback, lib/ui/share_card.dart, lib/ui/start_screens.dart, 알림(lib/services/notify_service.dart), 언어 선택·지역별 시간/숫자·시스템 대화상자에 하드코딩된 지원 목록 점검. Android 시스템 문자열(android/app/src/main/res/values-*) 및 필요시 locale config 검증. 기존 언어 동작, 계정/저장 형식, 경제·보상 로직 유지.
- **실제 글꼴 검사 확인:** assets/fonts/Jua.ttf는 터키어 Ö/ö/ğ/İ/ı/Ş/ş, 독일어 Ä/Ö/ß/ä/ö 등을 지원하지 않습니다. assets/fonts/Nunito-Vietnamese.ttf (Flutter family NunitoVi)는 두 언어의 필수 액센트 글자를 모두 지원합니다. TR/DE 주 글꼴을 NunitoVi로 지정하거나 미감 일치 및 권리 검증된 대안 사용. →, ①②③은 Nunito에도 없으니 실제 fallback을 눈으로 검사하세요. 기존 6언어 분기 보존. 스토어 촬영·배너·공유카드도 동일 기준; font-coverage.json 참조.
- 지원 언어 자동 감지, 수동 전환, 앱 재시작 이후 유지, 지원하지 않는 기기 언어에서 영어 fallback을 테스트하세요. 실제 유저 세이브는 사용하지 마세요.

## 3. 실제 테스트 및 화면 검수
- flutter analyze, flutter test test/i18n_test.dart, 기존 언어 선택/preview 테스트 포함 flutter test 전체 실행. 신규 TR/DE 통합 테스트 추가. 가능한 환경에서 Android debug 또는 내부 검수 APK를 빌드하고 로컬 설치. Play 업로드 금지.
- 언어별 360×800 전후 및 넓은 폰 화면에서 타이틀/언어 선택/튜토리얼→첫 장식/합치기·부탁/장식 선택/강화/재단장/여행·복귀/의상/도감·일기·편지/이벤트/상점/구독·환불 안내/설정·계정 삭제 확인창(실제 삭제 금지)/알림/공유카드 확인. 유료 상품은 테스트 표시까지만, 실제 구매 금지.
- 언어별 12장 이상 실제 검수 화면 촬영, 깨짐·잘림·잘못된 대사를 기록하고 작은 범위 수정 후 검사. Turkish 모음 조화·고유명사 접사/대문자, German 긴 합성명사·복수/성·격, 날씨/시간/계절 및 변수 점검.
- 두 언어 원고의 정원 수·상품 혜택을 실제 검수 빌드와 대조. 원어민 검수와 결제·개인정보 문구의 현지 법적 검토 필요분을 별도 기록.

## 4. 스토어 및 홍보 자료 — 준비만
- docs/localization/<lang>/store-<locale>.json을 참조하여 docs/store/store.json의 langs 및 동일 상품 ID의 productText에 병합할 초안 준비. Play 언어 코드 tr-TR, de-DE (공식 https://support.google.com/googleplay/android-developer/answer/9844778?hl=en), 기존 기본 en-US 및 6언어·가격/기존 혜택 유지. 제목 30, 짧은 설명 80, 전체 설명 4000자 재검사.
- promo-store-text-<lang>.json, promo-event-<lang>.json, promo-season-text-<lang>.json을 참조해 실제 언어 화면 촬영. tool/promo/sync_preview.sh 최신 프리뷰 빌드 → tool/promo/store/capture.sh → gen.py --lang tr,de → 8장(표지+2~8), 1024×500 feature, 사계절 자료 준비. 게임 브랜드 Mint & Friends 유지, EN 공식 로고 사용 가능. 다른 언어 화면으로 대체하지 마세요.
- tool/store_feature.py TAG, tool/store_feature_season.py 계절 TAG, tool/store_cover_season.py ONLY/END(기본 TAG 인수도 평가돼 누락 키를 참조할 수 있음), tool/promo/store/banner.html T/F 맵, banner.js, gen.py FONT/언어 목록, tool/verify_season_assets.py 등의 언어/이미지 경로 검사. 실제 계절 및 윤년 확인. 4계절 문구/렌더 깨짐 검수.
- **현재 자동 Season release / Store season / Store listing / Store products workflow의 기존 6언어 운영 유지.** TR/DE 검수와 별도 승인 전 자동 업로드 대상에는 넣지 말 것. 실제 apply=true 금지. 필요할 경우 승인 후 apply=false 확인만 하고 Play 반영은 사장님 별도 승인. 불필요한 Actions 금지.
- 공식 소개/개발기/프레스킷/홍보 활동은 실제 새 언어 출시를 확인한 뒤 홍보 세션에서 진행합니다. 이번 작업으로 공개 사이트나 예약 영상 변경 없음.

## 5. 결과 및 승인 게이트
1. 최종 적용 파일/커밋 및 키·변수·문자 검사, 테스트 결과, 실제 화면을 언어별로 보고.
2. 수정 문구와 추가 키, 폰트 선택, 언어 전환, 기존 6언어 회귀 및 미검증 항목을 구분.
3. 원어민 감수 및 실제 UI 검수를 분리하여 보고하고 아직 남은 의미/법적/폰트 문제를 명시.
4. 스토어 원고·새 이미지·검증 결과를 따로 제시하고 기존 시즌 자동 업로드가 멈추지 않도록 확인.
5. 게임이 실제 두 언어를 지원하는 검수 빌드 확인 뒤 출시 계획 제안. 최소 검수 통과 전 배포 금지. 프로덕션 버전 번호, Remote Config, 출시 상태, 실사용자 저장, 승인되지 않은 비용·권리·약관 변경 금지. 실제 릴리스는 별도 승인.
