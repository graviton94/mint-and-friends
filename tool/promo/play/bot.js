// 사람처럼 플레이하는 조작기. 화면의 글자(접근성 트리)와 저장 상태를 읽고 누른다. 게임 코드 · 저장을 바꾸지 않는다.
const R = require('./words');
module.exports = (b, log) => {
  const B = {};
  const cell = i => [76 + 48 * (i % 6), (B.boardY || 338) + 48 * (i / 6 | 0)];
  const clean = s => s.replace(/\n/g, '/');
  B.ui = async () => { for (let i = 0; i < 3; i++) { try { const u = await b.ui(); if (u.length) return u.map(e => ({ ...e, t: clean(e.t), cx: e.x + e.w / 2, cy: e.y + e.h / 2 })); } catch (e) { log('ui? ' + String(e).slice(0, 80)); } await b.sleep(700); } return []; };
  B.find = (u, re, btn = false) => u.filter(e => re.test(e.t) && (!btn || e.b));
  B.home = u => B.find(u, R.shop).some(e => e.cy > 600) ;
  B.tapOn = async (e, why) => { log(`tap ${why || ''} "${e.t.slice(0, 40)}" @${e.cx | 0},${e.cy | 0}`); await b.tap(e.cx, e.cy); };
  B.tapText = async (re, wait = 2500, last = false) => { const u = await B.ui(); const f = B.find(u, re); if (!f.length) { log('no ' + re); return false; } const e = f.find(x => x.b) && !last ? f.filter(x => x.b)[0] : f[f.length - 1]; await B.tapOn(e); await b.sleep(wait); return true; };
  // 읽을 시간: 글자 수에 맞춰
  const read = t => Math.min(5200, 1500 + t.length * 55);
  // 홈이 아니면 한 걸음 나아간다. 반환: 홈이면 true
  B.step = async () => {
    const u = await B.ui(); if (!u.length) { await b.sleep(800); return false; }
    const big = u.find(e => e.w > 380 && e.h > 560 && e.t);
    const go = B.find(u, R.ok, true).filter(e => !R.no.test(e.t) && e.h < 90).sort((a, c) => c.cy - a.cy)[0];
    if (B.home(u) && !go) return true;
    if (big) {
      const bt = u.filter(e => e.b && e !== big && e.t && e.h < 90 && e.cy > 380 && !R.skip.test(e.t) && !R.no.test(e.t)).sort((a, c) => a.cy - c.cy);
      await b.sleep(read(big.t)); log('page ' + big.t.slice(0, 60));
      if (bt.length) await B.tapOn(bt[0], 'page'); else await b.tap(196, 560);
      await b.sleep(900); return false;
    }
    if (go) { await b.sleep(read(u.filter(e => !e.b).map(e => e.t).join('').slice(0, 60))); await B.tapOn(go, 'go'); await b.sleep(1600); return false; }
    // 이야기에서 대답 고르기: 아래쪽 단추 둘
    const many = u.filter(e => e.b && e.t).length > 7;
    const ch = many ? [] : u.filter(e => e.b && e.t && e.cy > 420 && e.h < 90 && !R.no.test(e.t) && !R.skip.test(e.t));
    if (big || ch.length) { await b.sleep(1800); if (ch.length) { await B.tapOn(ch[0], 'choice'); await b.sleep(1800); return false; } }
    const x = B.find(u, R.close, true)[0];
    if (x) { await b.sleep(1800); await B.tapOn(x, 'close'); await b.sleep(1400); return false; }
    log('? ' + u.map(e => e.t.slice(0, 18) + (e.b ? '*' : '')).join(' | ').slice(0, 300)); await b.tap(196, 560); await b.sleep(1500); return false;
  };
  B.settle = async (max = 40) => { for (let i = 0; i < max; i++) { if (await B.step()) { await b.sleep(900); if (await B.step()) return true; } } log('settle gave up'); return false; };
  // 저장이 새로 써질 때까지 (5초마다 저장)
  B.fresh = async () => { const t = B._at || 0; for (let i = 0; i < 16; i++) { const s = await b.state().catch(() => null); if (s && s.savedAt !== t && (!B._act || s.savedAt > B._act)) { B._at = s.savedAt; return s; } await b.sleep(450); } return b.state(); };
  const open = (s, i) => (i < 30 ? s.cells.includes(i) : (s.vault || []).includes(i));
  const wanted = s => s.orders.map(o => `${o.c}:${o.l}`);
  B.pairs = s => {
    const g = {}; s.board.forEach((it, i) => { if (!it || it.b || !open(s, i) || it.l >= 30) return; (g[`${it.c}:${it.l}`] ||= []).push(i); });
    const w = wanted(s); const out = [];
    for (const k of Object.keys(g).sort((a, c) => a.split(':')[1] - c.split(':')[1])) { const c = [...g[k]]; while (c.length >= (w.includes(k) ? 3 : 2)) out.push([c.pop(), c.shift()]); }
    return out;
  };
  B.now = () => b.now ? b.now() : Date.now();
  B.merge = async (s, max = 8) => { const p = B.pairs(s).slice(0, max); for (const [f, t] of p) { await b.drag(...cell(f), ...cell(t), 260); await b.sleep(480); } return p.length; };
  B.spawn = async n => { for (let i = 0; i < n; i++) { await b.tap(196, 645); await b.sleep(330 + (i % 3) * 60); } };
  // 부탁 줄: 전달할 수 있으면 누른다
  B.deliver = async () => { const u = await B.ui(); const f = B.find(u, R.deliver, true).filter(e => e.cy < 300)[0]; if (!f) return 0; await B.tapOn(f, 'deliver'); await b.sleep(2800); return 1; };
  const num = t => { const m = t.match(/^([\d,.]+)([KMBT]?)$/); return m ? parseFloat(m[1].replace(/,/g, '')) * ({ K: 1e3, M: 1e6, B: 1e9, T: 1e12 }[m[2]] || 1) : NaN; };
  // 꾸미기: 살 수 있는 것을 하나 산다
  B.decorate = async () => {
    if (!await B.tapText(R.decorate, 2600)) return 0;
    const u = await B.ui(); const s = await b.state(); const x = B.find(u, R.close, true)[0];
    const c = u.filter(e => e.b && e.w > 120 && e.h < 60 && e.cy > 420 && e.cy < 660 && num(e.t) <= s.stars)[0];
    if (!c) { await b.sleep(1500); if (x) await B.tapOn(x, 'close'); await b.sleep(1200); return 0; }
    await b.sleep(1600); await B.tapOn(c, 'buy'); await b.sleep(5200); await B.settle(30); return 1;
  };
  // 합치고 · 만들고 · 전달하기를 sec 초 동안
  B.play = async (sec, opt = {}) => {
    const end = Date.now() + sec * 1000; let n = 0, idle = 0;
    while (Date.now() < end) {
      if (!await B.step()) { await B.settle(25); continue; }
      const mark = B._vnow ? await B._vnow() : null; B._act = mark;
      const s = await B.fresh(); if (!s) { await b.sleep(1000); continue; }
      const m = await B.merge(s, 9);
      const empty = s.cells.filter(i => !s.board[i]).length + m;
      if (!m) {
        if (await B.deliver()) { n++; idle = 0; await B.settle(20); continue; }
        const need = B.find(await B.ui(), R.decorate, true)[0]; const cost = need && num(need.t.split('/').pop());
        if (opt.decor !== false && cost && s.stars >= cost && Date.now() > (B._dAt || 0)) { const got = await B.decorate(); if (!got) B._dAt = Date.now() + 60000; idle = 0; continue; }
      }
      if (empty > 1 && s.energy > 0) await B.spawn(Math.min(empty - 1, 7, s.energy));
      if (!m && (empty <= 1 || s.energy <= 0)) { if (++idle >= 3) { log('nothing to do e=' + s.energy); return n; } await b.sleep(1500); } else idle = 0;
      if (opt.until && opt.until(s, n)) return n;
    }
    return n;
  };
  return B;
};
