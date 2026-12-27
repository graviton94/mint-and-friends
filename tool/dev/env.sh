# 다른 스크립트가 불러 쓰는 공통 자리. 직접 실행하지 않는다.
R="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"          # 저장소
SDK="${FLUTTER_DIR:-$(dirname "$R")/sdk/flutter}"                # Flutter
T="${MINT_TMP:-/tmp/mint}"; mkdir -p "$T/shots"                  # 임시 결과 (커밋하지 않는다)
export PATH="$SDK/bin:$PATH"
