#!/usr/bin/env python3
"""기사 · 프레스킷 원본의 촬영 목록을 만든다 (shoot.js 가 읽는 jobs.json).

사용: python3 tool/promo/press/jobs.py <저장 폴더> <언어... | common | store-common> > jobs.json
  ko en ja es id vi de tr : <저장 폴더>/<언어>/NN_topic.png (1080×1920) 와 스토어 재료 sN_*.png
  common                  : <저장 폴더>/common/ 글자 없는 정원 전경 (1920×1280)
  store-common            : <저장 폴더>/common/ 스토어 4 · 5 · 6번 재료
장면은 tool/promo/preview/press_scenes.dart, 스토어 재료 값은 tool/promo/store/capture.sh 와 같다.
"""
import json, sys

OUT, WHAT = sys.argv[1], sys.argv[2:]
EV = 'onsen'
F8 = 'bori,dubu,kwak,nabi,danpung,kongtteok,dotori,mochi'   # 공개된 친구 8 (캐모마일 제외)
F8W = 'bori,dubu,kwak,nabi,kongtteok,bogeul,pposong,danpung'
PHONE = dict(scale=2.5, w=432, h=768)    # 1080×1920
SMALL = dict(scale=3, w=360, h=640)      # 1080×1920, 스토어 틀(gen.py)이 자르는 좌표가 이 크기 기준
HILL = 'p=garden&a=3&cur=6&xr=0.22,0.64&cx=0.46&fr=' + F8
YARD = 'p=garden&a=0&cur=6&xr=0.20,0.66&cx=0.46&fr=' + F8
T4A = 5500   # 랜드마크를 세운 뒤 친구들이 모이는 순간까지 (ms)
jobs = []


def shot(path, q, acts, size):
    jobs.append(dict(out=f'{OUT}/{path}', q=q, acts=acts, **size))


def phone(l):
    def a(name, q, acts=None):
        shot(f'{l}/{name}.png', f'l={l}&s=press&seed=3&{q}', acts or [['wait', 12000]], PHONE)
    a('01_merge_board', 'p=play&a=1')
    # 시간을 멈추고 전달 말풍선을 누른 뒤 0.86초: 별이 별 칸으로 날아가는 순간
    a('02_deliver_stars', 'p=play&a=1', [['wait', 11500], ['freeze'], ['click', 95, 190], ['run', 860]])
    a('03_decor_window', 'p=decor&a=5&st=3&on=1,2,6,7&stars=2480')
    a('04b_landmark_done', 'p=done&a=5', [['wait', 11000], ['freeze'], ['call', '__build'], ['run', T4A], ['shot', f'{OUT}/{l}/04a_landmark_replay.png'], ['run', 9000]])
    a('05_starry_autumn_night', HILL + '&st=6&sky=night&of=autumn', [['wait', 16000]])
    a('06a_starry_winter_snow', HILL + '&st=3&sky=snow&of=winter')
    a('06b_yard_spring_day', YARD + '&st=4&sky=day&of=picnic')
    a('06c_yard_winter_night', YARD + '&st=3&sky=night&of=winter')
    a('07a_wardrobe', 'p=wear&a=3')
    a('07b_photo_studio', 'p=studio&a=4&of=picnic&at=0')
    a('08a_meet_basil', 'p=talk&k=meet:2', [['wait', 11000], ['calm'], ['click', 216, 300], ['wait', 4500]])
    a('08b_meet_sage', 'p=talk&k=meet:1')
    a('09_diary_first_page', 'p=diary&a=0', [['wait', 15000]])
    a('10_collection', 'p=book&a=5')
    a('11a_graduation_garden', 'p=field&a=5')
    a('11b_renewal_party', 'p=party&a=4', [['wait', 15000]])
    a('12a_trip', 'p=trip&a=5')
    a('12b_postcards', 'p=postcards&a=5')
    a('12c_photo_cards', 'p=cards&a=5')
    a(f'14_{EV}_notice', f'p=evnotice&a=3&ev={EV}')
    a(f'15_{EV}_quests', f'p=evquest&a=3&ev={EV}')
    a(f'16_{EV}_garden', f'p=evgarden&a=3&ev={EV}&of=winter&xr=0.27,0.73&cx=0.5&fr={F8}')
    # 스토어 2 · 3 · 7 · 8번 재료
    shot(f'{l}/s2_board.png', f'l={l}&s=main&site=board', [['wait', 12000]], SMALL)
    shot(f'{l}/s3_meet.png', f'l={l}&s=talk&k=meet:2', [['wait', 11000], ['calm'], ['click', 180, 250], ['wait', 4500]], SMALL)
    shot(f'{l}/s8_ev_{EV}.png', f'l={l}&s=main&ev={EV}&site=x', [['wait', 13000]], dict(SMALL, scale=2))
    for o in ('winter', 'picnic', 'summer', 'autumn'):
        shot(f'{l}/s7_pose_{o}.png', f'pd=1&af=0&l={l}&s=photo&at=3&po={o}',
             [['wait', 14000], ['calm'], ['click', 330, 415], ['wait', 2500], ['calm'], ['click', 225, 488], ['wait', 2500]], SMALL)
        shot(f'{l}/s7_card_{o}.png', f'pd=1&af=0&l={l}&s=photo&po={o}',
             [['wait', 14000], ['calm'], ['click', 180, 600], ['wait', 24000]], SMALL)


def common():
    pano = dict(scale=2, w=960, h=640)
    def g(name, a, st, sky, of, fr=F8, cx=None):
        shot(f'common/{name}.png', f's=press&seed=3&p=pano&a={a}&cur=6&st={st}&sky={sky}&of={of}&fr={fr}' + (f'&cx={cx}' if cx else ''),
             [['wait', 11000]], pano)
    g('spring_1_yard', 0, 4, 'day', 'picnic'); g('spring_2_pond', 1, 4, 'day', 'picnic'); g('spring_3_greenhouse', 2, 4, 'day', 'picnic')
    g('summer_1_seaside', 4, 5, 'day', 'summer'); g('summer_2_pond', 1, 5, 'day', 'summer'); g('summer_3_starry_hill', 3, 5, 'night', 'summer')
    g('autumn_1_orchard', 6, 6, 'day', 'autumn'); g('autumn_2_starry_hill', 3, 6, 'night', 'autumn'); g('autumn_3_yard', 0, 6, 'evening', 'autumn')
    g('winter_1_snow_village', 5, 3, 'snow', 'winter', F8W); g('winter_2_starry_hill', 3, 3, 'snow', 'winter', F8W); g('winter_3_yard', 0, 3, 'night', 'winter', F8W)

    # 13번 홍보 카드의 바탕 (card.js): 친구들이 랜드마크 앞 / 양옆에 선 눈꽃 마을
    for n, x in (('16x9', 'seed=21&fr=dubu,nabi,bori,kwak,pposong&pos=0.425:0.665,0.475:0.705,0.53:0.745,0.59:0.71,0.645:0.665'),
                 ('4x5', 'seed=21&fr=dubu,kwak,bori,pposong&pos=0.285:0.485,0.352:0.495,0.65:0.495,0.715:0.485')):
        shot(f'common/_card_{n}.png', f's=press&p=pano&a=5&cur=6&st=3&sky=snow&of=winter&{x}', [['wait', 11000]], dict(pano, scale=2.2))


def store_common():
    s2 = dict(SMALL, scale=2)
    q = lambda a, st, extra='': f's=press&seed=3&p=garden&a={a}&cur={7 if a == 6 else 6}&st={st}&xr=0.24,0.70&cx=0.46&fr={F8}{extra}'  # yr: 스토어 틀이 아래를 잘라 내므로 친구를 위쪽에 세운다
    for a in range(7):
        shot(f'common/s4_g{a}.png', q(a, 1, ('&sky=night' if a == 3 else '&sky=day') + '&yr=0.54,0.685&cy=0.64'), [['wait', 11000]], s2)
    shot('common/s5_c_sum.png', q(4, 5, '&sky=day&of=summer&yr=0.48,0.62&cy=0.58'), [['wait', 11000]], s2)
    shot('common/s5_c_aut.png', q(6, 6, '&sky=evening&of=autumn&yr=0.48,0.62&cy=0.58'), [['wait', 11000]], s2)
    shot('common/s5_c_win.png', q(3, 3, '&sky=night&of=winter&yr=0.48,0.62&cy=0.58'), [['wait', 11000]], s2)
    # 8번째(cd7)는 아직 안 나온 친구였던 자리: 공개된 바닐라(pposong)로 바꿨다
    cards = ['bori:winter:snow_village:3', 'kwak:summer:seaside:2', 'nabi:pajama:starry_hill:2', 'dubu:autumn:orchard:1',
             'kongtteok:chef:greenhouse:3', 'dotori:picnic:yard:2', 'danpung:ocean:pond:1', 'pposong:winter:snow_village:2', 'mochi:picnic:orchard:3']
    for i, c in enumerate(cards):
        f, o, b, gr = c.split(':')
        shot(f'common/s6_cd{i}.png', f's=carddet&site=x&f={f}&o={o}&b={b}&g={gr}&e={0 if i == 3 else i % 7}', [['wait', 11000]], SMALL)


for w in WHAT:
    {'common': common, 'store-common': store_common}.get(w, lambda w=w: phone(w))()
json.dump(jobs, sys.stdout)
