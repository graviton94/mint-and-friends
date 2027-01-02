// 사람처럼 플레이하는 조작기. 화면의 글자(접근성 트리)와 저장 상태를 읽고 누른다. 게임 코드 · 저장을 바꾸지 않는다.
const R = require('./words');
module.exports = (b, log) => {
  const B = { ch: () => { }, seen: new Set() };
  B.first = (k, n) => { if (!B.seen.has(k)) { B.seen.add(k); B.ch(n || k); } };
  // 화면 자리: 기기마다 위아래 여백이 달라 홈에서 한 번 잰다 (기본값은 393x699)
  B.g = { x: 47, y: 309, w: 298, by: 653, ty: 29, gy: 89 };
  const cell = i => [B.g.x + B.g.w * (29 + 48 * (i % 6)) / 298, B.g.y + B.g.w * (29 + 48 * (i / 6 | 0)) / 298];
  B.geo = u => {
    const sh = B.find(u, R.shop, true)[0]; if (sh) B.g.by = sh.cy;
    const bd = u.find(e => e.w > 220 && e.w < 340 && Math.abs(e.w - e.h) < 3 && e.cy > 300); if (bd) Object.assign(B.g, { x: bd.x, y: bd.y, w: bd.w });
    const lv = u.find(e => /^\d+$/.test(e.t) && e.cx < 60 && e.cy < 110 && e.w < 60); if (lv) B.g.ty = lv.cy;
    const gt = u.find(e => /\d\/\d/.test(e.t) && e.cy > 60 && e.cy < 170 && e.w > 120); if (gt) B.g.gy = gt.cy + 2;
  };
  const clean = s => s.replace(/\n/g, '/');
  B.ui = async () => { for (let i = 0; i < 3; i++) { try { const u = await b.ui(); if (u.length) return B.u = u.map(e => ({ ...e, t: clean(e.t), cx: e.x + e.w / 2, cy: e.y + e.h / 2 })); } catch (e) { log('ui? ' + String(e).slice(0, 80)); } await b.sleep(700); } return []; };
  B.find = (u, re, btn = false) => u.filter(e => re.test(e.t) && (!btn || e.b));
  B.home = u => B.find(u, R.shop).some(e => e.cy > 600) ;
  B.tapOn = async (e, why) => { log(`tap ${why || ''} "${e.t.slice(0, 40)}" @${e.cx | 0},${e.cy | 0}`); await b.tap(e.cx, e.cy); };
  B.tapText = async (re, wait = 2500, last = false) => { const u = await B.ui(); const f = B.find(u, re); if (!f.length) { log('no ' + re); return false; } const e = f.find(x => x.b) && !last ? f.filter(x => x.b)[0] : f[f.length - 1]; await B.tapOn(e); await b.sleep(wait); return true; };
  // 읽을 시간: 글자 수에 맞춰
  const read = t => Math.min(5200, 1500 + t.length * 55);
  B.back = () => b.back ? b.back() : b.tap(25, 30);
  // 홈이 아니면 한 걸음 나아간다. 반환: 홈이면 true
  B.step = async () => {
    const u = await B.ui(); if (!u.length) { await b.sleep(800); return false; }
    const big = u.find(e => e.w > 380 && e.h > 560 && e.t && e.t !== '대화상자');
    const pf = B.prefer && B.prefer(u); if (pf) { await b.sleep(2500); await B.tapOn(pf, 'prefer'); await b.sleep(2200); return false; }
    const go = B.find(u, R.ok, true).filter(e => !R.no.test(e.t) && e.h < 90).sort((a, c) => c.cy - a.cy)[0];
    if (B.find(u, R.field).length) {
      B.first('졸업 정원 꾸미기'); await b.sleep(1500);
      const its = u.filter(e => e.b && e.t && e.h > 90 && e.h < 130 && e.w > 100 && e.w < 140 && e.cy < 680);
      for (const [i, p] of [[0, [110, 205]], [2, [285, 200]], [4, [200, 255]]]) { if (!its[i]) continue; await B.tapOn(its[i], 'place'); await b.sleep(1800); await b.drag(196, 187, p[0], p[1], 600); await b.sleep(1500); }
      await b.sleep(1500); await B.back(); await b.sleep(2500); return false;
    }
    const pick = B.find(u, R.pick)[0];
    if (pick) { const c = u.filter(e => e.b && e.h > 90 && e.h < 200 && e.cy > pick.cy && e.t)[0]; if (c) { await b.sleep(1800); B.first('첫 장식 고르기'); await B.tapOn(c, 'pick'); await b.sleep(5000); return false; } }
    if (B.home(u) && !go) { B.geo(u); return true; }
    if (big) {
      const bt = u.filter(e => e.b && e !== big && e.t && e.h < 90 && e.cy > 380 && !R.skip.test(e.t) && !R.no.test(e.t)).sort((a, c) => a.cy - c.cy);
      await b.sleep(read(big.t)); log('page ' + big.t.slice(0, 60)); if (!B.find(u, /^(받기|확인)$/).length) B.first('이야기: ' + big.t.split('/')[0]);
      if (bt.length) await B.tapOn(bt[0], 'page'); else await b.tap(196, 560);
      await b.sleep(900); return false;
    }
    if (go) { await b.sleep(read(u.filter(e => !e.b).map(e => e.t).join('').slice(0, 60))); await B.tapOn(go, 'go'); await b.sleep(1600); return false; }
    // 이야기에서 대답 고르기: 아래쪽 단추 둘
    const many = u.filter(e => e.b && e.t).length > 7;
    const ch = many ? [] : u.filter(e => e.b && e.t && e.cy > 420 && e.h < 90 && !R.no.test(e.t) && !R.skip.test(e.t) && !/\?$/.test(e.t));
    B._rep = ch[0] && ch[0].t === B._lastCh ? (B._rep || 0) + 1 : 0; B._lastCh = ch[0] && ch[0].t; if (B._rep > 2) { B._rep = 0; await B.back(); await b.sleep(1500); return false; }
    if (big || ch.length) { await b.sleep(1800); if (ch.length) { await B.tapOn(ch[0], 'choice'); await b.sleep(1800); return false; } }
    const x = B.find(u, R.close, true)[0];
    if (x) { await b.sleep(1800); await B.tapOn(x, 'close'); await b.sleep(1400); return false; }
    log('? ' + u.map(e => e.t.slice(0, 18) + (e.b ? '*' : '')).join(' | ').slice(0, 300)); if (u.filter(e => e.b && e.t).length > 7) await B.back(); else await b.tap(196, 560); await b.sleep(1500); return false;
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
  B.visitor = async () => (await B.ui()).filter(e => e.b && !e.t && e.w > 34 && e.w < 110 && e.cy > 140 && e.cy < 295 && Math.abs(e.h / e.w - .95) < .018); // 손님 칸만 가로 2 : 세로 1.9
  B.now = () => b.now ? b.now() : Date.now();
  // 게임 안 다이아로 사는 확인 창만 누른다 (돈으로 사는 것은 '₩' 가 있어 걸리지 않는다)
  B.gem = async () => { const g = B.find(await B.ui(), /^구매\s+[\d,]+$/, true)[0]; if (g) { await B.tapOn(g, 'gem'); await b.sleep(3000); } return !!g; };
  // 에너지가 떨어지면 게임 안 다이아로 채운다 (광고 · 결제는 누르지 않는다)
  B.refill = async s => {
    if ((s.gems || 0) < 60) return false; await b.tap(196, B.g.by); await b.sleep(900); let u = await B.ui(); if (B.home(u)) { await b.tap(196, B.g.by); await b.sleep(2200); u = await B.ui(); }
    if (!B.find(u, /^에너지$/).length) return false; const c = B.find(u, /^\d+$/, true).filter(e => e.cx > 196 && e.cy > 180 && e.cy < 340)[0]; if (!c || num(c.t) > s.gems) { await B.close(); return false; }
    B.first('다이아로 에너지 채우기'); await b.sleep(2000); await B.tapOn(c, 'refill'); await b.sleep(2200); await B.gem(); await B.close(); return true;
  };
  // 읽은 판에서 차례로 이어 합친다 (합친 것은 한 단계 위로 보고 계속)
  B.merge = async (s, max = 12) => {
    const t = { ...s, board: s.board.map(x => x && { ...x }) }; let n = 0;
    while (n < max) { const p = B.pairs(t)[0]; if (!p) break; const [f, to] = p; B.first('첫 합치기'); await b.drag(...cell(f), ...cell(to), 240); await b.sleep(420); t.board[to].l++; t.board[f] = null; n++; }
    return n;
  };
  B.spawn = async n => { for (let i = 0; i < n; i++) { await b.tap(196, B.g.by - 8); await b.sleep(330 + (i % 3) * 60); } };
  // 부탁 줄: 전달할 수 있으면 누른다
  B.deliver = async () => { const u = await B.ui(); const f = B.find(u, R.deliver, true).filter(e => e.cy < 300)[0]; if (!f) return 0; B.first('첫 부탁 전달'); await B.tapOn(f, 'deliver'); await b.sleep(2800); B.given = (B.given || 0) + 1; return 1; };
  const num = t => { const m = t.match(/^([\d,.]+)([KMBT]?)$/); return m ? parseFloat(m[1].replace(/,/g, '')) * ({ K: 1e3, M: 1e6, B: 1e9, T: 1e12 }[m[2]] || 1) : NaN; };
  B.num = num;
  // 꾸미기: 살 수 있는 것을 하나 산다
  B.decorate = async () => {
    if (!await B.tapText(R.decorate, 2600)) return 0;
    const u = await B.ui(); const s = await b.state(); const x = B.find(u, R.close, true)[0];
    const c = u.filter(e => e.b && e.w > 120 && e.h < 60 && e.cy > 420 && e.cy < 660 && num(e.t) <= s.stars)[0];
    if (!c) { await b.sleep(1500); if (x) await B.tapOn(x, 'close'); await b.sleep(1200); return 0; }
    await b.sleep(1600); B.bought = (B.bought || 0) + 1; B.ch(`장식 놓기 ${B.bought}`); await B.tapOn(c, 'buy'); await b.sleep(5200); await B.settle(30); return 1;
  };
  B.close = async () => { for (let i = 0; i < 6; i++) { const u = await B.ui(); if (B.home(u)) return true; const x = B.find(u, R.close, true)[0]; if (x) await B.tapOn(x, 'close'); else await B.back(); await b.sleep(1500); } return B.home(await B.ui()); };
  B.scroll = async (dy, x = 196, y = 560) => { await b.drag(x, y, x, y - dy, 700); await b.sleep(1300); };
  B.menu = async (re, wait = 3000) => { await b.tap(362, B.g.ty); await b.sleep(1800); return B.tapText(re, wait); };
  // 부탁 바꾸기: 만들 수 없는 부탁을 눌러 창을 열고 '더 쉽게!' 또는 '더 많이!'
  B.bubbles = async () => (await B.ui()).filter(e => e.b && /^[\d,.KM]+$/.test(e.t) && e.w > 70 && e.w < 130 && e.h > 40 && e.h < 70 && e.cy < 300);
  B.swap = async (re, which = 0) => {
    for (let i = 0; i < 4; i++) {
      const bb = (await B.bubbles()).sort((x, y) => num(x.t) - num(y.t)); if (!bb.length) { await b.sleep(2500); continue; }
      const t = bb[which === 'max' ? (bb.length * 9 - 1 - i) % bb.length : i % bb.length]; await B.tapOn(t, 'order'); await b.sleep(3200);
      const u = await B.ui(); const c = B.find(u, re, true)[0]; if (!c) { log('order window? ' + u.filter(e => e.b).map(e => e.t).join('|').slice(0, 160)); await B.close(); continue; }
      await b.sleep(1200); await B.tapOn(c, 'swap'); await b.sleep(4200); await B.close(); return true;
    } return false;
  };
  // 이벤트 정원이 먼저 보이면 내 정원으로 넘긴다
  B.own = async () => { for (let i = 0; i < 2; i++) { const u = await B.ui(); if (!B.find(u, /^온천 정원/).some(e => e.cy < 120)) return; await b.tap(47, B.g.gy); await b.sleep(2600); } };
  // 가장 가까운 부탁에 맞는 바구니로 넘긴다
  B.basket = async s => {
    if ((s.bSeen || []).length < 2 && s.basket === 0) return; const has = c => s.board.reduce((a, x) => a + (x && !x.b && x.c === c ? 2 ** x.l : 0), 0);
    const o = [...s.orders].map(o => [Math.max(0, 1 - has(o.c) / 2 ** o.l) * 2 ** o.l, o]).sort((x, y) => x[0] - y[0])[0]; if (!o) return;
    const want = o[1].c >> 1, now = s.basket > 2 ? s.basket >> 1 : s.basket, unit = 1; if (want === now || !(s.bSeen || []).includes(want)) return;
    for (let i = 0; i < Math.abs(want - now) / unit; i++) { await b.tap(want > now ? 243 : 149, B.g.by + 6); await b.sleep(900); } log(`basket ${now} > ${want}`);
  };
  // 강화: 지금 살 수 있는 것을 위에서부터
  B.upgrade = async (n = 3) => {
    if (!await B.menu(/^강화/, 3000)) return B.close(); B.ch('강화');
    for (let i = 0; i < n; i++) { const s = await b.state(); const c = (await B.ui()).filter(e => e.b && e.cx > 280 && e.w < 120 && e.h < 60 && e.cy > 230 && e.cy < 670 && num(e.t.split('/').pop()) <= s.coins * .6)[0]; if (!c) break; await B.tapOn(c, 'upgrade'); await b.sleep(1500); }
    await b.sleep(800); await B.close(); await B.settle(10);
  };
  // 소식함의 한 칸을 열고 받을 것을 받는다
  B.inbox = async (re, name, take = /^(모두 받기|받기)/, n = 2) => { await B.close(); await b.tap(314, B.g.ty); await b.sleep(2200); if (!await B.tapText(re, 3000)) return B.close(); B.ch(name); await b.sleep(1500); for (let i = 0; i < n; i++) { const c = B.find(await B.ui(), take, true).filter(e => e.cy < 680)[0]; if (!c) break; await B.tapOn(c, 'claim'); await b.sleep(3000); for (let k = 0; k < 4; k++) { const g = B.find(await B.ui(), /^(확인|좋아.*|고마워!?|받기 완료)$/, true)[0]; if (!g) break; await b.sleep(1200); await B.tapOn(g, 'ok'); await b.sleep(1800); } } await B.close(); };
  // 합치고 · 만들고 · 전달하기를 sec 초 동안
  B.play = async (sec, opt = {}) => {
    const end = Date.now() + sec * 1000; let n = 0, idle = 0;
    while (Date.now() < end) {
      if (!await B.step()) { await B.settle(25); continue; }
      if (B.find(B.u, R.deliver, true).some(e => e.cy < 300)) { if (await B.deliver()) { n++; idle = 0; await B.settle(20); continue; } }
      const mark = B._vnow ? await B._vnow() : null; B._act = mark;
      const s = await B.fresh(); if (!s) { await b.sleep(1000); continue; }
      const need = B.find(B.u, R.decorate, true)[0]; const cost = need && num(need.t.split('/').pop());
      if (opt.decor !== false && cost && s.stars >= cost && Date.now() > (B._dAt || 0)) { const got = await B.decorate(); if (!got) B._dAt = Date.now() + 60000; idle = 0; continue; }
      const m = await B.merge(s);
      const empty = s.cells.filter(i => !s.board[i]).length + m;
      await B.basket(s);
      log(`cycle e=${s.energy} m=${m} empty=${empty} st=${s.stars}`);
      if (empty > 1 && s.energy > 0) await B.spawn(Math.min(empty - 1, 9, s.energy));
      if (!m && (empty <= 1 || s.energy <= 0)) { if (++idle >= 2 && s.energy <= 0 && empty > 1 && !opt.dry && await B.refill(s)) { idle = 0; continue; } if (idle >= 3) { log('nothing to do e=' + s.energy); return n; } await b.sleep(1500); } else idle = 0;
      if (opt.until && opt.until(s, n)) return n;
    }
    return n;
  };
  return B;
};
