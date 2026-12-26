// 13번 홍보 카드 (장식 선택 → 랜드마크 완성): shoot.js 로 찍은 화면과 정원 전경을 한 장에 담는다.
// 사용: node tool/promo/press/card.js <촬영 폴더> ko en ...
// 결과: <촬영 폴더>/<언어>/13_card_16x9.png (1920×1080) · 13_card_4x5.png (1080×1350)
// 글은 언어별 로고와 게임 안의 문구 하나(landmark.finish)뿐이다. 그림은 새로 그리지 않고 찍은 화면과 게임 그림만 쓴다.
const fs = require('fs'), path = require('path');
const { chromium } = require('playwright');
const R = path.resolve(__dirname, '../../..'), [, , dir, ...langs] = process.argv;
const url = (f) => 'file://' + path.resolve(f);
const font = (l) => (l === 'ja' ? 'assets/fonts/MochiyPopOne-ja.ttf' : 'assets/fonts/Jua.ttf');
const V = {
  '16x9': { w: 1920, h: 1080, css: `.bg{left:0;top:0;width:1920px} .logo{left:670px;top:22px;width:580px;height:190px}
    .a{left:70px;top:84px;width:510px} .b{right:70px;top:84px;width:510px} .say{bottom:34px} .go{left:606px;top:470px} .go2{right:606px;top:470px}` },
  // 세로 카드는 두 화면의 어두운 윗부분을 잘라 정원과 친구들이 보일 자리를 낸다
  '4x5': { w: 1080, h: 1350, css: `.bg{left:-472px;top:0;width:2025px} .logo{left:280px;top:20px;width:520px;height:176px}
    .p{height:716px;border-bottom:0;border-radius:34px 34px 0 0} .p img{position:absolute;left:0;bottom:0} .a{left:44px;top:660px;width:474px} .b{right:44px;top:660px;width:474px} .b img{bottom:auto;top:-62px}
    .say{display:none} .go{left:490px;top:940px} .go2{display:none}` },
};
(async () => {
  const b = await chromium.launch();
  await Promise.all(langs.map(async (l) => {
    const t = JSON.parse(fs.readFileSync(`${R}/assets/i18n/${l}.json`, 'utf8'))['landmark.finish'];
    for (const [k, v] of Object.entries(V)) {
      const f = path.join(path.resolve(dir), l, `_card_${k}.html`);
      fs.writeFileSync(f, `<!doctype html><html lang="${l}"><meta charset="utf-8"><style>
@font-face{font-family:G;src:url('${url(`${R}/${font(l)}`)}')}
*{margin:0;box-sizing:border-box} body{width:${v.w}px;height:${v.h}px;overflow:hidden;position:relative;font-family:G,Jua;word-break:keep-all}
body>*{position:absolute} .logo{display:grid;place-items:center} .logo img{max-width:100%;max-height:100%;filter:drop-shadow(0 6px 10px rgba(40,50,90,.35))}
.p{border-radius:34px;overflow:hidden;border:7px solid #fff;box-shadow:0 16px 40px rgba(40,50,90,.38)} .p img{display:block;width:100%}
.go,.go2{width:100px;height:100px;filter:drop-shadow(0 5px 6px rgba(40,50,90,.4))}
.say{left:0;right:0;text-align:center} .say span{display:inline-block;max-width:700px;padding:14px 34px 12px;border-radius:40px;background:#fffbef;border:4px solid #6b4626;color:#4d3a24;font-size:40px;line-height:1.2;white-space:nowrap}
${v.css}</style><body>
<img class="bg" src="${url(path.join(dir, `common/_card_${k}.png`))}"><div class="logo"><img src="${url(`${R}/assets/art/title/logo_${l}.webp`)}"></div>
<div class="p a"><img src="03_decor_window.png"></div><div class="p b"><img src="04b_landmark_done.png"></div>
<img class="go" src="${url(`${R}/assets/art/icons/arrow_right.webp`)}"><img class="go2" src="${url(`${R}/assets/art/icons/arrow_right.webp`)}">
<div class="say"><span>${t}</span></div></body></html>`);
      const p = await b.newPage({ viewport: { width: v.w, height: v.h } });
      await p.goto('file://' + f);
      await p.evaluate(async () => { await document.fonts.ready; await Promise.all([...document.images].map((i) => i.decode())); });
      const wide = await p.evaluate(() => document.querySelector('.say span').scrollWidth);
      if (wide > 700) console.log('!!', l, k, '문구 폭', wide);
      await p.screenshot({ path: path.join(path.resolve(dir), l, `13_card_${k}.png`) });
      await p.close(); fs.unlinkSync(f);
    }
  }));
  await b.close(); console.log('cards', langs.length * 2);
})();
