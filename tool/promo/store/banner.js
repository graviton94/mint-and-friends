// 스토어 상단 배너 → docs/store/season/<계절>/<언어>.png
// node tool/promo/store/banner.js [winter,spring,...] [ko,en,...]   (비우면 4계절 × 6언어)
const { chromium } = require('playwright');
const path = require('path');
const list = (a, d) => (a ? a.split(',') : d);
const seasons = list(process.argv[2], ['winter', 'spring', 'summer', 'autumn']);
const langs = list(process.argv[3], ['ko', 'en', 'ja', 'es', 'vi', 'id']);
(async () => {
  const b = await chromium.launch();
  for (const s of seasons) await Promise.all(langs.map(async (l) => {
    const p = await b.newPage({ viewport: { width: 1024, height: 500 } });
    p.on('requestfailed', (r) => { console.error('없는 파일', r.url()); process.exitCode = 1; });
    await p.goto(`file://${__dirname}/banner.html?s=${s}&l=${l}`, { waitUntil: 'load' });
    await p.evaluate(() => document.fonts.ready);
    await p.waitForTimeout(500);
    await p.screenshot({ path: path.join(__dirname, `../../../docs/store/season/${s}/${l}.png`) });
    await p.close();
  }));
  await b.close();
})();
