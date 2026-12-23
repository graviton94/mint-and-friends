// 7편 "까먹은 도토리": 같은 자리에 가을 → 겨울 → 봄이 지나간다 (한 장면, 컷 없음. 계절 바람이 지나간 자리부터 배경과 옷이 바뀐다)
const ASSETS = ['areas/yard_bg', 'areas/snow_village_bg', 'decor/big_tree_autumn', 'decor/big_tree_winter', 'decor/big_tree_spring', 'decor/hut_autumn', 'decor/hut_winter', 'decor/hut_spring', 'decor/berry_bush_autumn', 'decor/berry_bush_winter', 'decor/berry_bush_spring',
  'fx/maple_leaf', 'fx/ginkgo_leaf', 'fx/snowflake', 'fx/cherry_petal', 'items/flower_02', 'friends/dotori_happy', 'friends/dotori_autumn_idle', 'friends/dotori_autumn_happy', 'friends/dotori_winter_idle', 'friends/dotori_winter_happy', 'friends/dotori_picnic_idle', 'friends/dotori_picnic_happy',
  'friends/bori_winter_idle', 'friends/bori_winter_happy', 'friends/bori_picnic_idle', 'friends/bori_picnic_happy', 'friends/pposong_picnic_idle', 'friends/pposong_picnic_happy', 'friends/nabi_picnic_idle', 'friends/nabi_picnic_happy', 'title/logo_ko'];
const DUR = 35, BX = -1066, BY = 330, BW = 3060, BH = 2040, FEET = 1330, SX = 430, SY = 1405; // 배경 자리, 친구 발 높이, 도토리를 숨긴 자리
const SEASONS = ['autumn', 'winter', 'spring'], WIPE = [[8.9, 11.1], [19.6, 21.8]]; // 계절이 바뀌는 때
const LOOK = {
  autumn: { sky: '#ee8f6c', tint: '#ffe0b0', amt: .32, sun: '255,205,120', ink: '88,44,18' },
  winter: { sky: '#6f9be0', tint: '#dbe8ff', amt: .34, sun: '226,238,255', ink: '34,58,118' },
  spring: { sky: '#4c9be0', tint: '#fff0d8', amt: .22, sun: '255,240,190', ink: '24,78,62' },
};
function autumn(im) { // 풀과 나무의 초록만 단풍색으로 옮긴다 (하늘, 길, 꽃은 그대로)
  const c = canvas(im.width, im.height), x = c.getContext('2d', { willReadFrequently: true }); x.drawImage(im, 0, 0); const d = x.getImageData(0, 0, c.width, c.height), p = d.data;
  for (let i = 0; i < p.length; i += 4) {
    const r = p[i] / 255, g = p[i + 1] / 255, b = p[i + 2] / 255, mx = Math.max(r, g, b), mn = Math.min(r, g, b), dl = mx - mn; if (dl < .06 || mx !== g) continue;
    const h = 60 * ((b - r) / dl + 2), l = (mx + mn) / 2, s = dl / (1 - Math.abs(2 * l - 1) + 1e-6), k = clamp((h - 56) / 10) * clamp((190 - h) / 30); if (k <= 0) continue;
    const nh = clamp(43 - (h - 72) * .5, 17, 45) / 60, ns = Math.min(1, s * 1.12), C = (1 - Math.abs(2 * l - 1)) * ns, m = l - C / 2, X = C * nh; // 0~60도: r=C, g=X, b=0
    p[i] = lerp(r, C + m, k) * 255; p[i + 1] = lerp(g, X + m, k) * 255; p[i + 2] = lerp(b, m, k) * 255;
  }
  x.putImageData(d, 0, 0); return c;
}
function setup(S) {
  const src = { autumn: autumn(IMG['areas/yard_bg']), winter: IMG['areas/snow_village_bg'], spring: IMG['areas/yard_bg'] };
  S.bg = {}; S.top = {}; S.d = {}; S.f = {};
  for (const s of SEASONS) {
    const c = canvas(BW, BH), x = c.getContext('2d', { willReadFrequently: true }), q = LOOK[s]; x.imageSmoothingQuality = 'high'; x.drawImage(src[s], 0, 0, BW, BH);
    if (s === 'autumn') { const g = x.createLinearGradient(0, 0, 0, BH * .4); g.addColorStop(0, 'rgba(250,170,120,.94)'); g.addColorStop(.72, 'rgba(255,222,160,.84)'); g.addColorStop(1, 'rgba(255,222,160,0)'); x.fillStyle = g; x.fillRect(0, 0, BW, BH * .4); /* 해 질 녘 하늘 */ }
    const m = x.getImageData(BW * .4, 6, 1, 1).data; S.top[s] = `rgb(${m[0]},${m[1]},${m[2]})`;
    x.globalCompositeOperation = 'destination-in'; const e = x.createLinearGradient(0, 0, 0, 160); e.addColorStop(0, 'rgba(0,0,0,0)'); e.addColorStop(1, '#000'); x.fillStyle = e; x.fillRect(0, 0, BW, BH); S.bg[s] = c;
    S.d[s] = { tree: graded(IMG['decor/big_tree_' + s], 640, q.tint, q.amt, .5), hut: graded(IMG['decor/hut_' + s], 520, q.tint, q.amt, .5), bush: graded(IMG['decor/berry_bush_' + s], 620, q.tint, .5, 8) };
  }
  for (const n of ASSETS.filter(n => /friends\/.*_(autumn|winter|picnic)_/.test(n))) { const q = LOOK[n.includes('autumn') ? 'autumn' : n.includes('winter') ? 'winter' : 'spring']; S.f[n.slice(8)] = graded(IMG[n], 512, q.tint, q.amt); }
  S.sprout = graded(IMG['items/flower_02'], 384, '#fff0d8', .15);
  // 도토리: 넛멕이 들고 있는 것을 외곽선대로 오려 낸다
  const im = IMG['friends/dotori_happy'], u = im.width / 512, P = [[155, 138], [128, 148], [110, 178], [62, 218], [38, 262], [36, 312], [66, 342], [80, 385], [118, 428], [165, 440], [190, 448], [218, 430], [250, 392], [268, 340], [270, 298], [288, 278], [286, 238], [252, 200], [196, 178], [184, 148]];
  const a = canvas(260, 320), ax = a.getContext('2d'); ax.imageSmoothingQuality = 'high'; ax.beginPath(); P.forEach(([x, y], i) => ax[i ? 'lineTo' : 'moveTo'](x - 33, y - 132)); ax.closePath(); ax.lineJoin = 'round'; ax.clip(); ax.drawImage(im, 0, 60 * u, 200 * u, 200 * u, -33, -132, 500, 500); S.acorn = a;
  S.buf = canvas(W, H);
}
const cam = t => track([[0, [520, 1220, 1.36]], [5, [540, 1210, 1.3]], [8.8, [540, 1180, 1.14]], [12, [540, 1170, 1.12]], [16, [500, 1170, 1.14]], [19.6, [480, 1180, 1.16]], [22.6, [450, 1210, 1.42]], [24, [450, 1210, 1.4]], [27.6, [540, 1170, 1.06]], [30.6, [540, 1110, .86]], [DUR, [540, 1100, .85]]], t);
function draw(ctx, t, S) {
  let base = 0; for (const [a, b] of WIPE) if (t >= b) base++;
  scene(ctx, t, S, SEASONS[base]);
  const w = WIPE[base]; let k = 0;
  if (w && t > w[0]) { // 계절 바람: 왼쪽에서 오른쪽으로 지나간다
    k = ease((t - w[0]) / (w[1] - w[0])) * .85 + (t - w[0]) / (w[1] - w[0]) * .15; const x = S.buf.getContext('2d'); x.setTransform(1, 0, 0, 1, 0, 0); x.globalAlpha = 1; x.globalCompositeOperation = 'source-over'; x.imageSmoothingQuality = 'high'; x.clearRect(0, 0, W, H); scene(x, t, S, SEASONS[base + 1]);
    const e = lerp(-420, W + 760, k), g = x.createLinearGradient(e - 260, 0, e + 20, 110); g.addColorStop(0, '#000'); g.addColorStop(1, 'rgba(0,0,0,0)'); x.globalCompositeOperation = 'destination-in'; x.fillStyle = g; x.fillRect(0, 0, W, H); ctx.drawImage(S.buf, 0, 0);
    const im = IMG[base ? 'fx/cherry_petal' : 'fx/snowflake'], a = Math.sin(clamp(k) * Math.PI); // 앞머리에 눈송이 · 꽃잎이 몰려온다
    for (let i = 0; i < 90; i++) { const y = rnd(i + 3) * H, x0 = e - 150 - y * .02 + (rnd(i + 50) - .5) * 520 + Math.sin(t * 3 + i) * 24, z = (base ? 26 : 14) + rnd(i + 9) * (base ? 34 : 26); ctx.save(); ctx.globalAlpha = a * (.5 + .5 * rnd(i + 70)); ctx.translate(x0, y + Math.sin(t * 2.4 + i * 1.7) * 40); ctx.rotate(t * 2.4 + i); ctx.drawImage(im, -z / 2, -z / 2, z, z * im.height / im.width); ctx.restore(); }
  }
  // 글자 자리를 계절 색으로 짙게
  const mixInk = (() => { const p = LOOK[SEASONS[base]].ink.split(',').map(Number); if (!k) return p.join(','); const q = LOOK[SEASONS[base + 1]].ink.split(',').map(Number); return p.map((v, i) => Math.round(lerp(v, q[i], clamp(k)))).join(','); })();
  let g = ctx.createLinearGradient(0, 1200, 0, H); for (let i = 0; i <= 12; i++) { const v = i / 12; g.addColorStop(v, `rgba(${mixInk},${(.52 * ease(v / .62) * (1 - .45 * ease((v - .72) / .28))).toFixed(3)})`); } ctx.fillStyle = g; ctx.fillRect(0, 1200, W, H - 1200);
  const e = span(t, 29.9, 31.1); if (e > 0) { g = ctx.createLinearGradient(0, 0, 0, 720); g.addColorStop(0, `rgba(24,70,134,${.52 * e})`); g.addColorStop(.7, `rgba(24,70,134,${.38 * e})`); g.addColorStop(1, 'rgba(24,70,134,0)'); ctx.fillStyle = g; ctx.fillRect(0, 0, W, 720); }
  say(ctx, t, TEXT.look, -.7, 4.9, 1540);
  talk(ctx, t, TEXT.secret, 5.3, 8.8, 1560, TEXT.who[0]);
  say(ctx, t, TEXT.snow, 9.3, 12.3, 1540);
  talk(ctx, t, TEXT.lost, 12.7, 16, 1560, TEXT.who[0]);
  talk(ctx, t, TEXT.mint, 16.3, 19.8, 1560, TEXT.who[1]);
  say(ctx, t, TEXT.spring, 20.3, 23.7, 1540);
  talk(ctx, t, TEXT.wow, 24, 27.3, 1560, TEXT.who[0]);
  say(ctx, t, TEXT.last, 27.4, 30.4, 1540);
  ending(ctx, t, 30.5);
  const f = 1 - span(t, 0, .35); if (f > 0) { ctx.fillStyle = `rgba(255,246,226,${f * .5})`; ctx.fillRect(0, 0, W, H); }
}
function scene(ctx, t, S, s) {
  const [cx, cy, z] = cam(t), q = LOOK[s], D = S.d[s];
  const world = (p, f) => { ctx.save(); const zz = 1 + (z - 1) * p; ctx.translate(W / 2, H / 2); ctx.scale(zz, zz); ctx.translate(-(W / 2 + (cx - W / 2) * p), -(H / 2 + (cy - H / 2) * p)); f(); ctx.restore(); };
  const screen = f => { ctx.save(); ctx.globalCompositeOperation = 'screen'; f(); ctx.restore(); };
  world(1, () => { const g = ctx.createLinearGradient(0, -400, 0, BY + 60); g.addColorStop(0, q.sky); g.addColorStop(1, S.top[s]); ctx.fillStyle = g; ctx.fillRect(BX, -900, BW, BY + 1100); ctx.drawImage(S.bg[s], BX, BY); });
  world(1, () => {
    shadow(ctx, 90, 1142, 560, .34); put(ctx, D.tree, 90, 1160, { tilt: Math.sin(t * .7) * .006 }); shadow(ctx, 965, 1122, 520, .32); put(ctx, D.hut, 965, 1140);
    if (s !== 'spring') { screen(() => glow(ctx, 905, 960, 150, '255,196,110', .5 * flick(t))); }
  });
  fall(ctx, t, s, 0, 20);
  world(1, () => { people(ctx, t, S, s); spot(ctx, t, S, s); });
  screen(() => { glow(ctx, 80, -60, 1050, q.sun, s === 'winter' ? .3 : .5); if (s !== 'winter') { ctx.save(); ctx.translate(-60, -160); for (let i = 0; i < 5; i++) { ctx.save(); ctx.rotate(-.98 + i * .16 + Math.sin(t * .25 + i) * .018); const g = ctx.createLinearGradient(0, 0, 0, 1650), a = .12 + .05 * Math.sin(t * .6 + i * 2); g.addColorStop(0, `rgba(${q.sun},${a})`); g.addColorStop(1, `rgba(${q.sun},0)`); ctx.fillStyle = g; ctx.beginPath(); ctx.moveTo(-14, 0); ctx.lineTo(14, 0); ctx.lineTo(95, 1650); ctx.lineTo(-95, 1650); ctx.fill(); ctx.restore(); } ctx.restore(); } });
  world(1.5, () => { ctx.drawImage(D.bush, -430, 1560); ctx.drawImage(D.bush, 870, 1610); });
  fall(ctx, t, s, 20, 44);
}
// 떨어지는 단풍 · 눈 · 꽃잎
function fall(ctx, t, s, a, b) {
  for (let i = a; i < b; i++) {
    const near = i >= 20, p = (near ? .9 : .55) + rnd(i + 60) * .6, v = s === 'winter' ? 88 : s === 'autumn' ? 105 : 78, y = ((rnd(i + 20) * 2100 + t * v * p) % 2100) - 90, x = ((rnd(i) * 1300 + t * 30 * p + Math.sin(t * .9 + i * 2) * 50 + 2600) % 1300) - 110;
    const im = IMG[s === 'winter' ? 'fx/snowflake' : s === 'spring' ? 'fx/cherry_petal' : i % 3 ? 'fx/maple_leaf' : 'fx/ginkgo_leaf'], z = (s === 'winter' ? 17 : s === 'spring' ? 30 : 46) * p * (.8 + rnd(i + 7) * .5);
    ctx.save(); ctx.globalAlpha = s === 'winter' ? .85 : .9; ctx.translate(x, y); ctx.rotate(Math.sin(t * 1.1 + i * 3) * .9 + i); ctx.scale(1, s === 'winter' ? 1 : .55 + .45 * Math.abs(Math.sin(t * 1.3 + i))); ctx.drawImage(im, -z / 2, -z / 2, z, z * im.height / im.width); ctx.restore();
  }
}
// 도토리를 숨긴 자리
function spot(ctx, t, S, s) {
  if (s === 'autumn') {
    const u = clamp((t - 1.3) / .75), x = lerp(568, SX, u), y = lerp(1190, SY - 34, u) - Math.sin(u * Math.PI) * 120, sq = t > 2.05 ? Math.max(0, 1 - (t - 2.05) / .3) * .16 : 0;
    if (u > 0) { shadow(ctx, SX, SY + 4, 150 * u, .4); ctx.save(); ctx.translate(x, y); ctx.rotate(lerp(-.2, .45, u) + u * 6.283 * (u < 1 ? 1 : 0)); const w = 104; ctx.scale(1 + sq, 1 - sq); ctx.drawImage(S.acorn, -w / 2, -w * .615, w, w * 1.23); ctx.restore(); }
    for (let i = 0; i < 26; i++) { // 낙엽이 하나씩 덮인다
      const k = clamp((t - 2.35 - i * .075) / .95); if (k <= 0) continue; const e = 1 - (1 - k) ** 2, r = i < 10 ? 1 : .55, tx = SX + (rnd(i + 11) - .5) * 210 * r, ty = SY + 6 - (1 - Math.abs(tx - SX) / 125) * 78 * rnd(i + 31) - (i > 15 ? 22 : 0), im = IMG[i % 3 ? 'fx/maple_leaf' : 'fx/ginkgo_leaf'], z = 74 + rnd(i + 5) * 24;
      ctx.save(); ctx.globalAlpha = clamp(k * 4); ctx.translate(lerp(tx + 120 * (rnd(i) - .2), tx, e) + Math.sin(k * 9 + i) * 26 * (1 - k), lerp(ty - 330, ty, e)); ctx.rotate(i * 1.9 + (1 - k) * 2.4); ctx.shadowColor = 'rgba(110,46,12,.45)'; ctx.shadowBlur = 5; ctx.shadowOffsetY = 3; ctx.drawImage(im, -z / 2, -z / 2, z, z * im.height / im.width); ctx.restore();
    }
  }
  if (s === 'spring') {
    const k = (t - 22) / .9; if (k <= 0) return; const e = k >= 1 ? 1 : 1 - Math.pow(2, -9 * k) * Math.cos(k * 10), w = 215 * lerp(1, 1.12, span(t, 28, 30));
    ctx.save(); ctx.globalCompositeOperation = 'screen'; glow(ctx, SX, SY - 80, 230, '255,246,190', .5 * clamp(k * 2) * (.75 + .25 * Math.sin(t * 2.2))); ctx.restore();
    shadow(ctx, SX, SY + 2, 210 * clamp(e), .42); put(ctx, S.sprout, SX, SY + 8, { w, sy: Math.max(.02, e), sx: lerp(.8, 1, clamp(k * 2)), tilt: Math.sin(t * 1.8) * .025 });
    for (let i = 0; i < 12; i++) { const v = ((t - 22) * .45 + rnd(i)) % 1, a = Math.sin(v * Math.PI) * clamp(k) * .9; ctx.save(); ctx.globalCompositeOperation = 'screen'; glow(ctx, SX + (rnd(i + 4) - .5) * 260, SY - 20 - v * 240, 16, '255,250,200', a); ctx.restore(); }
  }
}
function people(ctx, t, S, s) {
  const o = s === 'spring' ? 'picnic' : s, look = (id, h) => () => [[`${id}_${o}_idle`, h ? 0 : 1], [`${id}_${o}_happy`, h ? 1 : 0]], still = (id, h) => look(id, h);
  if (s === 'spring') { // 나중에 구경 온 바닐라와 라벤더
    friend(ctx, S, t, { path: [[26.4, -640], [29.6, 22]], y: FEET - 74, w: 385, ph: .4, flip: true, hop: hopAt([30.3]), look: still('pposong', on(t, 30.1)) });
    friend(ctx, S, t, { path: [[26.8, 1760], [29.9, 1058]], y: FEET - 70, w: 385, ph: 2.1, hop: hopAt([30.45]), look: still('nabi', on(t, 30.2)) });
  }
  if (s !== 'autumn') friend(ctx, S, t, { path: [[12.6, -460], [16, 185], [27.4, 185], [29.6, 250]], y: FEET, w: 425, ph: .9, flip: true, hop: hopAt([16.3, 22.8, 30.2]), look: still('bori', on(t, 16.3) * (1 - on(t, 19.8)) || on(t, 22.7)) });
  // 넛멕: 가을엔 숨기고, 겨울엔 두리번두리번, 봄엔 폴짝
  const path = [[0, 700], [11.2, 700], [12.4, 590], [12.9, 590], [14.5, 800], [15, 800], [16.4, 700], [27.4, 700], [29.6, 690]];
  friend(ctx, S, t, { path, y: FEET, w: 440, ph: .2, flip: t > 12.9 && t < 14.9, hop: hopAt([1.2, 4.1, 24, 24.6, 30.35]), look: still('dotori', on(t, 1.1) * (1 - on(t, 2.4)) || on(t, 5.3) * (1 - on(t, 8.8)) || on(t, 23.9)) });
}
