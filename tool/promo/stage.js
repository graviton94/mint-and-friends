// 홍보 영상 무대: 한 장면을 캔버스로 부드럽게 그린다 (소수점 위치, 그림자, 빛, 깊이).
// 사용: node tool/promo/stage.js <scene.js> <out.mp4> [--lang ko] [--at 초,초,... 그림만 <out.jpg>]
//   장면 폴더에 text.json ({언어: {...}}) 이 있으면 그 언어 것이 TEXT 로 들어간다. 로고는 언어에 맞게 바뀐다. 일본어는 PROMO_JA_FONT 에 전체 글꼴 (앱 안 글꼴은 줄인 것)
//   scene.js (브라우저에서 돈다): ASSETS = ['friends/bori_idle', ...], DUR = 초, setup(S), draw(ctx, t, S)
const { chromium } = require('playwright'), fs = require('fs'), path = require('path'), { spawn } = require('child_process');
const ROOT = path.resolve(__dirname, '../..'), FPS = 30, W = 1080, H = 1920;
const LIB = `
const W=${W},H=${H},IMG={};
const clamp=(v,a=0,b=1)=>Math.max(a,Math.min(b,v)),lerp=(a,b,k)=>a+(b-a)*k;
const ease=k=>{k=clamp(k);return k*k*k*(k*(k*6-15)+10)},span=(t,a,b)=>ease((t-a)/(b-a));
const rnd=i=>{const x=Math.sin(i*127.1+311.7)*43758.5453;return x-Math.floor(x)};
const canvas=(w,h)=>{const c=document.createElement('canvas');c.width=w;c.height=h;return c};
// 값이 시간에 따라 부드럽게 바뀐다: keys = [[t, v], ...]
const track=(keys,t)=>{if(t<=keys[0][0])return keys[0][1];for(let i=1;i<keys.length;i++){if(t<keys[i][0]){const k=ease((t-keys[i-1][0])/(keys[i][0]-keys[i-1][0]));const a=keys[i-1][1],b=keys[i][1];return Array.isArray(a)?a.map((v,j)=>lerp(v,b[j],k)):lerp(a,b,k)}}return keys[keys.length-1][1]};
// 그림을 밤 색으로 물들이고 (투명한 곳은 그대로) 필요하면 흐리게
const graded=(im,w,color,amt,blur=0)=>{const h=im.height*w/im.width,p=blur*3,c=canvas(w+p*2,h+p*2),x=c.getContext('2d');x.imageSmoothingQuality='high';if(blur)x.filter='blur('+blur+'px)';x.drawImage(im,p,p,w,h);x.filter='none';x.globalCompositeOperation='source-atop';x.globalAlpha=amt;const m=canvas(c.width,c.height),mx=m.getContext('2d');mx.drawImage(c,0,0);mx.globalCompositeOperation='source-in';mx.fillStyle=color;mx.fillRect(0,0,m.width,m.height);x.globalCompositeOperation='multiply';x.drawImage(m,0,0);c.pad=p;c.w=w;c.h=h;return c};
const glow=(ctx,x,y,r,color,a)=>{const g=ctx.createRadialGradient(x,y,0,x,y,r);g.addColorStop(0,'rgba('+color+','+a+')');g.addColorStop(.35,'rgba('+color+','+a*.42+')');g.addColorStop(1,'rgba('+color+',0)');ctx.fillStyle=g;ctx.fillRect(x-r,y-r,r*2,r*2)};
const shadow=(ctx,x,y,w,a)=>{ctx.save();ctx.translate(x,y);ctx.scale(1,.24);const g=ctx.createRadialGradient(0,0,0,0,0,w/2);g.addColorStop(0,'rgba(38,46,98,'+a+')');g.addColorStop(.6,'rgba(38,46,98,'+a*.6+')');g.addColorStop(1,'rgba(38,46,98,0)');ctx.fillStyle=g;ctx.fillRect(-w/2,-w/2,w,w);ctx.restore()};
// 가장 긴 줄이 화면 안에 들어오게 줄인다
const fit=(ctx,lines,size,max=960)=>{ctx.font=size+'px Stage';return Math.min(size,Math.floor(size*max/Math.max(...lines.map(l=>ctx.measureText(l).width))))};
// 베트남어 글꼴은 가늘어서 살짝 두껍게
const ink=(ctx,s,x,y)=>{if(LANG==='vi'){ctx.lineWidth=3;ctx.lineJoin='round';ctx.strokeText(s,x,y)}ctx.fillText(s,x,y)};
// 글자: 크림색 + 부드러운 그림자 (두꺼운 테두리 없음)
const caption=(ctx,lines,y,size,a,rise=0)=>{if(a<=0)return;ctx.save();ctx.globalAlpha=a;size=fit(ctx,lines,size);ctx.font=size+'px Stage';ctx.textAlign='center';ctx.textBaseline='middle';lines.forEach((l,i)=>{const yy=y+i*size*1.32+rise;ctx.shadowColor='rgba(16,22,64,.85)';ctx.shadowBlur=22;ctx.shadowOffsetY=4;ctx.fillStyle=ctx.strokeStyle='#fff6dc';ink(ctx,l,W/2,yy);ctx.shadowBlur=6;ink(ctx,l,W/2,yy)});ctx.restore()};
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
// 대사: 글자가 한 자씩 톡톡 뜬다 (소리는 stage_sound.py 의 talk 와 같은 빠르기: 한 자 0.1초, 글자가 20자를 넘으면 모두 2초 안에, 줄 사이 0.35초)
function talk(ctx, t, lines, a, b, y, who) {
  const k = Math.min(span(t, a - .3, a), 1 - span(t, b - .5, b)); if (k <= 0) return; name(ctx, who, y - 96, k);
  let at = a; ctx.save(); const sz = fit(ctx, lines, 80), step = Math.min(.1, 2 / lines.join('').replace(/ /g, '').length); ctx.font = sz + 'px Stage'; const w = lines.map(l => ctx.measureText(l).width); ctx.textAlign = 'left'; ctx.textBaseline = 'middle'; ctx.shadowColor = 'rgba(16,22,64,.85)'; ctx.shadowOffsetY = 4; ctx.fillStyle = ctx.strokeStyle = '#fff6dc';
  lines.forEach((l, i) => { let n = ''; for (const ch of l) { const u = clamp((t - at) / .08); if (u > 0) { const x = W / 2 - w[i] / 2 + ctx.measureText(n).width, yy = y + i * sz * 1.32 + (1 - u) * 10; ctx.globalAlpha = k * u; ctx.shadowBlur = 22; ink(ctx, ch, x, yy); ctx.shadowBlur = 6; ink(ctx, ch, x, yy); } n += ch; if (ch !== ' ') at += step; } at += .35; });
  ctx.restore();
}
const on = (t, a) => (t >= a ? 1 : 0); // 표정은 한 번에 바꾼다 (겹쳐 보이지 않게)
const hopAt = (a) => (q) => { let h = 0; for (const s of a) { const k = (q - s) / .46; if (k > 0 && k < 1) h = Math.max(h, Math.sin(k * Math.PI)); } return h; }; // 폴짝 뛰는 시각들
// 이야기 자막 (나레이션이 읽는 문장)
const say = (ctx, t, lines, a, b, y) => { const k = Math.min(span(t, a, a + .6), 1 - span(t, b - .5, b)), u = (1 - span(t, a, a + .8)) * 16; caption(ctx, lines, y, 80, k, u); };
// 끝 화면: 로고 → 게임 소개 (TEXT.tag, 읽지 않는다) → Google Play
function ending(ctx, t, a) {
  const e = span(t, a, a + 1); if (e > 0) { const L = IMG['title/logo_ko'], w = 700, h = w * L.height / L.width, cy = Math.min(250, 378 - h / 2); ctx.save(); ctx.globalAlpha = e; ctx.shadowColor = 'rgba(16,22,64,.6)'; ctx.shadowBlur = 30; ctx.drawImage(L, 540 - w / 2, cy - h / 2 + (1 - e) * 18, w, h); ctx.restore(); }
  caption(ctx, [TEXT.tag], 452, 66, span(t, a + .6, a + 1.5)); caption(ctx, ['Google Play'], 545, 54, span(t, a + 1.1, a + 2));
}
`;
(async () => {
  const [scene, out] = process.argv.slice(2), at = process.argv.indexOf('--at'), li = process.argv.indexOf('--lang'), L = li > 0 ? process.argv[li + 1] : 'ko';
  const tf = path.join(path.dirname(scene), 'text.json'), TEXT = fs.existsSync(tf) ? JSON.parse(fs.readFileSync(tf, 'utf8'))[L] : {};
  const font = L === 'ja' ? process.env.PROMO_JA_FONT || path.join(ROOT, 'assets/fonts/MochiyPopOne-ja.ttf') : path.join(ROOT, L === 'vi' ? 'assets/fonts/Nunito-Vietnamese.ttf' : 'assets/fonts/Jua.ttf');
  const art = n => (n === 'title/logo_ko' ? 'title/logo_' + (['ko', 'ja', 'de', 'tr'].includes(L) ? L : 'en') : n);
  const code = fs.readFileSync(scene, 'utf8');
  const names = eval(code.match(/const ASSETS\s*=\s*(\[[\s\S]*?\]);/)[1]);
  const uri = (f, m) => `data:${m};base64,` + fs.readFileSync(path.resolve(ROOT, f)).toString('base64');
  const html = `<style>@font-face{font-family:Stage;src:url(${uri(font, 'font/ttf')})}body{margin:0}</style><canvas id=c width=${W} height=${H}></canvas>
<script>const TEXT=${JSON.stringify(TEXT)},LANG='${L}';${LIB}${code}
window.ready=(async()=>{await document.fonts.load('40px Stage','가aあ');const A=${JSON.stringify(Object.fromEntries(names.map(n => [n, uri(`assets/art/${art(n)}.webp`, 'image/webp')])))};
for(const n in A){const i=new Image();i.src=A[n];await i.decode();IMG[n]=i}const S={};setup(S);const ctx=document.getElementById('c').getContext('2d');ctx.imageSmoothingQuality='high';
window.shot=t=>{ctx.setTransform(1,0,0,1,0,0);ctx.globalAlpha=1;ctx.globalCompositeOperation='source-over';ctx.filter='none';draw(ctx,t,S);return document.getElementById('c').toDataURL('image/jpeg',.95)};return DUR})()</script>`;
  const b = await chromium.launch();
  const open = async () => { const p = await b.newPage(); p.on('pageerror', e => console.log('error', String(e))); await p.setContent(html); return [p, await p.evaluate(() => window.ready)]; };
  const grab = async (p, t) => Buffer.from((await p.evaluate(x => window.shot(x), t)).split(',')[1], 'base64');
  if (at > 0) {
    const [p] = await open(), ts = process.argv[at + 1].split(',').map(Number);
    for (const [i, t] of ts.entries()) fs.writeFileSync(out.replace('.jpg', `-${i}.jpg`), await grab(p, t));
  } else {
    const N = 3, pages = await Promise.all(Array.from({ length: N }, open)), n = Math.round(pages[0][1] * FPS);
    const ff = spawn('ffmpeg', ['-y', '-v', 'error', '-f', 'image2pipe', '-c:v', 'mjpeg', '-r', FPS, '-i', '-', '-c:v', 'libx264', '-preset', 'medium', '-crf', '17', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', out], { stdio: ['pipe', 'inherit', 'inherit'] });
    for (let i = 0; i < n; i += N) {
      const fr = await Promise.all(pages.map(([p], j) => i + j < n ? grab(p, (i + j) / FPS) : null));
      for (const f of fr) if (f && !ff.stdin.write(f)) await new Promise(r => ff.stdin.once('drain', r));
      if (i % 90 === 0) console.log(i, '/', n);
    }
    ff.stdin.end(); await new Promise(r => ff.on('close', r)); console.log('wrote', out, n);
  }
  await b.close();
})();
