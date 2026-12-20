// node tool/promo/store/shot.js out.png 'query' '[["wait",4000],["click",x,y],["drag",x1,y1,x2,y2],["shot","mid.png"]]' [port] [scale]
const { chromium } = require('playwright');
(async () => {
  const [out, q, acts, port, scale] = process.argv.slice(2);
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: 360, height: 640 }, deviceScaleFactor: +(scale || 3) });
  await p.goto(`http://localhost:${port || 8767}/?` + q);
  for (const a of JSON.parse(acts || '[["wait",5000]]')) {
    if (a[0] === 'wait') await p.waitForTimeout(a[1]);
    if (a[0] === 'click') { await p.mouse.click(a[1], a[2]); }
    if (a[0] === 'drag') { await p.mouse.move(a[1], a[2]); await p.mouse.down(); for (let i = 1; i <= 12; i++) { await p.mouse.move(a[1] + (a[3]-a[1])*i/12, a[2] + (a[4]-a[2])*i/12); await p.waitForTimeout(16); } await p.mouse.up(); }
    if (a[0] === 'wheel') { await p.mouse.move(a[1], a[2]); await p.mouse.wheel(0, a[3]); }
    if (a[0] === 'shot') await p.screenshot({ path: a[1] });
  }
  await p.screenshot({ path: out });
  await b.close();
})();
