// 손그림 그래프를 언어마다 찍는다. 준비: npm pack @fontsource/gaegu @fontsource/patrick-hand @fontsource/yomogi @fontsource/mali 를
// 이 폴더 fonts/<이름>/package/ 로 푼다 (모두 OFL, 저장소에는 넣지 않는다). 쓰기: NODE_PATH=$(npm root -g) node shoot.js <폰트폴더> <나갈폴더>
const {chromium} = require('playwright'), fs = require('fs'), path = require('path');
const [fonts, out] = process.argv.slice(2), T = JSON.parse(fs.readFileSync(path.join(__dirname, 'text.json')));
const N = {g2: '01-coin-flow', g3: '02-one-year', g1: '03-landmark-distance'};
(async () => {
  const b = await chromium.launch();
  await Promise.all(Object.keys(T).map(async (l) => {
    const p = await b.newPage({viewport: {width: 1200, height: 900}});
    await p.addInitScript(([g, l]) => { window.L = g; document.addEventListener('readystatechange', () => document.documentElement.lang = l); }, [T[l].g, l]);
    await p.goto('file://' + path.join(fonts, 'graph.html'));
    await p.evaluate(async (l) => { document.documentElement.lang = l; await new Promise(r => setTimeout(r, 300)); await document.fonts.ready; window.fit(); }, l);
    fs.mkdirSync(path.join(out, l), {recursive: true});
    for (const [g, n] of Object.entries(N)) await p.locator('#' + g).screenshot({path: path.join(out, l, n + '.png')});
  }));
  await b.close();
})();
