// node tool/promo/store/render.js a.html b.html ...  → 같은 자리에 a.png (1080×1920)
const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: 1080, height: 1920 } });
  for (const f of process.argv.slice(2)) {
    await p.goto('file://' + f);
    await p.waitForFunction(() => document.body.dataset.ready === '1');
    await p.waitForTimeout(300);
    await p.screenshot({ path: f.replace(/\.html$/, '.png') });
  }
  await b.close();
})();
