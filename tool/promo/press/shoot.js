// 미리보기 앱에서 여러 장면을 한 번에 찍는다 (360×640, 기본 3배 = 1080×1920). 화면은 자르거나 덧칠하지 않는다.
// 사용: node tool/promo/press/shoot.js <jobs.json> [동시에 몇 장 = 4]     환경 변수 PORT (기본 8766)
// jobs.json: [{ "out": "a.png", "q": "s=main&l=ko", "acts": [["wait",9000],["click",x,y]], "scale": 3, "w": 360, "h": 640 }]
// acts: wait(ms) · click(x,y) · drag(x1,y1,x2,y2) · wheel(x,y,dy) · promo("명령") · call("함수") · shot("다른 이름.png") · calm(): 그림을 다 받을 때까지 · freeze(): 시간 멈춤 · run(ms): 멈춘 시간을 그만큼만 흘림
const fs = require('fs'), path = require('path');
const { chromium } = require('playwright');
(async () => {
  const jobs = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
  const n = +(process.argv[3] || 4), port = process.env.PORT || 8766;
  const b = await chromium.launch();
  let i = 0, bad = 0;
  const one = async (j) => {
    const p = await b.newPage({ viewport: { width: j.w || 360, height: j.h || 640 }, deviceScaleFactor: j.scale || 3 });
    const frozen = (j.acts || []).some(([k]) => k === 'freeze');
    if (frozen) await p.clock.install();
    p.on('console', (m) => { if (/EXCEPTION|overflowed/i.test(m.text())) { bad++; console.log('!!', path.basename(j.out), m.text().slice(0, 160)); } });
    let last = Date.now(), open = 0; // 그림을 다 받은 뒤에 찍는다
    p.on('request', () => { open++; last = Date.now(); });
    for (const e of ['requestfinished', 'requestfailed']) p.on(e, () => { open--; last = Date.now(); });
    const calm = async () => { for (let t = 0; t < 60 && (open > 0 || Date.now() - last < 3000); t++) await p.waitForTimeout(500); };
    await p.goto(`http://localhost:${port}/?${j.q}`);
    const snap = async (f) => { fs.mkdirSync(path.dirname(f), { recursive: true }); await p.screenshot({ path: f }); };
    for (const [k, ...a] of j.acts || [['wait', 9000]]) {
      if (k === 'calm') await calm();
      if (k === 'wait') await p.waitForTimeout(a[0]);
      if (k === 'click') await p.mouse.click(a[0], a[1]);
      if (k === 'wheel') { await p.mouse.move(a[0], a[1]); await p.mouse.wheel(0, a[2]); }
      if (k === 'promo') await p.evaluate((c) => window.promo(c), a[0]);
      if (k === 'shot') await snap(a[0]);
      if (k === 'freeze') await p.clock.pauseAt(await p.evaluate(() => Date.now() + 1500)); // 시간을 멈추고
      if (k === 'run') for (let t = 0; t < a[0]; t += 50) { await p.clock.runFor(Math.min(50, a[0] - t)); await p.waitForTimeout(30); } // 정한 만큼만 흘린다
      if (k === 'call') await p.evaluate((f) => window[f](), a[0]);
      if (k === 'drag') {
        await p.mouse.move(a[0], a[1]); await p.mouse.down();
        for (let s = 1; s <= 12; s++) { await p.mouse.move(a[0] + (a[2] - a[0]) * s / 12, a[1] + (a[3] - a[1]) * s / 12); await p.waitForTimeout(16); }
        if (a[4] !== 'hold') await p.mouse.up();
      }
    }
    if (!frozen) await calm();
    await snap(j.out); await p.close();
  };
  await Promise.all(Array.from({ length: n }, async () => { while (i < jobs.length) await one(jobs[i++]); }));
  await b.close();
  console.log(`shot ${jobs.length}${bad ? `, warnings ${bad}` : ''}`);
})();
