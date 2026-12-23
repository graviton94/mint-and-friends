// 6편 "나는 어떤 친구일까?": 맑은 아침 연못가, 물에 비친 모습 (한 장면, 컷 없음)
const ASSETS = ['areas/pond_bg', 'decor/big_tree', 'decor/parasols', 'decor/swing', 'decor/water_lily', 'decor/rowboat', 'decor/reeds',
  'friends/pposong_idle', 'friends/pposong_happy', 'friends/bori_idle', 'friends/bori_happy', 'friends/nabi_idle', 'friends/nabi_happy', 'friends/dubu_idle', 'friends/dubu_happy', 'friends/kongtteok_idle', 'friends/kongtteok_happy', 'title/logo_ko'];
// 글자가 긴 언어는 마지막 대사를 읽을 시간을 더 준다: 그 뒤가 모두 L 초 늦어진다 (한국어 32초, 나머지 33초. sound.py 와 같은 값)
const L1 = LANG === 'ko' ? 0 : 1;
const DUR = 32 + L1, BX = -1066, BY = 330, BW = 3060, BH = 2040; // 배경 그림 자리
const SHORE = 1088, FEET = 1072; // 물이 시작되는 높이, 친구 발 높이
const LX = -500, LY = 300, LW = 2080, LH = 830, LK = 1.35; // 물에 비칠 것들을 따로 그리는 자리 (LK: 선명하게 크게)
function setup(S) {
  const c = canvas(BW, BH), x = c.getContext('2d'); x.imageSmoothingQuality = 'high'; x.drawImage(IMG['areas/pond_bg'], 0, 0, BW, BH);
  // 물인 곳만 남긴 가림막
  const m = canvas(BW / 2, BH / 2), mx = m.getContext('2d', { willReadFrequently: true }); mx.drawImage(IMG['areas/pond_bg'], 0, 0, BW / 2, BH / 2); const d = mx.getImageData(0, 0, m.width, m.height), top = Math.round(m.height * .355);
  for (let i = 0; i < d.data.length; i += 4) { const y = i / 4 / m.width | 0, r = d.data[i], b = d.data[i + 2]; d.data[i + 3] = y > top && b - r > 70 && b > 190 ? 255 : 0; } mx.putImageData(d, 0, 0); S.water = m;
  // 물은 아래로 갈수록 깊은 파랑
  const w = canvas(BW, BH), wx = w.getContext('2d'); const g = wx.createLinearGradient(0, BH * .36, 0, BH * .86); g.addColorStop(0, '#e6f4ff'); g.addColorStop(.3, '#a9cdf0'); g.addColorStop(1, '#5a86c8'); wx.fillStyle = g; wx.fillRect(0, 0, BW, BH); wx.globalCompositeOperation = 'destination-in'; wx.filter = 'blur(2px)'; wx.drawImage(m, 0, 0, BW, BH);
  x.globalCompositeOperation = 'multiply'; x.drawImage(w, 0, 0); x.globalCompositeOperation = 'destination-in'; const e = x.createLinearGradient(0, 0, 0, 40); e.addColorStop(0, 'rgba(0,0,0,0)'); e.addColorStop(1, '#000'); x.fillStyle = e; x.fillRect(0, 0, BW, BH); S.bg = c;
  const p = (n, w, blur = 0, amt = .25) => graded(IMG[n], w, '#ffe9c4', amt, blur);
  S.d = { tree: p('decor/big_tree', 560, .5), para: p('decor/parasols', 400, .5), swing: p('decor/swing', 380, .5), lily: p('decor/water_lily', 330), boat: p('decor/rowboat', 380), reeds: graded(IMG['decor/reeds'], 640, '#b9dcae', .4, 9) };
  S.f = {}; for (const n of ASSETS.filter(n => n.startsWith('friends/'))) S.f[n.slice(8)] = graded(IMG[n], 512, '#ffeccd', .3);
  S.layer = canvas(LW * LK, LH * LK); S.mir = canvas(LW, 860);
}
function draw(ctx, t, S) {
  const [cx, cy, z] = track([[0, [545, 1190, 1.42]], [4.8, [540, 1170, 1.34]], [8.8, [540, 1150, 1.3]], [12.2, [540, 1130, 1.06]], [19.8, [540, 1130, 1.09]], [23.4 + L1, [540, 1130, 1]], [27 + L1, [540, 1050, .85]], [32 + L1, [540, 1040, .84]]], t);
  const world = (p, f) => { ctx.save(); const zz = 1 + (z - 1) * p; ctx.translate(W / 2, H / 2); ctx.scale(zz, zz); ctx.translate(-(W / 2 + (cx - W / 2) * p), -(H / 2 + (cy - H / 2) * p)); f(); ctx.restore(); };
  const screen = f => { ctx.save(); ctx.globalCompositeOperation = 'screen'; f(); ctx.restore(); };
  // 하늘 + 배경 그림
  world(1, () => { const g = ctx.createLinearGradient(0, -400, 0, BY + 30); g.addColorStop(0, '#3f86cf'); g.addColorStop(.55, '#69b2ec'); g.addColorStop(1, '#94d6fd'); ctx.fillStyle = g; ctx.fillRect(BX, -900, BW, BY + 940); ctx.drawImage(S.bg, BX, BY); });
  // 연못가 (장식 + 친구): 따로 그린 뒤 한 번은 그대로, 한 번은 물에 비춘다
  const L = S.layer.getContext('2d'); L.setTransform(1, 0, 0, 1, 0, 0); L.clearRect(0, 0, S.layer.width, S.layer.height); L.imageSmoothingQuality = 'high'; L.setTransform(LK, 0, 0, LK, -LX * LK, -LY * LK);
  shadow(L, 985, 1040, 480, .3); put(L, S.d.tree, 985, 1052, { tilt: Math.sin(t * .7) * .006 }); shadow(L, 90, 1040, 340, .3); put(L, S.d.para, 90, 1050); shadow(L, -330, 1040, 340, .3); put(L, S.d.swing, -330, 1050);
  people(L, t, S);
  world(1, () => ctx.drawImage(S.layer, LX, LY, LW, LH));
  // 물에 비친 모습: 한 줄씩 살짝 흔들린다
  const M = S.mir.getContext('2d'); M.setTransform(1, 0, 0, 1, 0, 0); M.globalCompositeOperation = 'source-over'; M.clearRect(0, 0, S.mir.width, S.mir.height); const step = 2;
  for (let d = 0; d < 620; d += step) { const sy = (FEET + 8 - LY - d) * LK; if (sy < step * LK) break; const off = Math.sin(d * .06 - t * 2.1) * (1.2 + d * .012) + Math.sin(d * .021 + t * 1.3) * (1 + d * .008); M.drawImage(S.layer, 0, sy - step * LK, S.layer.width, step * LK, off, d, LW, step); }
  M.globalCompositeOperation = 'destination-in'; const fade = M.createLinearGradient(0, 0, 0, 760); fade.addColorStop(0, 'rgba(0,0,0,.64)'); fade.addColorStop(1, 'rgba(0,0,0,0)'); M.fillStyle = fade; M.fillRect(0, 0, S.mir.width, S.mir.height); // 멀어질수록 옅게 (줄마다 겹치지 않게 한 번에)
  M.drawImage(S.water, (LX - BX) / 2, (SHORE - 8 - BY) / 2, LW / 2, S.mir.height / 2, 0, 0, LW, S.mir.height);
  world(1, () => { ctx.drawImage(S.mir, LX, SHORE - 8); });
  // 물결: 바닐라 앞에서 동그랗게 퍼진다 + 물비늘
  world(1, () => {
    ctx.save(); ctx.lineWidth = 3; for (const a of [1.2, 3.4, 8.2, 20.4, 21.2, 24 + L1]) { const u = (t - a) / 3; if (u > 0 && u < 1) for (const k of [0, .18]) { const v = u - k; if (v > 0) { ctx.strokeStyle = `rgba(255,255,255,${.42 * (1 - v) * Math.min(1, v * 6)})`; ctx.beginPath(); ctx.ellipse(540, 1290, 40 + v * 330, (40 + v * 330) * .2, 0, 0, 6.3); ctx.stroke(); } } } ctx.restore();
    const bob = Math.sin(t * 1.4) * 5; put(ctx, S.d.lily, -10, 1500 + bob * .6); put(ctx, S.d.lily, 1120, 1405 - bob * .6, { flip: true, w: 270 }); put(ctx, S.d.boat, 1330, 1290 + bob, { tilt: Math.sin(t * 1.1) * .02 });
    screen(() => { for (let i = 0; i < 60; i++) { const x = -350 + rnd(i) * 1800, y = 1130 + Math.pow(rnd(i + 30), .8) * 800, a = Math.max(0, Math.sin(t * (1 + rnd(i + 5)) + i * 2.4)) ** 3; if (a > .02) { ctx.save(); ctx.translate(x, y); ctx.scale(1, .16); glow(ctx, 0, 0, 50 + 50 * rnd(i + 8), '255,252,226', a * .8); ctx.restore(); } } });
  });
  // 아침 햇살
  screen(() => { glow(ctx, 60, -60, 1050, '255,232,170', .55); ctx.save(); ctx.translate(-60, -160); for (let i = 0; i < 5; i++) { ctx.save(); ctx.rotate(-.98 + i * .16 + Math.sin(t * .25 + i) * .018); const g = ctx.createLinearGradient(0, 0, 0, 1650); const a = .13 + .05 * Math.sin(t * .6 + i * 2); g.addColorStop(0, `rgba(255,240,190,${a})`); g.addColorStop(1, 'rgba(255,240,190,0)'); ctx.fillStyle = g; ctx.beginPath(); ctx.moveTo(-14, 0); ctx.lineTo(14, 0); ctx.lineTo(95, 1650); ctx.lineTo(-95, 1650); ctx.fill(); ctx.restore(); } ctx.restore(); });
  // 앞쪽 흐린 갈대, 떠다니는 홀씨
  world(1.5, () => { ctx.globalAlpha = .96; ctx.drawImage(S.d.reeds, -420, 1560); ctx.drawImage(S.d.reeds, 880, 1640); ctx.globalAlpha = 1; });
  for (let i = 0; i < 34; i++) { const p = .6 + rnd(i + 60) * 1.3, x = ((rnd(i) * 1300 + t * 26 * p) % 1300) - 110, y = ((rnd(i + 20) * 1500 + Math.sin(t * .7 + i) * 46 + 1500 - t * 9 * p) % 1500) + 160, r = 4 + 5 * p; screen(() => { glow(ctx, x, y, r * 2.6, '255,255,240', .5); glow(ctx, x, y, r, '255,255,255', .9); }); }
  // 글자 자리: 위아래를 살짝 짙게
  let g = ctx.createLinearGradient(0, 1240, 0, H); g.addColorStop(0, 'rgba(22,52,110,0)'); g.addColorStop(.35, 'rgba(22,52,110,.34)'); g.addColorStop(.7, 'rgba(22,52,110,.3)'); g.addColorStop(1, 'rgba(22,52,110,.08)'); ctx.fillStyle = g; ctx.fillRect(0, 1240, W, H - 1240);
  const e = span(t, 26.6 + L1, 27.8 + L1); if (e > 0) { g = ctx.createLinearGradient(0, 0, 0, 720); g.addColorStop(0, `rgba(24,60,124,${.5 * e})`); g.addColorStop(.7, `rgba(24,60,124,${.36 * e})`); g.addColorStop(1, 'rgba(24,60,124,0)'); ctx.fillStyle = g; ctx.fillRect(0, 0, W, 720); }
  say(ctx, t, TEXT.look, -.7, 4.9, 1540);
  talk(ctx, t, TEXT.ask, 5.4, 8.9, 1560, TEXT.who[0]);
  say(ctx, t, TEXT.come, 9.1, 12, 1540);
  talk(ctx, t, TEXT.mint, 12.4, 15.9, 1560, TEXT.who[1]);
  talk(ctx, t, TEXT.lav, 16.3, 19.8, 1560, TEXT.who[2]);
  talk(ctx, t, TEXT.thanks, 20.2, 23.3 + L1, 1560, TEXT.who[0]);
  say(ctx, t, TEXT.smile, 23.5 + L1, 26.9 + L1, 1540);
  ending(ctx, t, 27.1 + L1);
  const f = 1 - span(t, 0, .35); if (f > 0) { ctx.fillStyle = `rgba(255,250,235,${f * .5})`; ctx.fillRect(0, 0, W, H); }
}
function people(ctx, t, S) {
  const look = (id, h) => () => [[id + '_idle', h ? 0 : 1], [id + '_happy', h ? 1 : 0]];
  // 뒤늦게 온 세이지와 페퍼
  friend(ctx, S, t, { path: [[20.6 + L1, -620], [24.4 + L1, 38]], y: FEET - 6, w: 400, ph: .4, flip: true, hop: hopAt([25.1 + L1]), look: look('dubu', on(t, 24.8 + L1)) });
  friend(ctx, S, t, { path: [[21 + L1, 1720], [24.6 + L1, 1040]], y: FEET - 4, w: 385, ph: 2.1, hop: hopAt([25.25 + L1]), look: look('kongtteok', on(t, 24.9 + L1)) });
  // 민트 (왼쪽), 라벤더 (오른쪽)
  friend(ctx, S, t, { path: [[8.8, -420], [12.1, 235], [20.6 + L1, 235], [23.6 + L1, 285]], y: FEET, w: 425, ph: .9, flip: true, hop: hopAt([12.4, 21.4, 25 + L1]), look: look('bori', on(t, 12.4) * (1 - on(t, 15.9)) || on(t, 21.3)) });
  friend(ctx, S, t, { path: [[9.4, 1520], [12.6, 850], [20.6 + L1, 850], [23.6 + L1, 792]], y: FEET, w: 410, ph: 1.6, hop: hopAt([16.3, 21.5, 25.15 + L1]), look: look('nabi', on(t, 16.3) * (1 - on(t, 19.8)) || on(t, 21.4)) });
  // 바닐라: 말하는 친구 쪽을 본다. 처음엔 가만히 물을 내려다본다
  friend(ctx, S, t, { path: [[0, 540]], y: FEET + 2, w: 420, ph: .2, flip: t >= 16.3 && t < 20.2, hop: hopAt([20.2, 20.75, 25.05 + L1]), shiver: q => q < 9 ? Math.sin(q * .9) * .012 : 0, look: look('pposong', on(t, 20.2)) });
}
