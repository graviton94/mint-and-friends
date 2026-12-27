// 미리보기(:8863)를 찍는다. 넷씩 함께.  node tool/dev/shoot.js "이름|주소|폭x높이|언어[|x,y[,기다림ms];x,y…]" …
// 예: node tool/dev/shoot.js "a|s=pass&lamp=1|360x800|ko" "b|s=pass|412x915|de"   → $MINT_TMP/shots/a.png
// 환경 값: W = 기다릴 ms(7000), D = 화소 배율(1, 남에게 보일 때 2), P = 포트
const { chromium } = require('playwright');
const out = (process.env.MINT_TMP || '/tmp/mint') + '/shots/';
require('fs').mkdirSync(out, { recursive: true });
(async () => {
  const q = process.argv.slice(2);
  await Promise.all([0, 1, 2, 3].map(async () => {
    const b = await chromium.launch();
    while (q.length) {
      const [name, url, size, lang, clicks] = q.shift().split('|');
      const [width, height] = size.split('x').map(Number);
      const p = await b.newPage({ viewport: { width, height }, deviceScaleFactor: +(process.env.D || 1) });
      p.on('pageerror', (e) => console.log(name, e.message.slice(0, 200)));
      p.on('console', (m) => { if (/EXCEPTION|overflow/i.test(m.text())) console.log(name, m.text().slice(0, 200)); });
      await p.goto(`http://localhost:${process.env.P || 8863}/?${url}&l=${lang}`);
      await p.waitForTimeout(+(process.env.W || 7000));
      for (const c of (clicks || '').split(';').filter(Boolean)) {
        const [x, y, t] = c.split(',').map(Number);
        await p.mouse.click(x, y); await p.waitForTimeout(t || 700);
      }
      await p.screenshot({ path: `${out}${name}.png` }); await p.close();
    }
    await b.close();
  }));
  console.log('사진:', out);
})();
