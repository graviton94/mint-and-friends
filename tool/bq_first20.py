"""첫 20분 이탈 분석 (CI 전용, 읽기만): GA BigQuery 내보내기 원본 이벤트로 새 기기마다 첫날 흐름을 본다.
사용: python3 tool/bq_first20.py [일수=45]
- 진짜 새 기기 = funnel_login_view 를 남긴 기기 (출시 전 보고서 봇은 자체 이벤트를 끈다, D-068)
- 기기 id 는 찍지 않는다. 나라는 한국 / 그 외로만 나눈다.
"""
import collections, os, sys, time
import google.auth
from google.auth.transport.requests import AuthorizedSession

DAYS = int(sys.argv[1]) if len(sys.argv) > 1 else 45
cred, project = google.auth.default(scopes=['https://www.googleapis.com/auth/cloud-platform',
                                            'https://www.googleapis.com/auth/analytics.readonly'])
s = AuthorizedSession(cred)
project = os.environ.get('PROJECT') or project
r = s.get(f'https://firebase.googleapis.com/v1beta1/projects/{project}/analyticsDetails')
if not r.ok:
    print('analyticsDetails', r.status_code, r.text[:300]); sys.exit(1)
prop = r.json()['analyticsProperty']['id']
DS = f'{project}.analytics_{prop}'

# 자동 이벤트(사람 행동이 아님)는 '마지막 행동' 에서 뺀다
AUTO = ('user_engagement', 'screen_view', 'session_start', 'first_open', 'app_remove', 'os_update',
        'app_update', 'app_clear_data', 'app_exception', 'firebase_campaign', 'update_check', 'daily_snapshot',
        'ad_impression', 'notification_receive', 'notification_dismiss')

SQL = f"""
WITH ev AS (
  SELECT user_pseudo_id u, geo.country c, event_name e, event_timestamp t,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_number') sn,
    (SELECT COALESCE(value.int_value, CAST(value.double_value AS INT64)) FROM UNNEST(event_params) WHERE key = 'level') lv,
    (SELECT COALESCE(value.int_value, SAFE_CAST(value.string_value AS INT64)) FROM UNNEST(event_params) WHERE key = 'step') step,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'firebase_screen') scr,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'engagement_time_msec') eng,
    CONCAT(IFNULL(traffic_source.source, '-'), '/', IFNULL(traffic_source.medium, '-')) tsrc,
    app_info.version ver, app_info.install_source src, device.mobile_model_name model, device.language lang
  FROM `{DS}.events_*`
  WHERE _TABLE_SUFFIX >= FORMAT_DATE('%Y%m%d', DATE_SUB(CURRENT_DATE(), INTERVAL {DAYS} DAY))
),
real AS (SELECT u, MIN(t) t0 FROM ev WHERE e = 'funnel_login_view' GROUP BY u),
x AS (SELECT ev.*, real.t0 FROM ev JOIN real USING (u))
SELECT u, ANY_VALUE(c) c, MIN(t0) t0, ANY_VALUE(ver) ver, ANY_VALUE(src) src, ANY_VALUE(model) model, ANY_VALUE(lang) lang,
  ARRAY_AGG(STRUCT(e, t, sn, lv, step, scr, eng) ORDER BY t LIMIT 4000) evs, ANY_VALUE(tsrc) tsrc
FROM x GROUP BY u
"""


def query(sql):
    r = s.post(f'https://bigquery.googleapis.com/bigquery/v2/projects/{project}/queries',
               json={'query': sql, 'useLegacySql': False, 'timeoutMs': 60000, 'maxResults': 100000})
    if not r.ok:
        print('query', r.status_code, r.text[:500]); sys.exit(1)
    j = r.json()
    job = j['jobReference']['jobId']
    loc = j['jobReference'].get('location')
    while not j.get('jobComplete'):
        time.sleep(2)
        j = s.get(f'https://bigquery.googleapis.com/bigquery/v2/projects/{project}/queries/{job}',
                  params={'location': loc, 'maxResults': 100000}).json()
    rows = list(j.get('rows', []))
    tok = j.get('pageToken')
    while tok:
        j = s.get(f'https://bigquery.googleapis.com/bigquery/v2/projects/{project}/queries/{job}',
                  params={'location': loc, 'pageToken': tok, 'maxResults': 100000}).json()
        rows += j.get('rows', [])
        tok = j.get('pageToken')
    return j['schema'], rows


schema, rows = query(SQL)
print(f'BigQuery {DS}, last {DAYS} days, real new devices {len(rows)}')


def val(v):
    return v.get('v') if isinstance(v, dict) else v


users = []
for row in rows:
    f = row['f']
    c, t0, ver, src, model, lang = val(f[1]), int(val(f[2])), val(f[3]), val(f[4]), val(f[5]), val(f[6])
    evs = []
    for item in val(f[7]) or []:
        g = val(item)['f']
        evs.append(dict(e=val(g[0]), t=int(val(g[1])), sn=int(val(g[2]) or 0) if val(g[2]) else None,
                        lv=int(val(g[3])) if val(g[3]) else None, step=int(val(g[4])) if val(g[4]) else None,
                        scr=val(g[5]), eng=int(val(g[6]) or 0)))
    users.append(dict(kr=c == 'South Korea', c=c or '?', t0=t0, ver=ver, src=src or '-', model=model or '-',
                      lang=lang or '-', evs=evs, tsrc=val(f[8]) or '-'))

DAY = 86400e6


def summarize(u):
    evs = [e for e in u['evs'] if e['t'] >= u['t0']]
    d0 = [e for e in evs if e['t'] < u['t0'] + DAY]
    # 첫 세션: 로그인 화면 뒤 30분 넘게 비면 끝
    first = []
    for e in d0:
        if first and e['t'] - first[-1]['t'] > 30 * 60e6:
            break
        first.append(e)
    mins = (first[-1]['t'] - u['t0']) / 60e6 if first else 0
    acts = [e for e in first if e['e'] not in AUTO]
    marks = [int(e['e'][12:-1]) for e in evs if e['e'].startswith('funnel_play_')]
    tut = max([int(e['e'][11:]) for e in evs if e['e'].startswith('funnel_tut_') and e['e'][11:].isdigit()], default=0)
    lv0 = max([e['lv'] or 0 for e in d0 if e['e'] == 'level_up'], default=1)
    empty = [e for e in first if e['e'] == 'energy_empty']
    back = any(DAY <= e['t'] - u['t0'] < 2 * DAY for e in evs)
    ever = any(e['t'] - u['t0'] >= DAY for e in evs)
    last = acts[-1]['e'] if acts else '-'
    last3 = ' > '.join(e['e'] for e in acts[-3:])
    scr = next((e['scr'] for e in reversed(first) if e['scr']), '-')
    return dict(mins=mins, play=max(marks, default=0), tut=tut, lv0=lv0, empty=len(empty),
                empty_at=(empty[0]['t'] - u['t0']) / 60e6 if empty else None, d1=back, ever=ever,
                last=last, last3=last3, scr=scr, n=len(acts), ver=u['ver'], src=u['src'], model=u['model'],
                lang=u['lang'], c=u['c'],
                human=lv0 > 1 or any(e['t'] - u['t0'] >= DAY for e in evs),
                merge=any(e['e'] == 'funnel_first_merge' for e in first),
                order=any(e['e'] == 'funnel_first_order' for e in first),
                shop=sum(e['e'] in ('shop_open', 'starter_view', 'offer_view') for e in first),
                ads=sum(e['e'] == 'ad_reward' for e in first))


for name, grp in (('한국', [u for u in users if u['kr']]), ('그 외', [u for u in users if not u['kr']])):
    ss = [summarize(u) for u in grp]
    if not ss:
        continue
    n = len(ss)
    print(f'\n==== {name}: 새 기기 {n}')
    print('  누적 플레이 분포 (funnel_play 최고):', dict(sorted(collections.Counter(x['play'] for x in ss).items())))
    print(f"  첫 합치기 {sum(x['merge'] for x in ss)} · 첫 부탁 {sum(x['order'] for x in ss)} · 튜토리얼 끝 {sum(x['tut'] == 99 for x in ss)}")
    print(f"  다음 날 돌아옴 {sum(x['d1'] for x in ss)} · 하루 뒤 언제든 {sum(x['ever'] for x in ss)}")
    em = [x for x in ss if x['empty']]
    print(f"  첫 세션 에너지 바닥 {len(em)}명, 바닥난 시각(분) 중앙값 "
          f"{sorted(x['empty_at'] for x in em)[len(em) // 2]:.1f}" if em else '  첫 세션 에너지 바닥 0명')
    print('  첫 세션 길이(분) 분포:', dict(sorted(collections.Counter(
        '<1' if x['mins'] < 1 else '1-5' if x['mins'] < 5 else '5-10' if x['mins'] < 10 else '10-20' if x['mins'] < 20
        else '20-40' if x['mins'] < 40 else '40+' for x in ss).items())))
    print('  튜토리얼 최고 단계:', dict(sorted(collections.Counter(x['tut'] for x in ss).items())))
    print('  첫날 최고 레벨:', dict(sorted(collections.Counter(x['lv0'] for x in ss).items())))
    print('  첫 세션 마지막 행동 (많은 순):')
    for k, v in collections.Counter(x['last'] for x in ss).most_common(15):
        print(f'    {v:>3}  {k}')
    mid = [x for x in ss if 5 <= x['mins'] < 30 and not x['ever']]
    print(f'  -- 5~30분 하고 다시 안 온 {len(mid)}명: 마지막 행동 3개 · 레벨 · 에너지 바닥 · 상점 · 광고 · 마지막 화면')
    for x in sorted(mid, key=lambda x: x['mins']):
        print(f"    {x['mins']:5.1f}분 Lv{x['lv0']} tut{x['tut']} 바닥{x['empty']} 상점{x['shop']} 광고{x['ads']} "
              f"v{x['ver']} {x['src']} {x['model']} {x['lang']} {x['c']} | {x['last3']}")
    print('  설치 경로:', dict(collections.Counter(x['src'] for x in ss).most_common()))
    print('  기기 모델 (많은 순):', collections.Counter(x['model'] for x in ss).most_common(12))
    hs = [x for x in ss if x['human']]
    print(f"  -- 사람으로 보이는 기기 (첫날 Lv2 이상 또는 다음 날 이후 다시 옴) {len(hs)}명: D1 {sum(x['d1'] for x in hs)}, "
          f"하루 뒤 언제든 {sum(x['ever'] for x in hs)}, 첫 세션 에너지 바닥 {sum(x['empty'] > 0 for x in hs)}")
    for x in sorted(hs, key=lambda x: x['mins']):
        print(f"    {x['mins']:5.1f}분 Lv{x['lv0']} tut{x['tut']} 바닥{x['empty']}(@{x['empty_at'] or 0:.0f}분) 상점{x['shop']} "
              f"광고{x['ads']} D1{'O' if x['d1'] else 'x'} v{x['ver']} {x['src']} {x['c']} | {x['last3']}")


# ---- 코호트 리텐션 (봇 제외): 설치 주 · 버전별 D1 / D3 / D7
# 심사 봇 표시: 모델 이름이 비었거나 Play 사전 출시 보고서 기기(IN2025). 실제 데이터에서 Lv1 로 18분 메뉴만 누르던 기기들.
BOT_MODELS = {'', '-', None, 'IN2025'}
import datetime
now_us = max(e['t'] for u in users for e in u['evs']) if users else 0


def ret(u, n):
    return any(n * DAY <= e['t'] - u['t0'] < (n + 1) * DAY for e in u['evs'])


def row(label, grp):
    out = [f'{label:>12} n={len(grp):3d}']
    for n in (1, 3, 7):
        ok = [u for u in grp if now_us - u['t0'] >= (n + 1) * DAY]
        out.append(f'D{n} ' + (f'{sum(ret(u, n) for u in ok)}/{len(ok)}' if ok else '-'))
    return '  '.join(out)


print('\n==== 코호트 리텐션 (봇 제외, 실제 새 기기)')
humans = [u for u in users if u['model'] not in BOT_MODELS]
print(f'  봇으로 뺀 기기: {len(users) - len(humans)} / {len(users)}')
for name, grp in (('한국', [u for u in humans if u['kr']]), ('그 외', [u for u in humans if not u['kr']])):
    print(f'  -- {name}')
    print('   ', row('전체', grp))
    weeks = collections.defaultdict(list)
    vers = collections.defaultdict(list)
    for u in grp:
        d = datetime.datetime.utcfromtimestamp(u['t0'] / 1e6).date()
        weeks[(d - datetime.timedelta(days=d.weekday())).isoformat()].append(u)
        vers[u['ver']].append(u)
    for k in sorted(weeks):
        print('   ', row('주 ' + k[5:], weeks[k]))
    for k in sorted(vers, key=lambda v: [int(x) for x in v.split('.') if x.isdigit()]):
        print('   ', row('v' + k, vers[k]))


# ---- 첫 결제 깔때기 (봇 제외): 상점을 열고 → 상품을 보고 → 결제를 시작하고 → 끝낸 기기 수 (모든 날)
print('\n==== 첫 결제 깔때기 (봇 제외, 모든 날)')
for name, grp in (('한국', [u for u in humans if u['kr']]), ('그 외', [u for u in humans if not u['kr']])):
    def has(u, *names):
        return any(e['e'] in names for e in u['evs'])
    print(f"  {name} n={len(grp)}: 상점 {sum(has(u, 'shop_open') for u in grp)} · 패키지 봄 "
          f"{sum(has(u, 'starter_view') for u in grp)} · 묶음 봄 {sum(has(u, 'offer_view') for u in grp)} · "
          f"결제 시작 {sum(has(u, 'iap_begin') for u in grp)} · 취소 {sum(has(u, 'iap_cancel') for u in grp)} · "
          f"오류 {sum(has(u, 'iap_error') for u in grp)} · 결제 {sum(has(u, 'iap_purchase') for u in grp)}")


# ---- 약점 찾기 (봇 제외): 처음부터 어디서 줄어드나 · 며칠이나 하나 · 어떤 기능을 쓰나
print('\n==== 단계별 남은 사람 (봇 제외, 모든 날)')
STEPS = [('로그인 화면', 'funnel_login_view'), ('로그인', 'funnel_login_ok'), ('홈', 'funnel_home_view'),
         ('첫 바구니', 'funnel_first_spawn'), ('첫 합치기', 'funnel_first_merge'), ('첫 부탁', 'funnel_first_order'),
         ('튜토리얼 끝', 'funnel_tut_99'), ('첫 장식', 'decor_place'), ('친구 합류', 'friend_joined'),
         ('일기 한 장(앞마당 완성)', 'diary_page'), ('구역 완성', 'area_complete'), ('길 놓기', 'path_built')]
PLAY = [(f'{m}분', f'funnel_play_{m}m') for m in (1, 3, 5, 10, 20, 30, 60)]
USE = [('강화', 'upgrade_buy'), ('상점', 'shop_open'), ('광고 보상', 'ad_reward'), ('출석', 'checkin'), ('편지', 'friend_letter'),
       ('여행', 'trip_send'), ('이벤트', 'event_step'), ('이벤트 정원', 'event_decor'), ('공유 열기', 'share_open'),
       ('공유 끝', 'share_done'), ('초대 적용', 'invite_applied'), ('재단장', 'renew'), ('광고 없음', 'ad_unavailable'),
       ('에너지 바닥', 'energy_empty'), ('로그인 실패', 'login_fail'), ('앱 삭제', 'app_remove')]
# 첫 5분을 고친 1.2.2 (D-315, D-323) 부터 처음 시작한 사람은 따로 센다: 옛 버전 사람이 섞이면 이미 고친 문제가 또 보인다
def fixed(u):
    try:
        return tuple(int(x) for x in str(u['ver']).split('.')) >= (1, 2, 2)
    except ValueError:
        return False


for name, grp in (('전체', humans), ('한국', [u for u in humans if u['kr']]), ('그 외', [u for u in humans if not u['kr']]),
                  ('한국 · 1.2.2 부터', [u for u in humans if u['kr'] and fixed(u)]),
                  ('그 외 · 1.2.2 부터', [u for u in humans if not u['kr'] and fixed(u)])):
    sets = [{e['e'] for e in u['evs']} for u in grp]
    line = lambda xs: ' · '.join(f'{k} {sum(ev in s for s in sets)}' for k, ev in xs)
    print(f'  -- {name} {len(grp)}\n    {line(STEPS)}\n    플레이: {line(PLAY)}\n    기능: {line(USE)}')
    days = [len({int((e['t'] / 1e6 + 9 * 3600) // 86400) for e in u['evs'] if e['e'] not in AUTO}) for u in grp]
    print('    플레이한 날 수:', dict(sorted(collections.Counter(days).items())))
    print('    최고 레벨:', dict(sorted(collections.Counter(
        max([e['lv'] or 0 for e in u['evs']], default=0) for u in grp).items())))
    pop = [sum(e['e'] in ('starter_view', 'offer_view', 'milestone_open', 'shop_open') and e['t'] - u['t0'] < 600e6
               for e in u['evs']) for u in grp if 'funnel_first_merge' in {e['e'] for e in u['evs']}]
    print('    첫 10분 상점 · 상품 화면 수 (합치기까지 한 사람):', sorted(pop))
print('  -- 앱을 지운 사람: 설치 뒤 시간')
print('    ', sorted(round((next(e['t'] for e in u['evs'] if e['e'] == 'app_remove') - u['t0']) / 3600e6, 1)
                   for u in humans if any(e['e'] == 'app_remove' for e in u['evs'])))


# ---- 떠난 사람마다 마지막 흐름 (봇 제외, 최근 3일 안에 켠 사람은 뺀다)
print('\n==== 떠난 사람의 흐름: 실제 플레이 분(화면이 켜진 시간) · 최고 레벨 · 켠 횟수 · 도달 단계 · 끝 행동 8개(직전 간격 초)')
gone = [u for u in humans if now_us - u['evs'][-1]['t'] > 3 * DAY]
print(f'  떠남 {len(gone)} / {len(humans)}')
print('  들어온 길:', dict(collections.Counter(u['tsrc'] for u in humans).most_common()))
reach = {ev: k for k, ev in STEPS}
for u in sorted(gone, key=lambda u: sum(e['eng'] for e in u['evs'])):
    evs = [e for e in u['evs'] if e['t'] >= u['t0']]
    acts = [e for e in evs if e['e'] not in AUTO and not e['e'].startswith('funnel_play_')]
    seen = {e['e'] for e in evs}
    far = next((k for k, ev in reversed(STEPS) if ev in seen), '-')
    tail = acts[-8:]
    base = acts[-9]['t'] if len(acts) > 8 else (tail[0]['t'] if tail else 0)
    out = []
    for e in tail:
        out.append(f"{e['e']}({(e['t'] - base) / 1e6:.0f})"); base = e['t']
    first = next((e['t'] for e in evs if e['e'] == 'funnel_first_spawn'), None)
    extra = [k for k, ev in (('삭제', 'app_remove'), ('오류', 'app_exception'), ('에너지0', 'energy_empty'),
                            ('로그인실패', 'login_fail')) if ev in seen]
    print(f"  {'한국' if u['kr'] else '그 외'} {sum(e['eng'] for e in evs) / 60000:5.1f}분 Lv{max([e['lv'] or 0 for e in evs], default=0)} "
          f"{len({e['sn'] for e in evs if e['sn']})}회 v{u['ver']} 첫바구니까지 {(first - u['t0']) / 1e6 if first else -1:.0f}초 "
          f"[{far}] {'·'.join(extra)} | {' > '.join(out)}")
