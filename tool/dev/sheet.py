"""찍은 사진을 한 장으로: python3 tool/dev/sheet.py 결과.png a b c  (높이가 달라도 그대로 나란히)
정원 펼친 그림에 0.1 자리 눈금을 그려 세 줄로: python3 tool/dev/sheet.py --grid 결과.png a b c"""
import os, sys
from PIL import Image, ImageDraw
D = os.environ.get('MINT_TMP', '/tmp/mint') + '/shots/'
a = sys.argv[1:]; grid = a[:1] == ['--grid']; out, *names = a[1:] if grid else a
ims = [Image.open(f'{D}{n}.png').convert('RGB') for n in names]
if grid:
    w = 700
    for k, im in enumerate(ims):
        im = ims[k] = im.resize((w, im.height * w // im.width)); d = ImageDraw.Draw(im)
        for i in range(1, 10):
            x, y = i * im.width / 10, i * im.height / 10
            d.line([(x, 0), (x, im.height)], fill='red' if i == 5 else 'white'); d.text((x + 2, 2), f'.{i}', fill='red')
            d.line([(0, y), (im.width, y)], fill='white')
        d.text((4, 4), names[k], fill='black')
cols = 3 if grid else len(ims)
rows = [ims[i:i + cols] for i in range(0, len(ims), cols)]
s = Image.new('RGB', (max(sum(i.width + 10 for i in r) for r in rows) - 10, sum(max(i.height for i in r) + 10 for r in rows) - 10), 'white')
y = 0
for r in rows:
    x = 0
    for i in r: s.paste(i, (x, y)); x += i.width + 10
    y += max(i.height for i in r) + 10
s.save(D + out); print(D + out)
