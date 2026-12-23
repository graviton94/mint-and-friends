// 4편 "바질의 첫 겨울옷": 눈 오는 저녁 정원, 카메라 한 대로 끝까지 (컷 없음)
const ASSETS = ['areas/snow_village_bg', 'decor/chimney_cottage_winter', 'decor/winter_tree_winter', 'decor/lantern_winter', 'decor/campfire_winter', 'decor/snowman_winter', 'decor/bench_winter', 'decor/berry_bush_winter',
  'friends/kwak_idle', 'friends/kwak_winter_idle', 'friends/kwak_winter_happy', 'friends/bori_winter_idle', 'friends/bori_winter_happy', 'friends/dubu_winter_idle', 'friends/nabi_winter_idle', 'friends/kongtteok_winter_idle', 'friends/mochi_winter_idle', 'title/logo_ko'];
const DUR = 26;
const NIGHT = '#7787cc';
function setup(S) {
  // 배경: 낮 그림을 눈 오는 저녁으로
  const bw = 2880, bh = 1920, c = canvas(bw, bh), x = c.getContext('2d');
  x.imageSmoothingQuality = 'high'; x.filter = 'blur(1.6px)'; x.drawImage(IMG['areas/snow_village_bg'], 0, 0, bw, bh); x.filter = 'none';
  x.globalCompositeOperation = 'multiply'; const g = x.createLinearGradient(0, 0, 0, bh);
  g.addColorStop(0, '#2c377c'); g.addColorStop(.3, '#5a63b0'); g.addColorStop(.42, '#a3a8e0'); g.addColorStop(.7, '#9db0e8'); g.addColorStop(1, '#7488cc'); x.fillStyle = g; x.fillRect(0, 0, bw, bh);
  x.globalCompositeOperation = 'screen'; for (const [wx, wy, r] of [[430, 290, 60], [745, 300, 70], [870, 330, 50], [945, 303, 45], [1028, 253, 40], [1232, 281, 60], [505, 312, 45], [560, 314, 45]]) glow(x, wx * 1.875, wy * 1.875, r * 1.875, '255,190,90', .55);
  S.bg = c;
  const d = (n, w, amt = .5, blur = 0) => graded(IMG[n], w, NIGHT, amt, blur);
  S.cottage = d('decor/chimney_cottage_winter', 470, .5, .7); S.tree = d('decor/winter_tree_winter', 520, .5, .5);
  S.lamp = d('decor/lantern_winter', 330, .4); S.fire = d('decor/campfire_winter', 330, .15); S.snowman = d('decor/snowman_winter', 290, .5); S.bench = d('decor/bench_winter', 340, .5);
  S.bush = d('decor/berry_bush_winter', 620, .75, 9);
  S.f = {}; for (const n of ASSETS.filter(n => n.startsWith('friends/'))) S.f[n.slice(8)] = graded(IMG[n], 512, '#a9acdf', .42);
}
// 발 위치(x, y) 기준으로 그린다. o: w, flip, sy, tilt, a
function put(ctx, c, x, y, o = {}) {
  const k = (o.w || c.w) / c.w; ctx.save(); ctx.globalAlpha = o.a ?? 1; ctx.translate(x, y); ctx.rotate(o.tilt || 0); ctx.scale((o.flip ? -1 : 1) * k * (o.sx || 1), k * (o.sy || 1));
  ctx.drawImage(c, -c.w / 2 - c.pad, -c.h * .955 - c.pad); ctx.restore();
}
// 친구: 숨쉬기 + 걷기. path = [[t, x], ...]
function friend(ctx, S, t, o) {
  const x = track(o.path, t), v = (track(o.path, t + .06) - track(o.path, t - .06)) / .12, go = clamp(Math.abs(v) / 90);
  const ph = t * Math.PI * 2.1 + (o.ph || 0), up = Math.abs(Math.sin(ph)) * go, hop = (o.hop ? o.hop(t) : 0), h = up * 24 + hop * 46;
  const sy = 1 + Math.sin(t * 2.3 + (o.ph || 0)) * .011 * (1 - go) + (up - .45) * .05 * go + hop * .03, tilt = Math.sin(ph) * .028 * go + Math.sin(t * 1.1 + (o.ph || 0)) * .006 + (o.shiver ? o.shiver(t) : 0);
  shadow(ctx, x, o.y - 4, o.w * .66 * (1 - h / 260), .5 * (1 - h / 160) * (o.a ? o.a(t) : 1));
  for (const [name, a] of o.look(t)) if (a > .003) put(ctx, S.f[name], x, o.y - h, { w: o.w, flip: o.flip, sy, sx: 2 - sy, tilt, a: a * (o.a ? o.a(t) : 1) });
}
const flick = t => .88 + .07 * Math.sin(t * 7.3) + .05 * Math.sin(t * 13.1 + 1);
// 말하는 친구 이름표
function name(ctx, s, y, a) { if (a <= 0) return; ctx.save(); ctx.globalAlpha = a; ctx.font = '46px Stage'; ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; const w = ctx.measureText(s).width + 56; ctx.fillStyle = '#ffd76a'; ctx.beginPath(); ctx.roundRect(W / 2 - w / 2, y - 34, w, 68, 34); ctx.fill(); ctx.fillStyle = ctx.strokeStyle = '#4a2e1c'; ink(ctx, s, W / 2, y + 2); ctx.restore(); }
// 대사: 글자가 한 자씩 톡톡 뜬다 (소리는 sound.py 의 TALK 와 같은 빠르기: 한 자 0.1초, 글자가 20자를 넘으면 모두 2초 안에, 줄 사이 0.35초)
function talk(ctx, t, lines, a, b, y, who) {
  const k = Math.min(span(t, a - .3, a), 1 - span(t, b - .5, b)); if (k <= 0) return; name(ctx, who, y - 96, k);
  let at = a; ctx.save(); const sz = fit(ctx, lines, 80), step = Math.min(.1, 2 / lines.join('').replace(/ /g, '').length); ctx.font = sz + 'px Stage'; const w = lines.map(l => ctx.measureText(l).width); ctx.textAlign = 'left'; ctx.textBaseline = 'middle'; ctx.shadowColor = 'rgba(16,22,64,.85)'; ctx.shadowOffsetY = 4; ctx.fillStyle = ctx.strokeStyle = '#fff6dc';
  lines.forEach((l, i) => { let n = ''; for (const ch of l) { const u = clamp((t - at) / .08); if (u > 0) { const x = W / 2 - w[i] / 2 + ctx.measureText(n).width, yy = y + i * sz * 1.32 + (1 - u) * 10; ctx.globalAlpha = k * u; ctx.shadowBlur = 22; ink(ctx, ch, x, yy); ctx.shadowBlur = 6; ink(ctx, ch, x, yy); } n += ch; if (ch !== ' ') at += step; } at += .35; });
  ctx.restore();
}
const on = (t, a) => (t >= a ? 1 : 0); // 표정은 한 번에 바꾼다 (겹쳐 보이지 않게)
function draw(ctx, t, S) {
  // 카메라: 바질 → 둘 → 모두. [가운데 x, y, 확대]
  const [cx, cy, z] = track([[0, [735, 1175, 1.42]], [4.2, [720, 1170, 1.36]], [8, [560, 1150, 1.22]], [15, [560, 1145, 1.26]], [19.5, [540, 960, 1]], [26, [540, 960, 1.0]]], t);
  const world = (p, f) => { ctx.save(); const zz = 1 + (z - 1) * p; ctx.translate(W / 2, H / 2); ctx.scale(zz, zz); ctx.translate(-(W / 2 + (cx - W / 2) * p), -(H / 2 + (cy - H / 2) * p)); f(); ctx.restore(); };
  world(.55, () => ctx.drawImage(S.bg, -1000, -60, 3060, 2040));
  const lit = span(t, 16, 19); // 트리 불이 켜진다
  world(.85, () => { shadow(ctx, 235, 935, 430, .4); put(ctx, S.cottage, 235, 940); ctx.save(); ctx.globalCompositeOperation = 'screen'; glow(ctx, 215, 850, 230, '255,176,80', .42); ctx.restore(); });
  world(1, () => {
    shadow(ctx, 850, 1020, 480, .45); put(ctx, S.tree, 850, 1030);
    ctx.save(); ctx.globalCompositeOperation = 'screen'; glow(ctx, 850, 780, 420, '255,196,96', .16 + .42 * lit); glow(ctx, 850, 555, 130, '255,232,140', .2 + .75 * lit * flick(t * .6)); ctx.restore();
    shadow(ctx, 545, 990, 260, .4); put(ctx, S.snowman, 545, 1000);
    shadow(ctx, 1000, 1200, 230, .45); put(ctx, S.lamp, 1000, 1210);
    // 뒤에 모이는 친구들
    const come = (a, b, from, to) => [[a, from], [b, to]];
    friend(ctx, S, t, { path: come(15.6, 18.6, -260, 170), y: 1130, w: 370, ph: .4, flip: true, look: () => [['dubu_winter_idle', 1]] });
    friend(ctx, S, t, { path: come(16.2, 19.4, 1340, 915), y: 1205, w: 375, ph: 1.3, look: () => [['nabi_winter_idle', 1]] });
    ctx.save(); ctx.globalCompositeOperation = 'screen'; glow(ctx, 1000, 1010, 430, '255,190,96', .5 * flick(t * .5)); ctx.restore();
    // 눈 위에 떨어진 불빛
    ctx.save(); ctx.globalCompositeOperation = 'soft-light'; ctx.translate(890, 1290); ctx.scale(1, .34); glow(ctx, 0, 0, 640, '255,196,110', .95); ctx.restore();
    // 민트와 바질
    const warm = span(t, 11.65, 11.95), joy = on(t, 12.95), back = on(t, 15.4);
    const hopAt = (a) => (q) => { let h = 0; for (const s of a) { const k = (q - s) / .46; if (k > 0 && k < 1) h = Math.max(h, Math.sin(k * Math.PI)); } return h; };
    const mj = Math.max(on(t, 8.2) * (1 - on(t, 10.8)), on(t, 13.3) * (1 - on(t, 16)), on(t, 21));
    friend(ctx, S, t, { path: [[0, 735], [15.6, 735], [17.2, 715]], y: 1400, w: 440, hop: hopAt([12.95, 13.5, 21]), shiver: q => (q > 2 && q < 3.1 ? Math.sin(q * 46) * .008 * Math.sin((q - 2) / 1.1 * Math.PI) : 0) + (q > 9 && q < 9.8 ? Math.sin(q * 46) * .006 * Math.sin((q - 9) / .8 * Math.PI) : 0),
      look: () => { const jb = Math.max(joy * (1 - back), on(t, 21)); return [['kwak_idle', warm < 1 ? 1 : 0], ['kwak_winter_idle', jb < 1 ? warm : 0], ['kwak_winter_happy', jb]]; } });
    friend(ctx, S, t, { path: [[3.8, -160], [7.7, 350]], y: 1410, w: 450, flip: true, ph: .9, hop: hopAt([8.2, 13.3, 21.1]), look: () => [['bori_winter_idle', mj < 1 ? 1 : 0], ['bori_winter_happy', mj]] });
    // 옷이 바뀌는 빛: 눈송이가 바질을 감싼다
    const m = clamp((t - 10.6) / 2.4); if (m > 0 && m < 1) { ctx.save(); ctx.globalCompositeOperation = 'screen'; const a = Math.sin(m * Math.PI); glow(ctx, 735, 1220, 400, '255,232,176', a * a); glow(ctx, 735, 1220, 300, '255,246,220', 1.1 * Math.pow(a, 6)); glow(ctx, 735, 1300, 260, '255,246,220', .9 * Math.pow(a, 8));
      for (let i = 0; i < 46; i++) { const u = clamp(m * 1.5 - rnd(i) * .5), th = rnd(i + 9) * 6.28 + u * 7, r = 150 + 60 * rnd(i + 3), y = 1420 - u * 430, b = Math.sin(u * Math.PI); if (b > 0) glow(ctx, 735 + Math.cos(th) * r, y + Math.sin(th) * 34, 16 + 20 * rnd(i + 5), '255,244,206', b); } ctx.restore(); }
    // 모닥불
    const fa = span(t, 15.8, 17.4); if (fa > 0) { shadow(ctx, 535, 1590, 330, .5 * fa); put(ctx, S.fire, 535, 1605, { a: fa, sy: 1 + .012 * Math.sin(t * 9) }); ctx.save(); ctx.globalCompositeOperation = 'screen'; glow(ctx, 535, 1500, 620, '255,150,66', .5 * fa * flick(t)); glow(ctx, 535, 1500, 210, '255,206,120', .4 * fa * flick(t + 3));
      for (let i = 0; i < 16; i++) { const l = 2.4 + rnd(i) * 1.6, u = ((t + rnd(i + 2) * l) % l) / l; glow(ctx, 535 + (rnd(i + 4) - .5) * 130 + Math.sin(u * 7 + i) * 26, 1470 - u * 330, 9, '255,190,90', (1 - u) * fa); } ctx.restore(); }
    friend(ctx, S, t, { path: come(16.6, 19.9, -300, 175), y: 1640, w: 400, ph: 2.1, flip: true, look: () => [['kongtteok_winter_idle', 1]] });
    friend(ctx, S, t, { path: come(17, 20.3, 1390, 900), y: 1650, w: 400, ph: 2.9, look: () => [['mochi_winter_idle', 1]] });
  });
  // 앞쪽 흐린 덤불로 깊이
  world(1.5, () => { ctx.globalAlpha = .95; ctx.drawImage(S.bush, -360, 1530); ctx.drawImage(S.bush, 800, 1600); ctx.globalAlpha = 1; });
  // 눈: 먼 눈은 작고 느리게, 가까운 눈은 크고 흐리게
  for (const [n, p, r0, r1, sp, a, sd] of [[90, .6, 2.2, 4, 62, .75, 0], [46, 1, 4, 7, 105, .85, 300], [13, 1.8, 12, 22, 190, .28, 600]]) for (let i = 0; i < n; i++) {
    const r = lerp(r0, r1, rnd(i + sd)), H2 = H + 120, y = (rnd(i + sd + 50) * H2 + t * sp * (.8 + .4 * rnd(i + sd + 7)) - (cy - 960) * (p - .6)) % H2 - 60, x = ((rnd(i + sd + 90) * (W + 200) + Math.sin(t * .7 + i) * 26 - (cx - 540) * p * .6 + 400 * 10) % (W + 200)) - 100;
    const g = ctx.createRadialGradient(x, y, 0, x, y, r); g.addColorStop(0, `rgba(255,255,255,${a})`); g.addColorStop(p > 1.2 ? .2 : .6, `rgba(255,255,255,${a * .85})`); g.addColorStop(1, 'rgba(255,255,255,0)'); ctx.fillStyle = g; ctx.fillRect(x - r, y - r, r * 2, r * 2);
  }
  // 가장자리를 살짝 어둡게 + 글자 자리
  let g = ctx.createRadialGradient(540, 1060, 620, 540, 1000, 1350); g.addColorStop(0, 'rgba(18,22,66,0)'); g.addColorStop(1, 'rgba(18,22,66,.5)'); ctx.fillStyle = g; ctx.fillRect(0, 0, W, H);
  g = ctx.createLinearGradient(0, 0, 0, 640); g.addColorStop(0, 'rgba(20,26,78,.55)'); g.addColorStop(1, 'rgba(20,26,78,0)'); ctx.fillStyle = g; ctx.fillRect(0, 0, W, 640);
  const say = (lines, a, b, y, who) => { const k = Math.min(span(t, a, a + .6), 1 - span(t, b - .5, b)), u = (1 - span(t, a, a + .8)) * 16; caption(ctx, lines, y, 80, k, u); if (who) name(ctx, who, y - 96 + u, k); };
  say(TEXT.snow, -.7, 4.8, 1440);
  say(TEXT.visit, 5.6, 8.2, 1490);
  talk(ctx, t, TEXT.mint, 8.5, 11.9, 1450, TEXT.who[0]);
  talk(ctx, t, TEXT.basil, 13.05, 15.8, 1490, TEXT.who[1]);
  say(TEXT.friends, 16.5, 20.5, 260);
  const e = span(t, 20.6, 21.6); if (e > 0) { const L = IMG['title/logo_ko'], w = 700, h = w * L.height / L.width; ctx.save(); ctx.globalAlpha = e; ctx.shadowColor = 'rgba(16,22,64,.6)'; ctx.shadowBlur = 30; ctx.drawImage(L, 540 - w / 2, 250 - h / 2 + (1 - e) * 18, w, h); ctx.restore(); }
  caption(ctx, [TEXT.tag], 452, 66, span(t, 21.2, 22.1)); caption(ctx, ['Google Play'], 545, 54, span(t, 21.7, 22.6));
  const f = 1 - span(t, 0, .35) * 1; if (f > 0) { ctx.fillStyle = `rgba(20,26,78,${f * .35})`; ctx.fillRect(0, 0, W, H); }
}
