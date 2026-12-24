# 시즌 스토어 첫 스크린샷(1080×1920, 세로): 그래픽 이미지와 같은 재료로 세로 포스터를 조립한다.
# python3 tool/store_cover_season.py winter ko en ja es → docs/store/season/<시즌>/shot_<언어>.jpg
# 스토어 스크린샷 순서: [시즌 표지] + 기존 1~7 (8번은 뺀다)
import os, random, sys
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont
sys.path.insert(0, os.path.dirname(__file__))
import store_feature as sf
import store_feature_season as fs

W, H, A = 1080, 1920, sf.A
# 친구 자리 (가운데 민트 고정, 뒤 줄 둘 · 앞 줄 둘): (가운데 x, 위 y, 높이)
SLOTS = [(235, 1150, 370), (320, 1300, 420), (560, 1210, 520), (800, 1300, 420), (885, 1150, 370)]


def make(season, lang, out):
    s = fs.SEASON[season]
    random.seed(11)
    bg = Image.open(fs.art(f"areas/{s['bg']}.webp")).convert('RGB')
    k = H / bg.height
    bg = bg.resize((int(bg.width * k), H), Image.LANCZOS)
    x0 = (bg.width - W) // 2
    im = bg.crop((x0, 0, x0 + W, H))
    sat, bri, tint = s['tone']
    im = ImageEnhance.Brightness(ImageEnhance.Color(im).enhance(sat)).enhance(bri).convert('RGBA')
    im = Image.alpha_composite(im, Image.new('RGBA', (W, H), tint))
    # 위쪽 빛 (로고 뒤)
    lg = Image.new('L', (W, H), 0)
    ImageDraw.Draw(lg).ellipse((-200, -260, W + 200, 760), fill=150)
    sun = Image.new('RGBA', (W, H), (255, 250, 228, 0)); sun.putalpha(lg.filter(ImageFilter.GaussianBlur(120)))
    im = Image.alpha_composite(im, sun)
    # 시즌 장식 둘 (양옆 뒤)
    (n1, _, _, _), (n2, _, _, _) = s['props']
    for name, h, cx, top in ((n1, 560, 150, 700), (n2, 320, 960, 980)):
        a = sf.fit_h(sf.load(fs.art(f'decor/{name}.webp')), h)
        x = cx - a.width // 2
        im.alpha_composite(sf.rim(a, 7), (x, top)); im.alpha_composite(a, (x, top))
    # 친구 5명 (민트 가운데 맨 앞)
    for i in [0, 4, 1, 3, 2]:
        fid, pose = fs.LINEUP[season][i]
        cx, top, h = SLOTS[i]
        p = A + f"friends/{fid}_{s['outfit']}_{pose}.webp"
        if not os.path.exists(p):
            p = A + f'friends/{fid}_{pose}.webp'
        a = sf.fit_h(sf.load(p), h)
        x = cx - a.width // 2
        sh = Image.new('RGBA', (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(sh).ellipse((x + a.width * 0.15, top + h - 30, x + a.width * 0.85, top + h + 14), fill=(40, 60, 30, 90))
        im = Image.alpha_composite(im, sh.filter(ImageFilter.GaussianBlur(10)))
        im.alpha_composite(sf.rim(a, 9), (x, top)); im.alpha_composite(a, (x, top))
    # 앞쪽 시즌 덤불 띠
    fg = sf.load(f'docs/store/season/fg/{season}.webp'); fh = 230
    fg = fg.resize((round(fg.width * fh / fg.height), fh), Image.LANCZOS)
    x = -40
    while x < W:
        im.alpha_composite(fg, (x, H - fh + 30)); x += fg.width - 50
    # 떨어지는 효과
    for name, n, sz in s['fx']:
        src = sf.load(A + f'fx/{name}.webp')
        for _ in range(int(n * 1.6)):
            z = int(sz * 1.8 * random.uniform(0.6, 1.2))
            a = sf.fit_h(src, z).rotate(random.uniform(-40, 40), expand=True, resample=Image.BICUBIC)
            im.alpha_composite(a, (random.randint(0, W - z), random.randint(0, 1050)))
    # 로고 + 시즌 문구
    lp = A + f'title/logo_{lang}.webp'
    logo = sf.fit_h(sf.load(lp if os.path.exists(lp) else A + 'title/logo_en.webp'), 330)
    if lang not in ('ko', 'en', 'ja'):  # 그 나라 말 제목이 한 줄 더 있는 로고 (D-377)
        logo = sf.fit_h(sf.load(lp), 428)
    if logo.width > 940:
        logo = logo.resize((940, round(logo.height * 940 / logo.width)), Image.LANCZOS)
    lx, ly = (W - logo.width) // 2, 300 if lang in ('ko', 'en', 'ja') else 245
    g, pad = sf.glow(logo, 30, (255, 252, 235), 255)
    im.alpha_composite(g, (lx - pad, ly - pad)); im.alpha_composite(logo, (lx, ly))
    text, font = fs.TAG[season].get(lang) or sf.TAG[lang]
    f = ImageFont.truetype(font, 60)
    d = ImageDraw.Draw(im); tw = d.textlength(text, font=f)
    cx = W // 2; bx0 = int(cx - tw / 2 - 50); bx1 = int(cx + tw / 2 + 50); by = ly + logo.height + 40
    ov = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(ov).rounded_rectangle((bx0 + 5, by + 10, bx1 + 5, by + 110), 50, fill=(60, 40, 20, 70))
    im = Image.alpha_composite(im, ov.filter(ImageFilter.GaussianBlur(6)))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((bx0, by, bx1, by + 100), 50, fill=(255, 251, 240), outline=(122, 82, 48), width=6)
    d.text((cx, by + 52), text, font=f, fill=(122, 82, 48), anchor='mm')
    # 우상단 딱지: 시즌 끝나는 날 (할인 딱지처럼)
    badge = sf.load(A + 'frames/sale_badge.webp')
    bs = 300
    badge = badge.resize((bs, round(badge.height * bs / badge.width)), Image.LANCZOS).rotate(12, expand=True, resample=Image.BICUBIC)
    bxp, byp = W - badge.width - 10, 20
    im.alpha_composite(badge, (bxp, byp))
    cxb, cyb = bxp + badge.width // 2, byp + badge.height // 2
    d = ImageDraw.Draw(im)
    big = ImageFont.truetype(sf.JUA, 64)
    small_font = sf.IPA if lang == 'ja' else sf.JUA
    d.text((cxb, cyb - 18), END_DAY[season] if lang in ('tr', 'de') else END[season], font=big, fill=(255, 255, 255), anchor='mm', stroke_width=4, stroke_fill=(150, 30, 30))
    d.text((cxb, cyb + 40), ONLY[season][lang], font=ImageFont.truetype(small_font, 32), fill=(255, 245, 220), anchor='mm', stroke_width=3, stroke_fill=(150, 30, 30))
    os.makedirs(os.path.dirname(out), exist_ok=True)
    im.convert('RGB').save(out, quality=90)


# 시즌이 끝나는 날 (게임 안 시즌 의상 · 장식 판매 기간과 같음: 3~5 · 6~8 · 9~11 · 12~2월)
END = {'spring': '~5/31!', 'summer': '~8/31!', 'autumn': '~11/30!', 'winter': '~2/28!'}
END_DAY = {'spring': '~31.5.', 'summer': '~31.8.', 'autumn': '~30.11.', 'winter': '~28.2.'}  # 독일어 · 터키어 날짜 차례
ONLY = {
    'spring': {'ko': '봄 한정', 'en': 'Spring only', 'ja': '春限定', 'es': 'Primavera', 'tr': 'Bahara özel', 'de': 'Nur im Frühling'},
    'summer': {'ko': '여름 한정', 'en': 'Summer only', 'ja': '夏限定', 'es': 'Verano', 'tr': 'Yaza özel', 'de': 'Nur im Sommer'},
    'autumn': {'ko': '가을 한정', 'en': 'Autumn only', 'ja': '秋限定', 'es': 'Otoño', 'tr': 'Sonbahara özel', 'de': 'Nur im Herbst'},
    'winter': {'ko': '겨울 한정', 'en': 'Winter only', 'ja': '冬限定', 'es': 'Invierno', 'tr': 'Kışa özel', 'de': 'Nur im Winter'},
}


if __name__ == '__main__':
    season = sys.argv[1]
    out = os.environ.get('OUT', 'docs/store/season')  # 검수 중인 tr · de 는 OUT=<다른 폴더>
    for l in sys.argv[2:]:
        make(season, l, f'{out}/{season}/shot_{l}.jpg')
