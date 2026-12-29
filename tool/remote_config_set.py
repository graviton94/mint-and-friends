#!/usr/bin/env python3
"""Firebase 원격 설정 값 바꾸기 (CI 의 remote-config.yml 이 부른다).

사용: ACCESS_TOKEN=... PROJECT=... python3 tool/remote_config_set.py latest_version_code=1023 [키=값 ...]
- 앱이 아는 키(lib/game/tuning.dart)만 받는다. 기존 조건부 값 · 다른 키는 그대로 둔다.
- 바꾸기 전 값과 바꾼 뒤 값을 찍는다 (비밀 아님).
- 빈 값 · 숫자가 아닌 값 · 지금보다 낮은 버전 코드면 하나도 바꾸지 않고 오류로 끝난다. 이미 같은 값이면 게시하지 않는다.
- --dry-run: 검사만 하고 게시하지 않는다. --allow-lower: 버전 코드를 일부러 낮출 때만.
"""
import json
import math
import os
import re
import sys
import urllib.request

ALLOWED = {
    'latest_version_code', 'min_version_code', 'order_quota_per_friend',
    'energy_regen_seconds', 'energy_ad_amount', 'refill_base', 'refill_step', 'refill_max',
    'rescue_chance', 'easy_order_chance', 'order_level_shift', 'big_order_stars', 'market_price_base', 'area_star_scale', 'path_scale', 'order_quota_cap', 'quota_ad_energy',
    'coin_scale', 'seed_income', 'seed_coin_base', 'area_orchard_open', 'area_orchard_invite',
    'area_mushroom_forest_open', 'area_mushroom_forest_invite', 'area_cloud_garden_open', 'area_cloud_garden_invite',
    'area_bamboo_garden_open', 'area_bamboo_garden_invite', 'area_candy_village_open', 'area_candy_village_invite',
    'area_hot_spring_open', 'area_hot_spring_invite',
    'area_mushroom_forest_day', 'area_cloud_garden_day', 'area_bamboo_garden_day', 'area_candy_village_day', 'area_hot_spring_day', 'bloom_stars',
    'bed_share', 'trip_open', 'trip_cost_hours', 'trip_coin_return', 'trip_popular_mask', 'trip_popular_shift',
    'trip_postcard_every', 'trip_popular_postcards', 'trip_cards_per_week', 'trip_postcards_per_card',
}

VERSION_KEYS = {'latest_version_code', 'min_version_code'}


class BadValue(Exception):
    pass


def parse(args):
    """키=값 목록을 검사한다. 하나라도 이상하면 BadValue (네트워크에 가기 전에 멈춘다)."""
    pairs = {}
    for a in args:
        k, eq, v = a.partition('=')
        if not eq:
            raise BadValue(f'키=값 형식이 아닙니다: {a!r}')
        if k not in ALLOWED:
            raise BadValue(f'모르는 키입니다: {k!r}')
        if v == '':
            raise BadValue(f'{k} 의 값이 비어 있습니다 (앞 단계에서 값을 못 받았는지 확인)')
        if k in VERSION_KEYS:
            if not re.fullmatch(r'[1-9][0-9]{0,8}', v):
                raise BadValue(f'{k} 는 버전 코드(양의 정수)여야 합니다: {v!r}')
        else:
            try:
                good = math.isfinite(float(v))
            except ValueError:
                good = False
            if not good:
                raise BadValue(f'{k} 는 숫자여야 합니다: {v!r}')
        pairs[k] = v
    if not pairs:
        raise BadValue('바꿀 값이 없습니다')
    return pairs


def plan(params, pairs, allow_lower=False):
    """지금 값과 비교해 실제로 바뀌는 것만 돌려준다. 버전 코드가 뒤로 가면 BadValue."""
    changes = {}
    for k, v in pairs.items():
        old = params.get(k, {}).get('defaultValue', {}).get('value')
        if k in VERSION_KEYS and old not in (None, '') and not allow_lower:
            try:
                lower = float(v) < float(old)
            except ValueError:
                raise BadValue(f'{k} 의 지금 값이 숫자가 아닙니다: {old!r}')
            if lower:
                raise BadValue(f'{k}: 지금 값 {old} 보다 낮은 {v} 로는 바꾸지 않습니다 (일부러라면 --allow-lower)')
        if old != v:
            changes[k] = (old, v)
    return changes


def show(tpl):
    params = tpl.get('parameters', {})
    print('template version', tpl.get('version', {}).get('versionNumber'))
    for k in sorted(ALLOWED):
        p = params.get(k)
        if p is None:
            print(f'{k}: (서버 값 없음 → 앱 기본값)')
            continue
        cond = {c: v.get('value') for c, v in p.get('conditionalValues', {}).items()}
        print(f"{k}: {p.get('defaultValue', {}).get('value')}" + (f' 조건부 {cond}' if cond else ''))


def run(argv):
    flags = {a for a in argv if a.startswith('--')}
    if flags - {'--dry-run', '--allow-lower'}:
        raise BadValue(f'모르는 옵션입니다: {sorted(flags)}')
    args = [a for a in argv if not a.startswith('--')]
    # show: 읽기만 한다 (앱이 아는 키의 서버 값 · 조건부 값). 아무것도 게시하지 않는다.
    pairs = None if args == ['show'] else parse(args)

    token, project = os.environ['ACCESS_TOKEN'], os.environ['PROJECT']
    url = f'https://firebaseremoteconfig.googleapis.com/v1/projects/{project}/remoteConfig'
    req = urllib.request.Request(url, headers={'Authorization': f'Bearer {token}', 'Accept-Encoding': 'identity'})
    with urllib.request.urlopen(req) as r:
        etag = r.headers.get('ETag') or '*'  # 아직 게시한 적 없으면 ETag 가 없다
        tpl = json.load(r)
    if pairs is None:
        return show(tpl)

    params = tpl.setdefault('parameters', {})
    changes = plan(params, pairs, '--allow-lower' in flags)
    for k in pairs:
        if k not in changes:
            print(f'{k}: 이미 {pairs[k]} (그대로)')
    for k, (old, v) in changes.items():
        print(f'{k}: {old} -> {v}')
    if not changes:
        return print('바뀐 값이 없어 게시하지 않습니다')
    if '--dry-run' in flags:
        return print('dry run: 검사만 했고 게시하지 않았습니다')
    for k, (_, v) in changes.items():
        p = params.setdefault(k, {})
        p['defaultValue'] = {'value': v}
        p['valueType'] = 'NUMBER'
    put = urllib.request.Request(url, data=json.dumps(tpl).encode(), method='PUT', headers={
        'Authorization': f'Bearer {token}',
        'Content-Type': 'application/json; UTF-8',
        'If-Match': etag,
    })
    with urllib.request.urlopen(put) as r:
        print('published version', json.load(r).get('version', {}).get('versionNumber'))


if __name__ == '__main__':
    try:
        run(sys.argv[1:])
    except BadValue as e:
        print(f'::error::원격 설정을 바꾸지 않았습니다. {e}')
        sys.exit(1)
