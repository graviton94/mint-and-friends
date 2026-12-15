"""재단장 점검 (D-259, 읽기만): 재단장한 저장(회차 2 이상)의 숫자만. 이름 · uid 는 찍지 않는다.
CI 에서 ACCESS_TOKEN · PROJECT 로 실행 (remote-config.yml values=renewaudit)."""
import json, os, time, urllib.request

P, T = os.environ['PROJECT'], os.environ['ACCESS_TOKEN']
H = {'Authorization': f'Bearer {T}', 'x-goog-user-project': P}
now = time.time() * 1000
COIN_CELLS = 30  # GameConfig.coinCells (맨 아랫줄 6칸 = 보관 칸)


def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers=H)) as r:
        return json.load(r)


docs, tok = [], ''
while True:
    u = f'https://firestore.googleapis.com/v1/projects/{P}/databases/(default)/documents/users?pageSize=300' + (f'&pageToken={tok}' if tok else '')
    r = get(u)
    docs += r.get('documents', [])
    tok = r.get('nextPageToken')
    if not tok:
        break

n = 0
for d in docs:
    raw = d.get('fields', {}).get('data', {}).get('stringValue')
    if not raw:
        continue
    j = json.loads(raw)
    if (j.get('renew') or 1) < 2:
        continue
    n += 1
    upd = time.mktime(time.strptime(d['updateTime'][:19], '%Y-%m-%dT%H:%M:%S')) * 1000
    st = j.get('stats') or {}
    board = j.get('board') or []
    def item(x):
        return f"{x.get('c')}{x.get('l')}" if isinstance(x, dict) else '-'
    vault_items = [item(board[i]) for i in range(COIN_CELLS, len(board)) if i < len(board) and board[i]]
    store = [item(x) for x in (j.get('store') or []) if x]
    print(f'\n== 저장 #{n}  (저장 {round((now - upd) / 3600000, 1)}시간 전, 앱 {j.get("updateSeen")})')
    print(f"  회차 {j.get('renew')}  Lv {j.get('level')}  구역 {j.get('area')} (최고 {j.get('areaBest')})  놓은 장식 {len(j.get('placed') or [])}")
    print(f"  별 {j.get('stars')}  코인 {j.get('coins')}  다이아 {j.get('gems')}  씨앗 {j.get('seeds')} (누적 {j.get('seedsT')}, 받은 몫 {j.get('seedsC')})")
    print(f"  누적 코인 {j.get('life')}  이번 회차 시작 {j.get('runStart')}  지금 수입 {j.get('earnRate')}")
    print(f"  강화 {j.get('up')}  계단 {j.get('bStep')}")
    print(f"  열린 칸 {len(j.get('cells') or [])}  보관 칸 {j.get('vault')}  보관 칸 아이템 {vault_items}  보관함 {store}")
    print(f"  랜드마크 {j.get('landmarks')}  친구 레벨 {j.get('friendLv')}  씨앗 강화 {j.get('perks')}")
    print(f"  통계 {st}")
    print(f"  최고 단계 {j.get('hi')}  정원 앨범 {[(g.get('r'), g.get('a'), len(g.get('p') or []), g.get('d')) for g in (j.get('gardens') or [])]}")
print(f'\n재단장한 저장 {n}개 / 전체 {len(docs)}개')
