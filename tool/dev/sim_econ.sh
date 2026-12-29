#!/usr/bin/env bash
# 서버에 넣을 경제 값을 먼저 시험한다 (D-444). 네 유형을 함께 돌려 지금 기준표(tool/balance/model_ref.json)와 견준다.
#   tool/dev/sim_econ.sh 90 "up_growth_autoMerge=1.62 star_step_last=0.009"     90일 (약 1분)
#   tool/dev/sim_econ.sh 365 "" --save                                          기준표 다시 만들기 (약 10분)
# 과수원 · 떡 · 달력 · 이벤트를 모두 켠 조건은 여기 한 곳에만 적는다. 하나라도 빠지면 결과가 틀린다 (사과가 빠진 채 잰 적이 있다).
set -eu; . "$(dirname "$0")/env.sh"; cd "$R"
D=${1:-90}; export SIM_RC="${2:-}"; O="$T/econ"; mkdir -p "$O"; rm -f "$O"/*.txt
export BALANCE_DAYS=$D BALANCE_SEEDS=1 SIM_RENEW=asap SIM_ORCHARD=2 SIM_QUOTA=4 SIM_FOREST=1 SIM_CLOUD=1 SIM_CH=12 \
  SIM_CAL=1 SIM_EV=1 SIM_TRIPUP=1 SIM_INCMAX=3 SIM_STAGEFX=1
for p in M L A F; do
  BALANCE_OUT="$O/$p.txt" BALANCE_PROFILES=$p nice flutter test --no-pub tool/balance/balance_sim_test.dart --plain-name profiles \
    >"$O/$p.log" 2>&1 & sleep 1
done
wait
for p in M L A F; do [ -s "$O/$p.txt" ] || { tail -15 "$O/$p.log"; exit 1; }; done
python3 tool/balance/model_ref.py ${3:-} M="$O/M.txt" L="$O/L.txt" A="$O/A.txt" F="$O/F.txt"
