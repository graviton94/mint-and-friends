// 홍보 영상 촬영기: 미리보기 앱을 가상 시계로 돌리며 30fps 프레임을 찍는다.
// 사용: node record.js <episode.json> <lang> <outDir> [shotId...]
// 미리보기 앱이 BASE(기본 http://localhost:8766)에 떠 있어야 한다.
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const BASE = process.env.PROMO_BASE || 'http://localhost:8766';
const FPS = 30;
const [, , epPath, lang, outDir, ...only] = process.argv;
const ep = JSON.parse(fs.readFileSync(epPath, 'utf8'));
const shots = (ep.record || ep.shots).filter((s) => s.url && (!only.length || only.includes(s.id)));

async function shoot(browser, shot) {
  const dir = path.join(outDir, lang, shot.id);
  fs.rmSync(dir, { recursive: true, force: true });
  fs.mkdirSync(dir, { recursive: true });
  const ctx = await browser.newContext({ viewport: { width: 432, height: 768 }, deviceScaleFactor: +(process.env.PROMO_DPR || 2.5) });
  const p = await ctx.newPage();
  await p.addInitScript({ path: path.join(__dirname, 'virt.js') });
  p.on('pageerror', (e) => console.log(shot.id, 'ERR', e.message));
  await p.goto(`${BASE}/?${shot.url}&l=${lang}`);
  for (let i = 0; i < 400; i++) { await p.evaluate(() => window.__step(50)); await p.waitForTimeout(25); }
  const warm = shot.warm ?? 0;
  for (let t = 0; t < warm; t += 50) await p.evaluate(() => window.__step(50));
  const acts = (shot.actions || []).map((a) => ({ ...a, done: false }));
  const frames = Math.round(shot.dur * FPS);
  let drag = null;
  for (let f = 0; f < frames; f++) {
    const t = f / FPS;
    for (const a of acts) {
      if (a.done || t < a.t) continue;
      a.done = true;
      if (a.js) await p.evaluate(a.js);
      // 언어마다 배치가 다르면 tap_<언어> 로 덮어쓴다 (예: 한국어는 꾸미기 창 제목이 한 줄이라 줄이 위로)
      const tap = a[`tap_${lang}`] || a.tap;
      if (tap) { await p.mouse.move(tap[0], tap[1]); await p.mouse.down(); await p.evaluate(() => window.__step(60)); await p.mouse.up(); }
      if (a.drag) { await p.mouse.move(...a.drag[0]); await p.mouse.down(); drag = { a, t0: t }; }
    }
    if (drag) {
      const { a, t0 } = drag;
      const k = Math.min(1, (t - t0) / (a.dur || 0.6));
      const e = k < 0.5 ? 2 * k * k : 1 - Math.pow(-2 * k + 2, 2) / 2;
      await p.mouse.move(a.drag[0][0] + (a.drag[1][0] - a.drag[0][0]) * e, a.drag[0][1] + (a.drag[1][1] - a.drag[0][1]) * e);
      if (k >= 1) { await p.mouse.up(); drag = null; }
    }
    await p.evaluate((ms) => window.__step(ms), 1000 / FPS);
    await p.screenshot({ path: path.join(dir, `f${String(f).padStart(4, '0')}.jpg`), type: 'jpeg', quality: 90 });
  }
  await ctx.close();
  console.log(lang, shot.id, frames, 'frames');
}

(async () => {
  const browser = await chromium.launch();
  const par = +(process.env.PROMO_PAR || 3);
  const queue = [...shots];
  await Promise.all(Array.from({ length: par }, async () => { while (queue.length) await shoot(browser, queue.shift()); }));
  await browser.close();
})();
