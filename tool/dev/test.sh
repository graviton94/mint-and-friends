#!/usr/bin/env bash
# 시험을 나눠 함께 돌린다. 도는 동안 lib · assets · test 를 고치지 않는다.
#   tool/dev/test.sh all          전체 (둘로 나눠 5~9분, 코어 4개 기준)
#   tool/dev/test.sh wrap         줄바꿈 · 잘림 · 작은 글자, 8개 언어 (셋으로 나눠 2~3분)
#   tool/dev/test.sh test/d414_test.dart test/i18n_test.dart    고른 파일만
set -u; . "$(dirname "$0")/env.sh"; cd "$R"; L="$T/test"; mkdir -p "$L"
case "${1:?all | wrap | 파일}" in
  all) n=2 c=2; set -- ;;
  wrap) n=3 c=1; set -- test/wrap_test.dart ;;
  *) n=1 c=3 ;;
esac
[ -d build/unit_test_assets ] || flutter test --no-pub test/i18n_test.dart >/dev/null 2>&1  # 여럿이 한꺼번에 만들다 꼬이지 않게 먼저 한 번
pids=()
for ((i = 0; i < n; i++)); do nice flutter test --no-pub --concurrency=$c --total-shards=$n --shard-index=$i "$@" >"$L/$i.log" 2>&1 & pids+=($!); done
bad=0; for p in "${pids[@]}"; do wait "$p" || bad=1; done
for ((i = 0; i < n; i++)); do tail -n1 "$L/$i.log"; done
[ $bad = 0 ] && echo "통과" || { grep -ahE "\[E\]|잘림: |너무 작음|overflowed|Actual:" $(seq -f "$L/%.0f.log" 0 $((n - 1))) | sort -u | head -40; echo "실패 (기록: $L)"; }
exit $bad
