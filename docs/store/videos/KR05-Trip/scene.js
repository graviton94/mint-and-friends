// 5편 "시나몬의 별 여행": 별빛 언덕 → 밤하늘 → 집 정원, 카메라 한 대로 끝까지 (하늘을 지나 이어진다, 컷 없음)
const ASSETS = ['areas/starry_hill_bg', 'areas/yard_bg', 'landmarks/observatory_4', 'decor/telescope', 'decor/camp_tent', 'decor/moon_statue', 'decor/berry_bush', 'decor/hut', 'decor/big_tree', 'decor/lantern', 'decor/paper_lanterns', 'decor/mailbox', 'decor/bench', 'decor/acorn_lamp',
  'friends/danpung_idle', 'friends/danpung_happy', 'friends/danpung_wave', 'friends/bori_idle', 'friends/bori_happy', 'friends/kwak_idle', 'friends/kwak_happy', 'friends/dubu_idle', 'friends/dubu_happy', 'friends/nabi_idle', 'friends/nabi_happy', 'friends/kongtteok_idle', 'friends/kongtteok_happy', 'friends/mochi_idle', 'friends/mochi_happy', 'title/logo_ko'];
// 글자가 긴 언어는 대사를 읽을 시간을 더 준다 (한국어 30.5초, 나머지 32초). L1: 민트 대사부터, L2: 다 같이 별을 볼 때부터 늦어지는 초 (sound.py 와 같은 값)
const LONG = LANG !== 'ko', BOO = LONG ? 19.5 : 19.6, L1 = LONG ? .7 : 0, L2 = LONG ? 1.5 : 0;
const DUR = 30.5 + L2, UP = 2000, TOP = -60; // UP: 카메라가 하늘로 올라가는 높이
const NIGHT = '#7787cc';
function setup(S) {
  const bg = (n, w, stops) => { const h = w / 1.5, c = canvas(w, h), x = c.getContext('2d'); x.imageSmoothingQuality = 'high'; x.filter = 'blur(1.6px)'; x.drawImage(IMG[n], -4, -4, w + 8, h + 8); x.filter = 'none'; if (stops) { x.globalCompositeOperation = 'multiply'; const g = x.createLinearGradient(0, 0, 0, h); for (const [p, k] of stops) g.addColorStop(p, k); x.fillStyle = g; x.fillRect(0, 0, w, h); } x.globalCompositeOperation = 'destination-in'; const e = x.createLinearGradient(0, 0, 0, 46); e.addColorStop(0, 'rgba(0,0,0,0)'); e.addColorStop(1, '#000'); x.fillStyle = e; x.fillRect(0, 0, w, h); return c; }; // 맨 위는 밤하늘로 스며든다
  S.hill = bg('areas/starry_hill_bg', 3060, [[0, '#ffffff'], [.3, '#ffffff'], [.38, '#b9c4ee'], [1, '#8f9fd8']]);
  S.yard = bg('areas/yard_bg', 3060, [[0, '#3d3b71'], [.2, '#4a4f92'], [.31, '#6a76b8'], [.36, '#7f93d2'], [.7, '#7288c6'], [1, '#5a6cae']]);
  // 해 질 녘 (처음에만): 하늘은 분홍, 땅은 노을빛
  const c = canvas(8, 1024), x = c.getContext('2d'), g = x.createLinearGradient(0, 0, 0, 1024); for (const [p, k] of [[0, '#6f5aa8'], [.14, '#b06fae'], [.26, '#f09a92'], [.34, '#ffc48a'], [.42, '#b98a86'], [1, '#6e5a86']]) g.addColorStop(p, k); x.fillStyle = g; x.fillRect(0, 0, 8, 1024); S.dusk = c;
  const d = (n, w, amt = .5, blur = 0) => graded(IMG[n], w, NIGHT, amt, blur);
  S.d = { obs: d('landmarks/observatory_4', 600, .45, .6), scope: d('decor/telescope', 400, .35), tent: d('decor/camp_tent', 430, .3, .4), moon: d('decor/moon_statue', 330, .35, .4), bush: d('decor/berry_bush', 620, .75, 9),
    hut: d('decor/hut', 460, .45, .6), tree: d('decor/big_tree', 520, .6, .5), lamp: d('decor/lantern', 330, .35), paper: d('decor/paper_lanterns', 400, .3, .4), mail: d('decor/mailbox', 250, .5), bench: d('decor/bench', 330, .5) };
  S.f = {}; for (const n of ASSETS.filter(n => n.startsWith('friends/'))) S.f[n.slice(8)] = graded(IMG[n], 512, '#a9acdf', .42);
}
const screen = (ctx, f) => { ctx.save(); ctx.globalCompositeOperation = 'screen'; f(); ctx.restore(); };
// 별똥별: a 초에 나타나 d 초 동안 (x0, y0) → (x1, y1)
function comet(ctx, t, a, d, x0, y0, x1, y1, size = 1) {
  const u = (t - a) / d; if (u <= 0 || u >= 1.35) return; const k = clamp(u), hx = lerp(x0, x1, k), hy = lerp(y0, y1, k), tail = clamp(k * 3) * (1 - clamp((u - 1) / .35)), L = .42, al = Math.min(1, u * 6) * (1 - clamp((u - .85) / .5));
  screen(ctx, () => { const tx = hx - (x1 - x0) * L * tail, ty = hy - (y1 - y0) * L * tail, g = ctx.createLinearGradient(hx, hy, tx, ty); g.addColorStop(0, `rgba(255,250,224,${.95 * al})`); g.addColorStop(.3, `rgba(255,226,160,${.45 * al})`); g.addColorStop(1, 'rgba(180,190,255,0)');
    const n = Math.hypot(hx - tx, hy - ty) || 1, nx = -(hy - ty) / n * 7 * size, ny = (hx - tx) / n * 7 * size; ctx.fillStyle = g; ctx.beginPath(); ctx.moveTo(hx + nx, hy + ny); ctx.lineTo(tx, ty); ctx.lineTo(hx - nx, hy - ny); ctx.arc(hx, hy, 7 * size, 0, 6.3); ctx.fill();
    glow(ctx, hx, hy, 70 * size, '255,236,180', .9 * al); glow(ctx, hx, hy, 22 * size, '255,255,240', al);
    for (let i = 0; i < 14; i++) { const v = k - .04 - rnd(i) * .4; if (v > 0) glow(ctx, lerp(x0, x1, v) + (rnd(i + 5) - .5) * 34, lerp(y0, y1, v) + (rnd(i + 8) - .5) * 34 + (k - v) * 60, 9 * size, '255,232,170', al * (1 - (k - v) / .5) * .8); } });
}
function draw(ctx, t, S) {
  const up = t < 14.8 ? span(t, 12.2, 14.9) * UP : (1 - span(t, 14.7, 17.5)) * UP, home = on(t, 14.8); // 그림이 모두 화면 밖인 하늘 한가운데서 언덕 → 집으로 바꾼다
  const [cx, cy, z] = t < 14.8 ? track([[0, [-215, 1150, 1.3]], [5.2, [470, 1150, 1.22]], [6.9, [540, 960, 1]], [8.6, [540, 960, 1]], [10.4, [560, 1040, 1.1]], [12.2, [540, 960, 1]]], t) : track([[19, [540, 960, 1]], [21.4, [555, 1030, 1.06]], [24.6 + L1, [550, 1020, 1.05]], [26.2 + L2, [540, 960, 1]]], t);
  const world = (p, f) => { ctx.save(); const zz = 1 + (z - 1) * p; ctx.translate(W / 2, H / 2); ctx.scale(zz, zz); ctx.translate(-(W / 2 + (cx - W / 2) * p), -(H / 2 + (cy - H / 2) * p) + up); f(); ctx.restore(); };
  // 하늘: 배경 그림 위로 이어지는 밤하늘, 은하수
  world(.55, () => { const g = ctx.createLinearGradient(0, TOP - UP - 200, 0, TOP + 8); g.addColorStop(0, '#111644'); g.addColorStop(.6, '#1a2358'); g.addColorStop(1, '#233271'); ctx.fillStyle = g; ctx.fillRect(-1700, TOP - UP - 400, 3500, UP + 520);
    screen(ctx, () => { ctx.translate(540, -1010); ctx.rotate(-.5); ctx.scale(1, .42); glow(ctx, 0, 0, 1700, '110,115,215', .3); glow(ctx, 260, 60, 950, '200,150,220', .2); glow(ctx, -340, -40, 800, '140,185,255', .18); }); });
  world(.55, () => { if (home) ctx.drawImage(S.yard, -1400, TOP); else { ctx.drawImage(S.hill, -1650, TOP); screen(ctx, () => glow(ctx, 806, 142, 420, '255,226,150', .3)); } });
  // 별: 하늘 전체에, 천천히 반짝인다
  const dusk = 1 - span(t, .6, 6);
  world(.55, () => { for (let i = 0; i < 250; i++) { const y = TOP - UP - 100 + rnd(i + 40) * (UP + 560), x = -700 + rnd(i) * 2500, big = rnd(i + 70) > .86, a = (.45 + .55 * Math.sin(t * (.8 + rnd(i + 3)) + i)) * .5 + .4; ctx.save(); ctx.globalCompositeOperation = 'screen'; const k = a * (y > 0 ? 1 - .85 * dusk : 1) * (y > 330 ? clamp((500 - y) / 170) : 1); glow(ctx, x, y, big ? 13 : 6, big ? '255,240,200' : '225,232,255', k); if (big) glow(ctx, x, y, 34, '255,226,170', k * .3); ctx.restore(); } });
  if (dusk > 0) world(.55, () => { ctx.save(); ctx.globalAlpha = dusk * .8; ctx.globalCompositeOperation = 'soft-light'; ctx.drawImage(S.dusk, -1650, TOP, 3060, 2040); ctx.globalAlpha = dusk * .62; ctx.globalCompositeOperation = 'screen'; ctx.beginPath(); ctx.rect(-1650, TOP, 3060, 760); ctx.clip(); const g = ctx.createLinearGradient(0, TOP, 0, 700); g.addColorStop(0, 'rgba(110,70,150,.7)'); g.addColorStop(.6, 'rgba(240,130,130,.85)'); g.addColorStop(.88, 'rgba(255,180,110,.8)'); g.addColorStop(1, 'rgba(255,180,110,0)'); ctx.fillStyle = g; ctx.fillRect(-1650, TOP, 3060, 760); ctx.restore(); });
  comet(ctx, t, 5.9, 1.5, 1010, 90 + up, 200, 430 + up);
  comet(ctx, t, 13.9, 1.6, 180, 420, 860, 760, .7); // 하늘을 지날 때 작은 별똥별
  for (const [a, x, y, s] of [[24.6 + L2, 1020, 60, 1], [25.5 + L2, 700, 120, .7], [28.2 + L2, 330, 40, .6]]) comet(ctx, t, a, 1.5, x, y, x - 620, y + 270, s);
  if (t < 14.8) hill(ctx, t, S, world, dusk); else yard(ctx, t, S, world);
  world(1.5, () => { ctx.globalAlpha = .95; ctx.drawImage(S.d.bush, -360, 1560); ctx.drawImage(S.d.bush, 830, 1610); if (t < 8) { ctx.drawImage(S.d.bush, -1250, 1590); } ctx.globalAlpha = 1; });
  // 반딧불
  world(1.1, () => screen(ctx, () => { for (let i = 0; i < 26; i++) { const x = -700 + rnd(i + 11) * 1900 + Math.sin(t * .5 + i) * 60, y = 900 + rnd(i + 21) * 850 + Math.sin(t * .8 + i * 2) * 36, a = Math.max(0, Math.sin(t * (1 + rnd(i + 4)) + i * 3)); glow(ctx, x, y, 26, '255,232,130', a * .5); glow(ctx, x, y, 8, '255,250,200', a); } }));
  let g = ctx.createRadialGradient(540, 1060, 620, 540, 1000, 1350); g.addColorStop(0, 'rgba(18,22,66,0)'); g.addColorStop(1, 'rgba(18,22,66,.5)'); ctx.fillStyle = g; ctx.fillRect(0, 0, W, H);
  const top = span(t, 15, 16.5); if (top > 0) { g = ctx.createLinearGradient(0, 0, 0, 640); g.addColorStop(0, `rgba(16,20,66,${.5 * top})`); g.addColorStop(1, 'rgba(16,20,66,0)'); ctx.fillStyle = g; ctx.fillRect(0, 0, W, 640); }
  say(ctx, t, TEXT.go, -.7, 4.9, 1480);
  say(ctx, t, TEXT.star, 6.1, 8.7, 1560);
  talk(ctx, t, TEXT.wish, LONG ? 8.9 : 9, LONG ? 12.7 : 12.1, 1540, TEXT.who[1]);
  say(ctx, t, TEXT.home, 15.7, 19.2, 270);
  talk(ctx, t, TEXT.boo, BOO, LONG ? 22.9 : 22.3, 300, TEXT.who[1]);
  talk(ctx, t, TEXT.mint, 22.7 + L1, 25.5 + L2, 300, TEXT.who[0]);
  ending(ctx, t, 25.7 + L2);
  const f = 1 - span(t, 0, .35); if (f > 0) { ctx.fillStyle = `rgba(20,26,78,${f * .35})`; ctx.fillRect(0, 0, W, H); }
}
// 불빛 아래 땅이 밝아진다
const pool = (ctx, x, y, r, a) => { ctx.save(); ctx.globalCompositeOperation = 'soft-light'; ctx.translate(x, y); ctx.scale(1, .34); glow(ctx, 0, 0, r, '255,196,110', a); ctx.restore(); };
function hill(ctx, t, S, world, dusk) {
  world(.8, () => { shadow(ctx, 190, 985, 520, .45); put(ctx, S.d.obs, 190, 1000); screen(ctx, () => { glow(ctx, 190, 760, 360, '255,206,130', .22); }); });
  world(1, () => {
    shadow(ctx, -330, 1090, 400, .45); put(ctx, S.d.tent, -330, 1100); screen(ctx, () => glow(ctx, -330, 1000, 330, '255,190,96', .5 * flick(t * .5)));
    shadow(ctx, 900, 1090, 300, .4); put(ctx, S.d.moon, 900, 1100); screen(ctx, () => glow(ctx, 900, 960, 300, '255,226,140', .35));
    pool(ctx, 760, 1400, 460, .7);
    shadow(ctx, 800, 1395, 380, .5); put(ctx, S.d.scope, 800, 1405, { flip: true }); screen(ctx, () => glow(ctx, 720, 1330, 240, '255,196,100', .5 * flick(t * .5)));
    const joy = on(t, 6.7) * (1 - on(t, 8.7)) + on(t, 10.1) * (1 - on(t, 12.6));
    friend(ctx, S, t, { path: [[-.6, -430], [5.4, 420]], y: 1420, w: 440, flip: true, hop: hopAt([6.7, 7.2, 10.1]), look: () => [['danpung_idle', joy ? 0 : 1], ['danpung_happy', joy ? 1 : 0]] });
    if (dusk > 0) { ctx.save(); ctx.globalCompositeOperation = 'soft-light'; glow(ctx, 300, 900, 1500, '255,170,110', .35 * dusk); ctx.restore(); }
  });
}
function yard(ctx, t, S, world) {
  // 놀래 주는 시각: 대사 둘째 줄이 나올 때 (talk 와 같은 빠르기)
  const n = TEXT.boo.map(l => l.replace(/ /g, '').length), boo = BOO + n[0] * Math.min(.1, 2 / (n[0] + n[1])) + .35, wow = boo + .22, r = on(t, wow);
  const pal = (id, x, y, w, ph, d) => { const h = on(t, wow + d) * (1 - on(t, 22.6 + L1 + d)) || on(t, 25 + L2 + d); friend(ctx, S, t, { path: [[0, x]], y, w, ph, flip: t >= wow + d, hop: hopAt([wow + d, 25 + L2 + d]), look: () => [[id + '_idle', h ? 0 : 1], [id + '_happy', h ? 1 : 0]] }); };
  world(.85, () => { shadow(ctx, 250, 935, 430, .45); put(ctx, S.d.hut, 250, 940); screen(ctx, () => glow(ctx, 220, 840, 260, '255,186,90', .5)); });
  world(1, () => {
    shadow(ctx, 880, 1020, 480, .5); put(ctx, S.d.tree, 880, 1030);
    shadow(ctx, 575, 985, 360, .4); put(ctx, S.d.paper, 575, 1000); screen(ctx, () => glow(ctx, 575, 890, 330, '255,206,120', .6 * flick(t * .4)));
    shadow(ctx, 990, 1190, 220, .45); put(ctx, S.d.lamp, 990, 1200); screen(ctx, () => glow(ctx, 990, 1010, 430, '255,190,96', .6 * flick(t * .5)));
    pool(ctx, 640, 1330, 720, 1);
    pal('dubu', 150, 1160, 370, .4, .06); pal('nabi', 455, 1165, 365, 1.3, .12); pal('mochi', 745, 1180, 360, 2.6, .03);
    pal('kwak', 200, 1410, 410, .2, .09);
    const mt = on(t, 22.7 + L1);
    { const h = r * (1 - on(t, 22.4 + L1)) || mt; friend(ctx, S, t, { path: [[0, 560]], y: 1420, w: 430, ph: .9, flip: !!r, hop: hopAt([wow, 22.8 + L1, 25 + L2]), look: () => [['bori_idle', h ? 0 : 1], ['bori_happy', h ? 1 : 0]] }); }
    // 시나몬: 오른쪽에서 살금살금 → 왁!
    const j = on(t, boo); friend(ctx, S, t, { path: [[17.6, 1420], [boo - .25, 985], [boo + .1, 880]], y: 1440, w: 440, ph: 1.6, hop: hopAt([boo, boo + .55, 25.1 + L2]), look: () => { const w = j && !(t > 22.3 + L1 && t < 23.4 + L1); return [['danpung_idle', w ? 0 : 1], ['danpung_happy', w ? 1 : 0]]; } });
    pal('kongtteok', 285, 1700, 370, 2.1, .15);
  });
}
