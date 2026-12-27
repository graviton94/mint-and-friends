#!/usr/bin/env bash
# 경제 시뮬레이션: tool/dev/sim.sh <이름> <프로필 A,B,C> <씨앗 수> <날 수>   (다른 설정은 SIM_… 환경 값: tool/balance/balance_sim_test.dart 위쪽)
# 1분쯤으로 끝나게 프로필 · 씨앗을 나눠 여럿 함께 돌린다.
set -eu; . "$(dirname "$0")/env.sh"; cd "$R"
export BALANCE_OUT="$T/sim_$1.txt" BALANCE_PROFILES="$2" BALANCE_SEEDS="$3" BALANCE_DAYS="$4"
nice flutter test --no-pub tool/balance/balance_sim_test.dart --plain-name profiles >"$T/sim_$1.log" 2>&1 || { tail -20 "$T/sim_$1.log"; exit 1; }
cat "$BALANCE_OUT"
