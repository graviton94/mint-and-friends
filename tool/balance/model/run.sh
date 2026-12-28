#!/usr/bin/env bash
# 빠른 경제 모형 (D-432): 끝나는 날과 계수표. 값을 바꿔 보려면 four_a_day.json 을 고친다 (이름은 model.cpp 의 g("…")).
# 이벤트의 영향은 실제보다 크게 나온다. 고른 값은 꼭 tool/dev/sim.sh 로 1년을 돌려 확인한다.
set -eu; cd "$(dirname "$0")"
g++ -O2 -o model model.cpp; python3 coef.py; rm -f model
