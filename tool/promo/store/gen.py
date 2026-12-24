#!/usr/bin/env python3
"""스토어 스크린샷 2~8번 합성 (1번 표지는 tool/store_cover_season.py).

사용:
  python3 tool/promo/store/gen.py <작업 폴더> [--season winter,spring,summer,autumn] [--lang ko,en,ja,es,id,vi,de,tr]
                                  [--only 8] [--event tool/promo/store/event.json] [--out docs/store/season]
  - 재료는 capture.sh 가 <작업 폴더>/cap 에 찍어 둔 것을 쓴다.
  - 결과: <out>/<계절>/<언어>_<1~7>.jpg (= 스토어 2~8번), 미리보기 묶음 <작업 폴더>/sheet_<계절>_<언어>.png
  - --only 8 : 이달의 이벤트(8번 = <언어>_7.jpg)만 다시 만든다. 매달 이것만 돌리면 된다.
"""
import argparse, json, os, random, subprocess
from PIL import Image, ImageDraw

H = os.path.dirname(os.path.abspath(__file__))
R = os.path.abspath(os.path.join(H, '..', '..', '..'))
A = R + '/assets/art'
SEASONS = {  # 바탕 위 · 아래 · 무늬색, 친구 옷
    'winter': ('#eef1fb', '#dde3f6', '#c9d3ef', 'winter'),
    'spring': ('#fdf1f4', '#f8dde6', '#f1c3d3', 'picnic'),
    'summer': ('#eaf7fb', '#d3eef6', '#b5e0ee', 'summer'),
    'autumn': ('#fbf3e6', '#f5e2c6', '#ecc99c', 'autumn'),
}
FRIENDS = ['bangul', 'bogeul', 'bori', 'danpung', 'dotori', 'dubu', 'kongtteok', 'kwak', 'mochi', 'monggeul', 'nabi', 'porong', 'pposong']
FONT = {'ja': 'MochiyPopOne-ja.ttf'}  # vi 는 굵기를 고정한 이 폴더의 글꼴
# 6번 카드 (capture.sh 의 cd0~8 과 같은 순서): 카드 친구 스프라이트
CARD_SPRITES = ['bori_winter_wave', 'kwak_summer_happy', 'nabi_pajama_sleep', 'dubu_autumn_idle', 'kongtteok_chef_happy',
                'dotori_picnic_wave', 'danpung_ocean_idle', 'porong_winter_happy', 'mochi_picnic_wave']


def prep(W):
    """캡처에서 쓸 부분만 잘라 <작업 폴더>/prep 에 둔다 (있으면 건너뜀)."""
    C, P = W + '/cap', W + '/prep'
    os.makedirs(P, exist_ok=True)
    def once(dst, fn):
        if not os.path.exists(dst):
            fn().save(dst)
    for a in range(7):
        once(f'{P}/g{a}.png', lambda a=a: Image.open(f'{C}/g{a}.png').crop((28, 312, 692, 933)))
    for f in ['c_sum', 'c_aut', 'c_win']:
        once(f'{P}/{f}.png', lambda f=f: Image.open(f'{C}/{f}.png').crop((28, 330, 692, 874)))
    def card(i):
        c = Image.open(f'{C}/cd{i}.png').convert('RGBA').crop((270, 633, 810, 1293))
        m = Image.new('L', c.size, 0)
        ImageDraw.Draw(m).rounded_rectangle((0, 0, c.size[0] - 1, c.size[1] - 1), radius=48, fill=255)
        c.putalpha(m)
        return c
    for i in range(len(CARD_SPRITES)):
        once(f'{P}/card{i}.png', lambda i=i: card(i))
    for n in ['mushroom_forest', 'cloud_garden']:  # 잠긴 정원: 흐리게
        def lock(n=n):
            from PIL import ImageFilter, ImageEnhance
            im = Image.open(f'{A}/areas/{n}_bg.webp').convert('RGB')
            w, h = im.size; s = min(w, h * 664 / 544)
            im = im.crop((int((w - s) / 2), 0, int((w + s) / 2), h)).resize((664, 544))
            return ImageEnhance.Brightness(im.filter(ImageFilter.GaussianBlur(14))).enhance(0.75)
        once(f'{P}/lock_{n}.png', lock)
    for f in os.listdir(C):  # 사진관에서 나온 사진: 액자만 (친구 코드는 뺀다)
        if '_card_' in f:
            def photo(f=f):
                im = Image.open(f'{C}/{f}').convert('RGBA').crop((181, 424, 899, 1192))
                if len(im.resize((60, 64)).getcolors(9999)) < 400:
                    raise SystemExit(f'{f}: 사진이 뜨기 전에 찍혔다. capture.sh studio 로 다시 찍는다')
                m = Image.new('L', (im.width * 2, im.height * 2), 0)
                ImageDraw.Draw(m).rounded_rectangle((2, 2, im.width * 2 - 3, im.height * 2 - 3), radius=64, fill=255)
                im.putalpha(m.resize(im.size, Image.LANCZOS))
                return im
            photo().save(f'{P}/{f}')  # 다시 찍을 수 있어 매번 새로 자른다
    return P


def build(W, P, season, lang, ev, only):
    sea = SEASONS[season]
    T = json.load(open(f'{H}/text/{lang}.json'))
    names = json.load(open(f'{R}/assets/i18n/{lang}.json'))
    C = W + '/cap'
    rng = random.Random(season)
    pool = FRIENDS[:]
    rng.shuffle(pool)
    def friend():  # 하단 친구: 계절 옷, 계절마다 다른 순서, 한 세트 안에서 겹치지 않게
        n = pool.pop(0); pool.append(n)
        return f'{A}/friends/{n}_{sea[3]}_{rng.choice(["happy", "wave", "idle", "happy", "wave"])}.webp'
    logo = f'{A}/title/logo_{lang}.webp'
    if not os.path.exists(logo):
        logo = f'{A}/title/logo_en.webp'
    # es · id · vi · de · tr 로고는 그 나라 말 제목이 한 줄 더 있어 그만큼 크게 (D-377)
    logo_top, logo_h = (40, 128) if lang in ('ko', 'en', 'ja') else (14, 164)
    font = f'{H}/Nunito-Vietnamese-800.ttf' if lang == 'vi' else f'{R}/assets/fonts/' + FONT.get(lang, 'Jua.ttf')
    css = f'''@font-face{{font-family:Main;src:url(file://{font})}}
@font-face{{font-family:Jua;src:url(file://{R}/assets/fonts/Jua.ttf)}}
*{{box-sizing:border-box}}
body{{margin:0;width:1080px;height:1920px;overflow:hidden;font-family:Main,Jua;font-weight:400;background:linear-gradient(180deg,{sea[0]},{sea[1]});position:relative;color:#27405e}}
.blob{{position:absolute;border-radius:50%;background:{sea[2]};opacity:.35}}
.ground{{position:absolute;left:-60px;right:-60px;bottom:-150px;height:300px;border-radius:50%;background:{sea[2]};opacity:.8}}
.logo{{position:absolute;top:{logo_top}px;left:0;right:0;text-align:center}}.logo img{{height:{logo_h}px}}
.t{{position:absolute;top:180px;left:40px;right:40px;text-align:center;font-size:104px;line-height:1.08;letter-spacing:-1px;white-space:nowrap}}
.s{{position:absolute;top:422px;left:40px;right:40px;text-align:center;font-size:40px;color:#5b6d86;white-space:nowrap}}
.phone{{position:absolute;left:50%;transform:translateX(-50%);top:505px;width:620px;height:1102px;border:16px solid #3b2c22;border-radius:64px;overflow:hidden;background:#fff;box-shadow:0 18px 40px #0003}}
.phone img{{width:100%;height:100%;object-fit:cover;object-position:top}}
.tile{{position:absolute;border:10px solid #fff;border-radius:34px;overflow:hidden;box-shadow:0 10px 24px #0002;background:#fff}}
.tile img{{width:100%;height:100%;object-fit:cover}}
.chip{{position:absolute;left:18px;top:16px;background:#fff;border-radius:30px;padding:8px 22px;font-size:36px;color:#3b2c22;box-shadow:0 4px 0 #0002;white-space:nowrap}}
.lock{{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;color:#fff;font-size:42px;text-shadow:0 3px 6px #0006;white-space:nowrap}}
.lock b{{font-size:110px;line-height:1}}
.card{{position:absolute;filter:drop-shadow(0 12px 18px #0003)}}
.st{{position:absolute;filter:drop-shadow(5px 0 0 #fff) drop-shadow(-5px 0 0 #fff) drop-shadow(0 5px 0 #fff) drop-shadow(0 -5px 0 #fff) drop-shadow(0 10px 12px #0003)}}
.badge{{position:absolute;background:#e34b4b;color:#fff;font-size:52px;padding:14px 34px;border-radius:40px;box-shadow:0 6px 0 #a33;border:6px solid #fff;white-space:nowrap}}
.ribbon{{position:absolute;left:50%;transform:translateX(-50%);top:500px;background:#e34b4b;color:#fff;font-size:44px;padding:12px 44px;border-radius:40px;box-shadow:0 6px 0 #a33;white-space:nowrap;z-index:3}}
'''
    fit = '''<script>document.fonts.ready.then(()=>{for(const e of document.querySelectorAll('[data-fit]')){
let s=parseFloat(getComputedStyle(e).fontSize);const mh=+e.dataset.fit||1e9;
while((e.scrollWidth>e.clientWidth+1||e.scrollHeight>mh)&&s>24){s-=2;e.style.fontSize=s+'px';}}document.body.dataset.ready=1;});</script>'''

    def st(src, x, y, h, r=0, z=30, right=False):
        side = f'right:{x}px' if right else f'left:{x}px'
        return f'<img class=st src="file://{src}" style="{side};top:{y}px;height:{h}px;transform:rotate({r}deg);z-index:{z}">'
    def icon(n): return f'{A}/icons/{n}.webp'
    def item(n): return f'{A}/items/{n}.webp'
    def friends_bottom(left=True, right=True, h=360):
        b = ''
        if left: b += st(friend(), -10, 1920 - h - 10, h, -4, 40)
        if right: b += st(friend(), -10, 1920 - h - 10, h, 4, 40, right=True)
        return b
    def head(k, title=None, sub=None):
        return (f'<div class=t data-fit=240>{title or T[k]["t"]}</div>'
                f'<div class=s data-fit=60>{sub if sub is not None else T[k]["s"]}</div>')
    def page(body):
        return (f'<html><head><meta charset=utf-8><style>{css}</style></head><body>'
                '<div class=blob style="width:700px;height:700px;right:-260px;top:-200px"></div>'
                '<div class=blob style="width:400px;height:400px;left:-160px;top:900px"></div><div class=ground></div>'
                f'<div class=logo><img src="file://{logo}"></div>{body}{fit}</body></html>')

    cards = {}
    # 2 합치기: 기물 판
    b = head('2') + f'<div class=phone><img src="file://{C}/{lang}_board.png"></div>'
    b += st(icon('sparkle'), 70, 560, 130, -8) + st(item('flower_06'), 40, 900, 170, -10) + st(item('fruit_06'), 40, 960, 170, 8, right=True)
    b += st(item('snack_08'), 360, 1700, 150, -6) + st(item('tea_07'), 580, 1690, 160, 6) + friends_bottom()
    cards['2'] = page(b)
    # 3 첫 만남 이야기
    b = head('3') + f'<div class=phone><img src="file://{C}/{lang}_meet.png"></div>'
    b += st(icon('letter'), 30, 620, 150, -10) + st(icon('diary'), 40, 1050, 170, 8, right=True) + st(icon('heart'), 60, 560, 110, 10, right=True)
    b += st(icon('sparkle'), 420, 1730, 120, 0) + friends_bottom()
    cards['3'] = page(b)
    # 4 일곱 곳의 정원 + 곧 열릴 정원 2곳
    b = head('4')
    tw, th = 310, 290
    tiles = [f'{P}/g{i}.png' for i in range(7)] + ['L:mushroom_forest', 'L:cloud_garden']
    for i, t in enumerate(tiles):
        x = 55 + (i % 3) * (tw + 20); y = 510 + (i // 3) * (th + 20)
        if t.startswith('L:'):
            inner = f'<img src="file://{P}/lock_{t[2:]}.png"><div class=lock><b>?</b>{T["4"]["soon"]}</div>'
        else:
            inner = f'<img src="file://{t}">'
        b += f'<div class=tile style="left:{x}px;top:{y}px;width:{tw}px;height:{th}px">{inner}</div>'
    b += st(icon('seed_map'), 330, 1560, 170, -6) + st(icon('sparkle'), 560, 1600, 120, 4) + st(item('flower_06'), 600, 1730, 130, 10)
    b += friends_bottom(h=380)
    cards['4'] = page(b)
    # 5 계절 · 시간 비교 (여름 낮 바다 / 가을 저녁 과수원 / 겨울 밤 별빛 언덕)
    b = head('5')
    for f, lab, x, y, r in [('c_sum', T['5']['a'], 40, 515, -4), ('c_aut', T['5']['b'], 400, 800, 3), ('c_win', T['5']['c'], 60, 1085, -2)]:
        b += (f'<div class=tile style="left:{x}px;top:{y}px;width:640px;height:420px;transform:rotate({r}deg)">'
              f'<img src="file://{P}/{f}.png" style="object-position:center 60%"><div class=chip>{lab}</div></div>')
    b += st(icon('moon'), 60, 1100, 170, 10, right=True) + st(icon('season_fx'), 40, 830, 170, -8) + st(icon('sparkle'), 470, 1640, 130, 0)
    b += friends_bottom(h=380)
    cards['5'] = page(b)
    # 6 옷 입은 친구 카드 9장 + 카드마다 그 옷 입은 친구
    b = head('6')
    rots = [-5, 0, 5, 4, -3, -6, -4, 3, 5]
    for i in range(9):
        x = 45 + (i % 3) * 340; y = 505 + (i // 3) * 395; w = 300
        b += f'<img class=card src="file://{P}/card{i}.png" style="left:{x}px;top:{y}px;width:{w}px;transform:rotate({rots[i]}deg);z-index:{i}">'
        b += st(f'{A}/friends/{CARD_SPRITES[i]}.webp', x + 175, y + 225, 190, -rots[i], 20 + i)
    b += st(icon('outfit'), 40, 1700, 190, -6, 40) + st(icon('album'), 40, 1710, 180, 6, 40, right=True) + st(icon('sparkle'), 450, 1760, 120, 0, 40)
    cards['6'] = page(b)
    # 7 친구 사진관: 고르는 화면 + 나온 사진 (12-24 까지는 졸업 파티)
    b = head('7') + f'<div class=phone><img src="file://{C}/{lang}_pose_{sea[3]}.png"></div>'
    b += ('<div style="position:absolute;right:52px;top:1300px;padding:20px 20px 46px;background:#fff;border-radius:22px;'
          f'transform:rotate(6deg);z-index:42;box-shadow:0 16px 34px #0004"><img src="file://{P}/{lang}_card_{sea[3]}.png" style="display:block;width:400px"></div>')
    b += st(icon('outfit'), 30, 640, 170, -8) + st(icon('sparkle'), 60, 600, 130, 8, right=True) + st(icon('album'), 40, 1010, 160, 8, right=True)
    b += st(friend(), -10, 1500, 400, -4, 41) + st(icon('sparkle'), 440, 1770, 110, 0, 40)
    friend()  # 오른쪽은 사진 자리. 8번 친구가 바뀌지 않게 순서만 넘긴다
    cards['7'] = page(b)
    # 8 이달의 이벤트 (event.json 으로 매달 교체)
    evname = names.get(f'event.name.{ev["id"]}', ev['id'])
    b = head('8', f'{T["8"]["t"]}<br>{evname}', ev['dates'][lang]).replace('<div class=t ', '<div class=t style="font-size:92px" ')
    b += f'<div class=phone style="top:560px"><img src="file://{C}/{lang}_ev_{ev["id"]}.png"></div><div class=ribbon>{ev["ribbon"][lang]}</div>'
    b += st(f'{A}/friends/{ev["sticker"]}.webp', -10, 1390, 470, 6, 45, right=True)
    b += f'<div class=badge style="right:40px;top:1300px;z-index:46;transform:rotate(-6deg)">{ev["badge"][lang]}</div>'
    b += st(icon(f'area_ev_{ev["id"]}'), 340, 1690, 190, -6, 40) + st(icon('sparkle'), 560, 1760, 110, 0, 40)
    b += friends_bottom(right=False)
    cards['8'] = page(b)

    out = f'{W}/html/{season}'
    os.makedirs(out, exist_ok=True)
    files = []
    for k, h in cards.items():
        if only and k not in only:
            continue
        p = f'{out}/{lang}_{k}.html'
        open(p, 'w').write(h)
        files.append(p)
    return files


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('work')
    ap.add_argument('--season', default='winter,spring,summer,autumn')
    ap.add_argument('--lang', default='ko,en,ja,es,id,vi,de,tr')
    ap.add_argument('--only', default='')
    ap.add_argument('--event', default=f'{H}/event.json')
    ap.add_argument('--out', default=f'{R}/docs/store/season')
    a = ap.parse_args()
    W = os.path.abspath(a.work)
    P = prep(W)
    ev = json.load(open(a.event))
    only = set(a.only.split(',')) if a.only else set()
    jobs = []
    for s in a.season.split(','):
        for l in a.lang.split(','):
            jobs += build(W, P, s, l, ev, only)
    subprocess.run(['node', f'{H}/render.js'] + jobs, check=True)
    for s in a.season.split(','):
        os.makedirs(f'{a.out}/{s}', exist_ok=True)
        for l in a.lang.split(','):
            ims = []
            for k in range(2, 9):
                png = f'{W}/html/{s}/{l}_{k}.png'
                if not os.path.exists(png) or (only and str(k) not in only):
                    continue
                im = Image.open(png).convert('RGB')
                im.save(f'{a.out}/{s}/{l}_{k - 1}.jpg', quality=90)
                ims.append(im)
            if ims:
                sheet = Image.new('RGB', (len(ims) * 370 + 10, 660), '#f4f4f4')
                for i, im in enumerate(ims):
                    sheet.paste(im.resize((360, 640)), (10 + i * 370, 10))
                sheet.save(f'{W}/sheet_{s}_{l}.png')
    print(f'ok: {len(jobs)} → {a.out}')


if __name__ == '__main__':
    main()
