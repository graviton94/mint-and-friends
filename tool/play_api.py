"""Google Play Developer API (CI 전용). 서비스 계정: GOOGLE_APPLICATION_CREDENTIALS.
사용: play_api.py check | upload <aab> <track> <versionName> [status] [fraction]
      | feature <season> [--apply] [--only=phoneScreenshots]  (docs/store/season/<season>/<lang>.png 를 언어별 그래픽 이미지로, --apply 없으면 확인만)
출시 노트는 assets/i18n/<lang>.json 의 patch.<versionName> 에서 가져온다."""
import base64, hashlib
import json, os, re, sys, time
import requests
import google.auth
from google.auth.transport.requests import AuthorizedSession
from requests.adapters import HTTPAdapter
from urllib3.util.retry import Retry

PKG = 'io.github.graviton94.mintandfriends'
API = f'https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{PKG}'
UP = f'https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/{PKG}'
cred, _ = google.auth.default(scopes=['https://www.googleapis.com/auth/androidpublisher'])
s = AuthorizedSession(cred)
# 구글 서버가 잠깐 못 받을 때(429 · 5xx) 다시: 두 번 보내도 결과가 같은 요청만 (올리기 · 확정 POST 는 빼고)
s.mount('https://androidpublisher.googleapis.com/', HTTPAdapter(max_retries=Retry(
    total=5, backoff_factor=2, status_forcelist=(429, 500, 502, 503, 504),
    allowed_methods=('GET', 'PUT', 'PATCH', 'DELETE'), raise_on_status=False)))


def ok(r):
    if r.status_code >= 300:
        print('HTTP', r.status_code, r.text[:800])
        sys.exit(1)
    return r.json() if r.content else {}


def check():
    e = ok(s.post(f'{API}/edits'))
    tracks = ok(s.get(f'{API}/edits/{e["id"]}/tracks'))
    for t in tracks.get('tracks', []):
        rel = [(r.get('status'), r.get('versionCodes'), r.get('userFraction')) for r in t.get('releases', [])]
        print('track', t['track'], rel)
    s.delete(f'{API}/edits/{e["id"]}')
    rv = s.get(f'{API}/reviews', params={'maxResults': 5})
    print('reviews', rv.status_code, len(rv.json().get('reviews', [])) if rv.ok else rv.text[:200])
    print('access ok')
    # App Check 진단 (D-288): Play 가 배포에 쓰는 서명 인증서 지문 (Firebase 에 등록된 SHA-256 과 맞아야 Play Integrity 가 통과)
    codes = sorted({c for t in tracks.get('tracks', []) for r in t.get('releases', []) for c in r.get('versionCodes', [])})
    if codes:
        g = s.get(f'{API}/generatedApks/{codes[-1]}')
        if g.ok:
            for k in g.json().get('generatedApks', []):
                h = k.get('certificateSha256Hash', '')
                print('signing', codes[-1], f'{h[:8]}…{h[-6:]}', len(h))
        else:
            print('signing HTTP', g.status_code, g.text[:300])


NOTE_LANG = {'ko': 'ko-KR', 'en': 'en-US', 'ja': 'ja-JP', 'es': 'es-419', 'id': 'id', 'vi': 'vi', 'de': 'de-DE', 'tr': 'tr-TR'}


def notes(version):
    out = []
    for l, code in NOTE_LANG.items():
        try:
            t = json.load(open(f'assets/i18n/{l}.json')).get(f'patch.{version}')
        except Exception:
            t = None
        if t:
            t = t.split('\n\n')[0]  # 선물 안내 문단은 빼고
            while len(t) > 500 and '\n' in t:  # Play 한도 500자: 줄 단위로 줄인다
                t = t.rsplit('\n', 1)[0]
            # 스페인어 등록정보는 세 곳: 하나만 쓰면 스페인 · 미국에서는 영어로 보인다
            for c in (['es-419', 'es-ES', 'es-US'] if l == 'es' else [code]):
                out.append({'language': c, 'text': t[:500]})
    return out


def upload(aab, track, version, status='completed', fraction=None):
    e = ok(s.post(f'{API}/edits'))['id']
    with open(aab, 'rb') as f:
        b = ok(s.post(f'{UP}/edits/{e}/bundles', params={'uploadType': 'media'},
                      data=f, headers={'Content-Type': 'application/octet-stream'}, timeout=900))
    code = b['versionCode']
    rel = {'versionCodes': [str(code)], 'status': status, 'name': f'{version} ({code})',
           'releaseNotes': notes(version)}
    if fraction:
        rel['userFraction'] = float(fraction)
    ok(s.put(f'{API}/edits/{e}/tracks/{track}', json={'track': track, 'releases': [rel]}))
    ok(s.post(f'{API}/edits/{e}:commit'))
    print(f'released {version} ({code}) to {track} status={status}')
    open('/tmp/play_code', 'w').write(str(code))


# 앱 언어 → Play 등록정보 언어 (등록돼 있는 것만 바꾼다)
FEATURE_LANG = {'ko': ['ko-KR'], 'en': ['en-US', 'en-GB'], 'ja': ['ja-JP'], 'es': ['es-419', 'es-ES', 'es-US']}


def feature(season, apply=False, only=None):
    """only: 이 종류만 바꾼다 (예: phoneScreenshots). 지금 스토어 것과 같은지 파일마다 찍는다."""
    from verify_season_assets import LOCALES, REQUIRED_LOCALES, verify_season

    # Validate the entire local bundle before calling Play. Never substitute old images.
    try:
        bundle = verify_season(season)
    except ValueError as exc:
        raise SystemExit(str(exc))
    e = ok(s.post(f'{API}/edits'))['id']
    committed = False
    try:
        have = {l['language'] for l in ok(s.get(f'{API}/edits/{e}/listings')).get('listings', [])}
        missing = REQUIRED_LOCALES - have
        if missing:
            raise SystemExit('Expected locale not present; no assets committed: ' + ', '.join(sorted(missing)))
        for lang, codes in LOCALES.items():
            for code in codes:
                if code not in have:
                    continue
                for image_type, inputs in bundle[lang].items():
                    images = ok(s.get(f'{API}/edits/{e}/listings/{code}/{image_type}')).get('images', [])
                    live = [i.get('sha256') for i in images]
                    if image_type != 'phoneScreenshots':  # 지금 스토어 그림 (비교용)
                        for i in images:
                            print(f"live {image_type} {code} {i.get('sha256')} {i.get('url')}")
                            if only == 'thumbs':  # 작은 그림을 로그로 (아무것도 바꾸지 않는다)
                                t = requests.get(i['url'] + '=w480-rj', timeout=60)
                                print(f'thumb {image_type} {code} {t.status_code} ' + base64.b64encode(t.content).decode())
                    mine = [hashlib.sha256(x.read_bytes()).hexdigest() for x in inputs]
                    print(f'{image_type} {code}: live {len(live)}, same ' + ''.join('=' if h in live else 'x' for h in mine))
                    if only and image_type != only:
                        continue
                    if live == mine:  # 지금 스토어 것과 같으면 다시 올리지 않는다
                        print(f'unchanged {image_type} {code}')
                        continue
                    print(('replace ' if apply else 'would replace ') + f'{image_type} {code}: ' + ', '.join(x.name for x in inputs))
                    if not apply:
                        continue
                    ok(s.delete(f'{API}/edits/{e}/listings/{code}/{image_type}'))
                    for path in inputs:
                        mime = 'image/jpeg' if path.suffix == '.jpg' else 'image/png'
                        with path.open('rb') as fh:
                            ok(s.post(
                                f'{UP}/edits/{e}/listings/{code}/{image_type}',
                                params={'uploadType': 'media'}, data=fh,
                                headers={'Content-Type': mime}, timeout=300,
                            ))
        if apply:
            ok(s.post(f'{API}/edits/{e}:commit'))
            committed = True
            print(f'validated season assets committed: {season}')
        else:
            print('dry run: nothing changed')
    finally:
        if not committed:
            s.delete(f'{API}/edits/{e}')


def listing_dump():
    """지금 스토어 등록정보(언어별 제목 · 짧은 · 자세한 설명)를 JSON 한 줄로 찍는다 (읽기만)."""
    e = ok(s.post(f'{API}/edits'))['id']
    cur = ok(s.get(f'{API}/edits/{e}/listings')).get('listings', [])
    out = {l['language']: {k: l.get(k, '') for k in ('title', 'shortDescription', 'fullDescription')} for l in cur}
    # 로그 가림(***)에 괄호가 먹히지 않게 base64 로
    import base64
    print('LISTING_B64 ' + base64.b64encode(json.dumps(out, ensure_ascii=False).encode()).decode())
    s.delete(f'{API}/edits/{e}')


def listing(apply=False):
    """docs/store/store.json 의 제목 · 짧은 설명 · 자세한 설명을 스토어 등록정보에 맞춘다 (--apply 없으면 확인만)."""
    store = json.load(open('docs/store/store.json'))
    e = ok(s.post(f'{API}/edits'))['id']
    cur = {l['language']: l for l in ok(s.get(f'{API}/edits/{e}/listings')).get('listings', [])}
    print('listings:', sorted(cur))
    changed = 0
    for L in store['langs']:
        base = L['code'].split('-')[0]
        codes = [c for c in FEATURE_LANG.get(base, [L['code']]) if c in cur] or [L['code']]
        want = {'title': L['title'], 'shortDescription': L['short'], 'fullDescription': L['full']}
        for code in codes:
            have = cur.get(code, {})
            diff = [k for k, v in want.items() if have.get(k) != v]
            if not diff:
                print(f'{code}: same')
                continue
            changed += 1
            print(f'{code}: {"update" if apply else "would update"} {diff}')
            for k in diff:
                old, new = have.get(k) or '', want[k]
                if k != 'fullDescription':
                    print(f'   {k}: {old!r} -> {new!r}')
                else:
                    import difflib
                    for d in difflib.unified_diff(old.splitlines(), new.splitlines(), lineterm='', n=0):
                        if d.startswith(('+', '-')) and not d.startswith(('+++', '---')):
                            print('   ' + d[:200])
            if apply:
                # 아직 없는 언어는 patch 가 404 를 낸다: put 으로 만든다
                if code in cur:
                    ok(s.patch(f'{API}/edits/{e}/listings/{code}', json=want))
                else:
                    ok(s.put(f'{API}/edits/{e}/listings/{code}', json={'language': code, **want}))
    if apply and changed:
        ok(s.post(f'{API}/edits/{e}:commit'))
        print(f'committed {changed} listings')
    else:
        s.delete(f'{API}/edits/{e}')
        print('nothing committed' if apply else 'dry run: nothing changed')


LISTING_LANG = {'en': 'en-US', 'ko': 'ko-KR', 'ja': 'ja-JP', 'es': 'es-419', 'id': 'id', 'vi': 'vi', 'de': 'de-DE', 'tr': 'tr-TR'}


def products(apply=False):
    """docs/store/store.json 의 관리형 제품(productText.oneTime) 중 Play 에 없는 것을 만든다 (D-116).
    새 게시 API (oneTimeProducts). 이미 있는 제품은 건드리지 않는다. --apply 없으면 확인만."""
    store = json.load(open('docs/store/store.json'))
    price = {p['id']: int(p['price'].replace('₩', '').replace(',', '')) for p in store['products']}
    have = {}
    token = None
    while True:
        r = s.get(f'{API}/oneTimeProducts', params={'pageSize': 100, **({'pageToken': token} if token else {})})
        if r.status_code >= 300:
            print('list failed', r.status_code, r.text[:800])
            sys.exit(1)
        j = r.json()
        for p in j.get('oneTimeProducts', []):
            have[p['productId']] = p
        token = j.get('nextPageToken')
        if not token:
            break
    print('have', sorted(have))
    if have:
        sample = have.get('gems_430') or next(iter(have.values()))
        po = (sample.get('purchaseOptions') or [{}])[0]
        cfgs = po.get('regionalPricingAndAvailabilityConfigs', [])
        print('sample', sample['productId'], 'options', [o.get('purchaseOptionId') for o in sample.get('purchaseOptions', [])],
              'state', po.get('state'), 'buy', po.get('buyOption'), 'regions', len(cfgs),
              'new', po.get('newRegionsConfig'), 'tax', sample.get('taxAndComplianceSettings'),
              'first', cfgs[:2])
    def activate(sku):
        body = {'requests': [{'activatePurchaseOptionRequest': {
            'packageName': PKG, 'productId': sku, 'purchaseOptionId': 'buy'}}]}
        for path in (f'{API}/oneTimeProducts/{sku}/purchaseOptions:batchUpdateStates',
                     f'{API}/onetimeproducts/{sku}/purchaseOptions:batchUpdateStates'):
            r = s.post(path, json=body)
            print('  activate', r.status_code, r.text[:300])
            if r.status_code < 300:
                return
        sys.exit(1)

    for sku, text in store['productText']['oneTime'].items():
        if sku in have:
            states = [o.get('state') for o in have[sku].get('purchaseOptions', [])]
            if 'ACTIVE' not in states:
                print('activate only', sku, states)
                if apply:
                    activate(sku)
            continue
        print('create', sku, price[sku])
        if not apply:
            continue
        conv = ok(s.post(f'{API}/pricing:convertRegionPrices',
                         json={'price': {'currencyCode': 'KRW', 'units': str(price[sku])}}))
        regions = [
            {'regionCode': rc, 'price': v['price'], 'availability': 'AVAILABLE'}
            for rc, v in conv.get('convertedRegionPrices', {}).items()
        ]
        other = conv.get('convertedOtherRegionsPrice', {})
        rv = (conv.get('regionVersion') or {}).get('version')
        print('  regions', len(regions), 'version', rv, 'keys', list(conv.keys()))
        body = {
            'packageName': PKG,
            'productId': sku,
            'listings': [
                {'languageCode': LISTING_LANG[l], 'title': t[0][:55], 'description': t[1][:200]}
                for l, t in text.items()
            ],
            'purchaseOptions': [{
                'purchaseOptionId': 'buy',
                'buyOption': {'legacyCompatible': True},
                'regionalPricingAndAvailabilityConfigs': regions,
                **({'newRegionsConfig': {
                    'usdPrice': other['usdPrice'], 'eurPrice': other['eurPrice'], 'availability': 'AVAILABLE',
                }} if other.get('usdPrice') else {}),
            }],
        }
        r = s.patch(f'{API}/onetimeproducts/{sku}', params={
            'allowMissing': 'true', 'regionsVersion.version': rv or '2025/03',
            'updateMask': 'listings,purchaseOptions',
        }, json=body)
        print('  patch', r.status_code, r.text[:500])
        if r.status_code >= 300:
            sys.exit(1)
        activate(sku)
    print('done' if apply else 'dry run: nothing changed')


REGION_FILE = 'docs/store/region_prices.json'


def region_rates():
    """물가 맞춤 비율 {나라: 퍼센트}. 없는 나라는 100 (환율 그대로)."""
    if not os.path.exists(REGION_FILE):
        return {}
    tiers = json.load(open(REGION_FILE))['tiers']
    return {rc: int(pct) for pct, codes in tiers.items() for rc in codes}


def regional(krw, rates, cache={}):
    """원화 값을 나라마다의 값으로: 비율만큼 낮춘 원화를 Play 가 환산 · 끝자리 정리한 값을 쓴다."""
    def conv(won):
        if won not in cache:
            cache[won] = ok(s.post(f'{API}/pricing:convertRegionPrices',
                                   json={'price': {'currencyCode': 'KRW', 'units': str(won)}}))
        return cache[won]
    base = conv(krw)
    out = {rc: v['price'] for rc, v in base['convertedRegionPrices'].items()}
    for rc, pct in rates.items():
        if rc in out:
            out[rc] = conv(round(krw * pct / 100))['convertedRegionPrices'][rc]['price']
    # Play 가 큰 단위로 반올림하는 돈: 상품끼리의 비율(할인율)이 틀어지므로 유효 숫자 두 자리로 직접 맞춘다
    fine = json.load(open(REGION_FILE)).get('fine', []) if os.path.exists(REGION_FILE) else []
    for rc in fine:
        if rc in out:
            v = amount(conv(79000)['convertedRegionPrices'][rc]['price']) / 79000 * krw * rates.get(rc, 100) / 100
            step = 10 ** max(0, len(str(int(v))) - 2)
            out[rc] = {'currencyCode': out[rc]['currencyCode'], 'units': str(int(v / step + 0.5) * step)}
    return out, base


def amount(p):
    return int(p.get('units', 0)) + p.get('nanos', 0) / 1e9


def store_krw():
    store = json.load(open('docs/store/store.json'))
    return {p['id']: int(re.search(r'₩([0-9,]+)', p['price'])[1].replace(',', '')) for p in store['products']}


def set_one_time(sku, want, apply, only=None):
    """only 가 있으면 그 나라들만 바꾼다 (다른 나라가 환율 차이로 흔들리지 않게)."""
    cur = ok(s.get(f'{API}/oneTimeProducts/{sku}'))
    opts = cur['purchaseOptions']
    if len(opts) != 1:
        print(sku, 'more than one purchase option: not changing'); sys.exit(1)
    o = opts[0]
    new, base = regional(want, region_rates())
    diff = []
    for c in o['regionalPricingAndAvailabilityConfigs']:
        n = new.get(c['regionCode']) if only is None or c['regionCode'] in only else None
        if n and (amount(n), n['currencyCode']) != (amount(c['price']), c['price']['currencyCode']):
            diff.append((c['regionCode'], amount(c['price']), amount(n), n['currencyCode']))
            c['price'] = n
    print(sku, o.get('state'), 'KRW', want, 'changes', len(diff))
    for rc, a, b, cur_code in diff:
        print(f'CHANGE {sku} {rc} {a:g} -> {b:g} {cur_code}')
    if not apply or not diff:
        return
    other = base.get('convertedOtherRegionsPrice', {})
    if only is None and o.get('newRegionsConfig') and other.get('usdPrice'):
        o['newRegionsConfig'].update(usdPrice=other['usdPrice'], eurPrice=other['eurPrice'])
    o.pop('state', None)
    ok(s.patch(f'{API}/onetimeproducts/{sku}', params={
        'regionsVersion.version': base['regionVersion']['version'], 'updateMask': 'purchaseOptions',
    }, json={'packageName': PKG, 'productId': sku, 'purchaseOptions': [o]}))
    back = ok(s.get(f'{API}/oneTimeProducts/{sku}'))['purchaseOptions'][0]
    print('now', back.get('state'), [(c['regionCode'], amount(c['price'])) for c in back['regionalPricingAndAvailabilityConfigs']
                                     if c['regionCode'] in ('KR', 'US', 'ID', 'VN')])


def product_price(sku, apply=False):
    """이미 있는 상품 하나의 값을 docs/store/store.json 과 물가 맞춤 비율(region_prices.json)에 맞춘다 (D-402 · D-458).
    글과 다른 상품은 그대로. --apply 없으면 확인만."""
    set_one_time(sku, store_krw()[sku], apply)
    print('done' if apply else 'dry run: nothing changed')


def region_apply(apply=False, only=None):
    """region_prices.json 에 있는 나라만, 모든 상품과 구독을 물가 맞춤 비율에 맞춘다 (D-458). 이미 구독 중인 사람의 값은 바뀌지 않는다 (새로 시작하는 사람부터).
    only 를 주면 그 나라들만 (환율이 움직여 다른 나라 값까지 조금씩 바뀌는 것을 막는다)."""
    krw, rates = store_krw(), region_rates()
    pick = set(only) if only else set(rates)
    for p in ok(s.get(f'{API}/oneTimeProducts', params={'pageSize': 100})).get('oneTimeProducts', []):
        if p['productId'] in krw:
            set_one_time(p['productId'], krw[p['productId']], apply, pick)
        else:
            print('skip', p['productId'], '(store.json 에 없음)')
    for p in ok(s.get(f'{API}/subscriptions')).get('subscriptions', []):
        want = krw.get(p['productId'])
        if want is None or len(p.get('basePlans', [])) != 1:
            print('skip', p['productId']); continue
        new, base = regional(want, rates)
        diff = []
        for c in p['basePlans'][0]['regionalConfigs']:
            n = new.get(c['regionCode']) if c['regionCode'] in pick else None
            if n and (amount(n), n['currencyCode']) != (amount(c['price']), c['price']['currencyCode']):
                diff.append((c['regionCode'], amount(c['price']), amount(n), n['currencyCode']))
                c['price'] = n
        print(p['productId'], 'KRW', want, 'changes', len(diff))
        for rc, a, b, cur_code in diff:
            print(f"CHANGE {p['productId']} {rc} {a:g} -> {b:g} {cur_code}")
        if apply and diff:
            for b in p['basePlans']:
                b.pop('state', None)
            ok(s.patch(f"{API}/subscriptions/{p['productId']}", params={
                'updateMask': 'basePlans', 'regionsVersion.version': base['regionVersion']['version'],
            }, json={'packageName': PKG, 'productId': p['productId'], 'basePlans': p['basePlans']}))
            print('now', p['productId'], 'ok')
    print('done' if apply else 'dry run: nothing changed')


def region_prices():
    """읽기만: 상품 · 구독의 지금 나라별 값 (한 줄에 한 나라). 물가 맞춤 값을 정할 때 본다."""
    def money(p):
        return f"{int(p.get('units', 0)) + p.get('nanos', 0) / 1e9:g}{p['currencyCode']}"
    table = {}
    for p in ok(s.get(f'{API}/oneTimeProducts', params={'pageSize': 100})).get('oneTimeProducts', []):
        for c in (p.get('purchaseOptions') or [{}])[0].get('regionalPricingAndAvailabilityConfigs', []):
            table.setdefault(c['regionCode'], {})[p['productId']] = money(c['price'])
    for p in ok(s.get(f'{API}/subscriptions')).get('subscriptions', []):
        for b in p.get('basePlans', []):
            for c in b.get('regionalConfigs', []):
                table.setdefault(c['regionCode'], {})[p['productId']] = money(c['price'])
    cols = sorted({k for r in table.values() for k in r})
    print('PRICES region ' + ' '.join(cols))
    for rc, r in sorted(table.items()):
        print('PRICES', rc, ' '.join(r.get(c, '-') for c in cols))


def product_texts(apply=False):
    """상품 · 구독의 이름 · 설명 · 혜택을 docs/store/store.json 과 맞춘다 (D-379). 가격과 다른 언어의 글은 그대로 둔다.
    --apply 없으면 무엇이 바뀌는지만 찍는다."""
    text = json.load(open('docs/store/store.json'))['productText']
    es = ['es-419', 'es-ES', 'es-US']
    def merge(old, want):  # 있는 언어는 다른 칸을 살려 고치고, 없는 언어는 더한다
        new = {x['languageCode']: dict(x) for x in old}
        for l, v in want.items():
            codes = [c for c in es if c in new] if l == 'es' else []
            for code in codes or [LISTING_LANG[l]]:
                new[code] = {**new.get(code, {'languageCode': code}), **v}
        return list(new.values())
    def push(name, path, old, want, pid):
        new = merge(old, want)
        before = {x['languageCode']: x for x in old}
        diff = [x for x in new if before.get(x['languageCode']) != x]
        for x in diff:
            b = before.get(x['languageCode'], {})
            print(('update ' if apply else 'would update ') + f"{name} {x['languageCode']}")
            for k, v in x.items():
                if b.get(k) != v:
                    print(f'   {k}: {b.get(k)!r} -> {v!r}')
        if not diff:
            print(name, 'same')
        elif apply:
            ok(s.patch(f'{API}/{path}/{pid}', params={'updateMask': 'listings', 'regionsVersion.version': '2025/03'},
                       json={'packageName': PKG, 'productId': pid, 'listings': new}))
    for p in ok(s.get(f'{API}/oneTimeProducts', params={'pageSize': 100})).get('oneTimeProducts', []):
        t = text['oneTime'].get(p['productId'])
        if t:
            push(p['productId'], 'onetimeproducts', p.get('listings', []),
                 {l: {'title': v[0][:55], 'description': v[1][:200]} for l, v in t.items()}, p['productId'])
    sub = text['subscription']
    for p in ok(s.get(f'{API}/subscriptions')).get('subscriptions', []):
        if p['productId'] == sub['productId']:
            push(p['productId'], 'subscriptions', p.get('listings', []),
                 {l: {'title': v['name'], 'benefits': v['benefits'], 'description': v['desc']} for l, v in sub.items() if l != 'productId'}, p['productId'])
    print('done' if apply else 'dry run: nothing changed')


def audit():
    """프로덕션 전 스토어 점검 (D-193). 읽기만 한다. 이메일 · 전화 값은 찍지 않고 있는지만."""
    store = json.load(open('docs/store/store.json'))
    e = ok(s.post(f'{API}/edits'))['id']
    try:
        d = ok(s.get(f'{API}/edits/{e}/details'))
        print('== details')
        print('  defaultLanguage', d.get('defaultLanguage'), '| website', d.get('contactWebsite'),
              '| email set', bool(d.get('contactEmail')), '| phone set', bool(d.get('contactPhone')))
        cur = {l['language']: l for l in ok(s.get(f'{API}/edits/{e}/listings')).get('listings', [])}
        print('== listings', sorted(cur))
        want = {L['code']: L for L in store['langs']}
        for code, l in sorted(cur.items()):
            base = code.split('-')[0]
            src = next((L for L in store['langs'] if L['code'].split('-')[0] == base), None)
            same = src and l.get('title') == src['title'] and l.get('shortDescription') == src['short'] \
                and l.get('fullDescription') == src['full']
            print(f"  {code}: title {len(l.get('title',''))}/30 {l.get('title')!r} | short {len(l.get('shortDescription',''))}/80"
                  f" | full {len(l.get('fullDescription',''))}/4000 | video {bool(l.get('video'))} | matches store.json {bool(same)}")
            print(f"     short: {l.get('shortDescription')!r}")
            imgs = []
            for t in ('icon', 'featureGraphic', 'phoneScreenshots', 'sevenInchScreenshots', 'tenInchScreenshots'):
                r = s.get(f'{API}/edits/{e}/listings/{code}/{t}')
                imgs.append(f"{t} {len(r.json().get('images', [])) if r.ok else r.status_code}")
            print('     images: ' + ', '.join(imgs))
        for code in want:
            if code not in cur:
                print('  MISSING listing', code)
        print('== tracks')
        for t in ok(s.get(f'{API}/edits/{e}/tracks')).get('tracks', []):
            rel = [(r.get('name'), r.get('status'), r.get('versionCodes'), r.get('userFraction')) for r in t.get('releases', [])]
            print('  ', t['track'], rel)
        r = s.get(f'{API}/edits/{e}/countryAvailability/production')
        if r.ok and r.content:
            j = r.json()
            print('== production countries', len(j.get('countries', [])), 'restOfWorld', j.get('restOfWorld'),
                  [c.get('countryCode') for c in j.get('countries', [])][:30])
        else:
            print('== production countries', r.status_code, r.text[:200])
        if not (r.ok and r.content):
            print('   (empty: 프로덕션 출시 전에는 비어 있음)')
    finally:
        s.delete(f'{API}/edits/{e}')
    print('== one-time products')
    have = {}
    token = None
    while True:
        r = s.get(f'{API}/oneTimeProducts', params={'pageSize': 100, **({'pageToken': token} if token else {})})
        if not r.ok:
            print('  list failed', r.status_code, r.text[:300]); break
        j = r.json()
        for p in j.get('oneTimeProducts', []):
            have[p['productId']] = p
        token = j.get('nextPageToken')
        if not token:
            break
    for sku, p in sorted(have.items()):
        po = (p.get('purchaseOptions') or [{}])[0]
        kr = next((c['price'] for c in po.get('regionalPricingAndAvailabilityConfigs', []) if c.get('regionCode') == 'KR'), None)
        print(f"  {sku}: state {[o.get('state') for o in p.get('purchaseOptions', [])]} | langs {sorted(x['languageCode'] for x in p.get('listings', []))}"
              f" | KR {kr and (kr.get('units'), kr.get('currencyCode'))} | regions {len(po.get('regionalPricingAndAvailabilityConfigs', []))}")
    print('== subscriptions')
    r = s.get(f'{API}/subscriptions')
    subs = r.json().get('subscriptions', []) if r.ok else []
    if not r.ok:
        print('  list failed', r.status_code, r.text[:300])
    for p in subs:
        print(f"  {p['productId']}: langs {sorted(x['languageCode'] for x in p.get('listings', []))}",
              [(b.get('basePlanId'), b.get('state'),
                next(((c['price'].get('units'), c['price'].get('currencyCode')) for c in b.get('regionalConfigs', []) if c.get('regionCode') == 'KR'), None),
                len(b.get('regionalConfigs', []))) for b in p.get('basePlans', [])])
    for p in subs:
        for x in p.get('listings', []):
            print('   ', x['languageCode'], '|', x.get('title'), '|', x.get('benefits'), '|', x.get('description'))
    code_ids = {p['id'] for p in store['products']}
    play_ids = set(have) | {p['productId'] for p in subs}
    print('== store.json vs Play: missing on Play', sorted(code_ids - play_ids), '| extra on Play', sorted(play_ids - code_ids))
    rv = s.get(f'{API}/reviews', params={'maxResults': 20})
    if rv.ok:
        rs = rv.json().get('reviews', [])
        print('== recent reviews', len(rs))
        for x in rs:
            c = (x.get('comments') or [{}])[0].get('userComment', {})
            print('  ', c.get('starRating'), c.get('reviewerLanguage'), (c.get('text') or '').strip()[:120].replace('\n', ' '))


def promote(src, dst):
    """src 트랙의 최신 출시(버전 코드 · 이름 · 출시 노트)를 dst 트랙에도 그대로 올린다 (D-205).
    정식과 비공개 테스트를 같은 빌드로 맞출 때. 커밋하면 Google 검토에 함께 들어간다."""
    e = ok(s.post(f'{API}/edits'))['id']
    rels = ok(s.get(f'{API}/edits/{e}/tracks/{src}')).get('releases', [])
    if not rels:
        raise SystemExit(f'{src} has no release')
    r = rels[0]
    rel = {'versionCodes': r['versionCodes'], 'status': 'completed', 'name': r.get('name', ''),
           'releaseNotes': r.get('releaseNotes', [])}
    ok(s.put(f'{API}/edits/{e}/tracks/{dst}', json={'track': dst, 'releases': [rel]}))
    ok(s.post(f'{API}/edits/{e}:commit'))
    print(f'promoted {rel["name"]} {rel["versionCodes"]} from {src} to {dst}')


def reviews():
    """최근 리뷰 전부 (Play API 는 최근 1주 안팎만 준다): id · 별점 · 언어 · 글 · 답글 여부."""
    out, token = [], None
    while True:
        params = {'maxResults': 100}
        if token:
            params['token'] = token
        r = ok(s.get(f'{API}/reviews', params=params))
        out += r.get('reviews', [])
        token = (r.get('tokenPagination') or {}).get('nextPageToken')
        if not token:
            break
    print('== reviews', len(out))
    for rv in out:
        cs = rv.get('comments', [])
        u = next((c['userComment'] for c in cs if 'userComment' in c), {})
        dev = next((c['developerComment'] for c in cs if 'developerComment' in c), None)
        print(json.dumps({'id': rv['reviewId'], 'stars': u.get('starRating'), 'lang': u.get('reviewerLanguage'),
                          'text': (u.get('text') or '').strip(), 'replied': bool(dev)}, ensure_ascii=False))


def reply(path):
    """path 의 {리뷰 id: 답글} 을 단다. 이미 답한 리뷰는 건너뛴다 (덮어쓰지 않음)."""
    want = json.load(open(path, encoding='utf-8'))
    for rid, text in want.items():
        rv = ok(s.get(f'{API}/reviews/{rid}'))
        if any('developerComment' in c for c in rv.get('comments', [])):
            print('skip (already replied)', rid)
            continue
        ok(s.post(f'{API}/reviews/{rid}:reply', json={'replyText': text[:350]}))
        print('replied', rid)


def add_sha():
    """App Check (D-288): Play 서명 키 SHA-256 을 Firebase 안드로이드 앱에 추가 (이미 있으면 그대로)."""
    e = ok(s.post(f'{API}/edits'))
    tracks = ok(s.get(f'{API}/edits/{e["id"]}/tracks'))
    s.delete(f'{API}/edits/{e["id"]}')
    codes = sorted({c for t in tracks.get('tracks', []) for r in t.get('releases', []) for c in r.get('versionCodes', [])})
    hashes = {k['certificateSha256Hash'].replace(':', '').lower() for k in ok(s.get(f'{API}/generatedApks/{codes[-1]}')).get('generatedApks', [])}
    fc, proj = google.auth.default(scopes=['https://www.googleapis.com/auth/cloud-platform'])
    fs = AuthorizedSession(fc)
    FB = f'https://firebase.googleapis.com/v1beta1/projects/{proj}'
    app = next(a for a in ok(fs.get(f'{FB}/androidApps')).get('apps', []) if a.get('packageName') == PKG)
    have = {c['shaHash'].lower() for c in ok(fs.get(f'{FB}/androidApps/{app["appId"]}/sha')).get('certificates', [])}
    for h in sorted(hashes):
        if len(h) != 64:
            print('skip odd hash length', len(h)); continue
        if h in have:
            print('already registered', h[:8]); continue
        r = ok(fs.post(f'{FB}/androidApps/{app["appId"]}/sha', json={'shaHash': h, 'certType': 'SHA_256'}))
        print('added SHA_256', h[:8], '…', h[-6:], r.get('certType'))


if __name__ == '__main__':
    if sys.argv[1] == 'addsha':
        add_sha(); sys.exit(0)
    if sys.argv[1] == 'audit':
        audit()
    elif sys.argv[1] == 'check':
        check()
    elif sys.argv[1] == 'listing' and '--dump' in sys.argv:
        listing_dump()
    elif sys.argv[1] == 'listing':
        listing('--apply' in sys.argv)
    elif sys.argv[1] == 'product-texts':
        product_texts('--apply' in sys.argv)
    elif sys.argv[1] == 'region-apply':
        only = [a for a in sys.argv[2:] if not a.startswith('--')]
        region_apply('--apply' in sys.argv, only[0].split(',') if only else None)
    elif sys.argv[1] == 'region-prices':
        region_prices()
    elif sys.argv[1] == 'product-price':
        product_price(sys.argv[2], '--apply' in sys.argv)
    elif sys.argv[1] == 'products':
        products('--apply' in sys.argv)
    elif sys.argv[1] == 'reviews':
        reviews()
    elif sys.argv[1] == 'reply':
        reply(sys.argv[2])
    elif sys.argv[1] == 'promote':
        promote(sys.argv[2], sys.argv[3])
    elif sys.argv[1] == 'feature':
        only = [a[7:] for a in sys.argv if a.startswith('--only=')]
        feature(sys.argv[2], '--apply' in sys.argv, only[0] if only else None)
    else:
        upload(*sys.argv[2:])
