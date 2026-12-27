#!/usr/bin/env bash
# GitHub 자동 작업.
#   tool/dev/wf.sh run remote-config.yml values=show            시작하고 끝날 때까지 기다려 결과를 찍는다
#   tool/dev/wf.sh wait aab.yml "tests passed|error" [실행번호]   이미 도는 것을 기다린다 (둘째는 기록에서 찾을 말)
# 오래 걸리는 것(aab 20~25분, smoke 13분)은 뒤에서 돌린다. LOG='찾을 말' 로 run 의 기록도 거른다.
set -eu; G=repos/graviton94/mint-and-friends; B=ccr-dfef2a86-bm7r83; how=$1 wf=$2; shift 2
last() { gh api "$G/actions/workflows/$wf/runs?per_page=1" --jq '.workflow_runs[0].id // 0'; }
if [ "$how" = run ]; then
  old=$(last); a=(); for kv in "$@"; do a+=(-f "inputs[${kv%%=*}]=${kv#*=}"); done
  gh api -X POST "$G/actions/workflows/$wf/dispatches" -f ref=$B "${a[@]}"
  id=$old; while [ "$id" = "$old" ]; do sleep 4; id=$(last); done; pat="${LOG:-.}"
else pat="${1:-.}"; id="${2:-$(last)}"; fi
while [ "$(gh api "$G/actions/runs/$id" --jq .status)" != completed ]; do sleep 8; done
gh api "$G/actions/runs/$id" --jq '"\(.id) \(.conclusion) (실행 \(.run_number))"'
gh api "$G/actions/jobs/$(gh api "$G/actions/runs/$id/jobs" --jq '.jobs[0].id')/logs" | sed -E 's/^[0-9T:.Z-]+ //' | grep -E "$pat" | cut -c1-260 | tail -60
