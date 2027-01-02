// 부드러운 녹화 뒷단: 진짜 lib/main.dart 로 만든 앱을 가상 시계(../virt.js)로 1/30초씩 돌리며 모든 칸을 찍는다.
// 인터넷은 막아 둔다 (운영 서버 · 분석 · 광고에 아무것도 안 감).
// 기다리는 시간도 전부 찍으므로 끊기거나 건너뛰는 곳이 없다. 소리는 게임이 튼 시각 · 크기를 그대로 적어 두었다가 mix.py 가 붙인다.
const { chromium } = require('playwright'); const fs = require('fs'), path = require('path'); const { spawn } = require('child_process');
const FPS = 30, W = 393, H = 698.667;
const SOUND = () => {
  const log = window.__snd = []; const P = HTMLMediaElement.prototype; let n = 0; const id = e => e.__i || (e.__i = ++n); const at = () => performance.now();
  const name = e => (decodeURIComponent(e.currentSrc || e.src || '').split('/').pop() || '').split('?')[0];
  const put = (e, k, v) => log.push([Math.round(at()), id(e), k, name(e), v]);
  const play = P.play, pause = P.pause; P.play = function () { put(this, 'play', [this.__v ?? this.volume, this.playbackRate, this.loop, this.currentTime]); return play.call(this); }; P.pause = function () { put(this, 'pause'); return pause.call(this); };
  for (const k of ['volume', 'playbackRate', 'loop', 'currentTime']) { const d = Object.getOwnPropertyDescriptor(P, k); Object.defineProperty(P, k, { ...d, set(v) { put(this, k, v); d.set.call(this, v); } }); }
  // 게임은 크기를 소리마다 달린 조절기(GainNode)로 바꾼다
  const A = window.AudioContext || window.webkitAudioContext; if (!A) return;
  const mes = A.prototype.createMediaElementSource; A.prototype.createMediaElementSource = function (el) { const s = mes.call(this, el); s.__el = el; return s; };
  const con = AudioNode.prototype.connect; AudioNode.prototype.connect = function (d, ...a) { if (this.__el && d instanceof GainNode) { d.gain.__el = this.__el; this.__el.__v = d.gain.value; put(this.__el, 'volume', d.gain.value); } return con.call(this, d, ...a); };
  const g = Object.getOwnPropertyDescriptor(AudioParam.prototype, 'value'); Object.defineProperty(AudioParam.prototype, 'value', { ...g, set(v) { if (this.__el) { this.__el.__v = v; put(this.__el, 'volume', v); } g.set.call(this, v); } });
};
exports.open = async (save, out, time, { lang = 'ko', url = process.env.URL || 'http://localhost:8873/', width = 1080, crf = 17, wait = false } = {}) => {
  const br = await chromium.launch({ args: ['--autoplay-policy=no-user-gesture-required', '--host-resolver-rules=MAP * ~NOTFOUND , EXCLUDE localhost'] });
  const c = await br.newContext({ viewport: { width: W, height: Math.round(H) }, deviceScaleFactor: (width + 2) / W, locale: lang === 'ko' ? 'ko-KR' : lang, timezoneId: 'Asia/Seoul' });
  const p = await c.newPage(); const errs = []; p.on('pageerror', e => errs.push(e.message.slice(0, 300)));
  await p.addInitScript(t => { window.__virtBase = t; }, +new Date(time)); await p.addInitScript({ path: path.join(__dirname, '../virt.js') }); await p.addInitScript(SOUND);
  await p.addInitScript(([s]) => { if (!localStorage.getItem('cap')) { localStorage.setItem('cap', '1'); if (s) { localStorage.setItem('flutter.save_v3', JSON.stringify(s)); localStorage.setItem('flutter.tutorial_v1', '99'); } } }, [save]);
  await p.goto(url); const cdp = await c.newCDPSession(p);
  // 이 연결에도 화면 배율을 알려 줘야 진짜 해상도로 찍힌다 (안 하면 393 폭으로 찍힌다)
  await cdp.send('Emulation.setDeviceMetricsOverride', { width: W, height: Math.round(H), deviceScaleFactor: (width + 2) / W, mobile: false });
  const step = ms => p.evaluate(m => window.__step(m), ms);
  // 앱을 내려받는 동안은 찍지 않는다 (첫 화면이 그려질 때까지)
  for (let i = 0; i < 400 && !await p.evaluate(() => !!document.querySelector('flutter-view, flt-glass-pane')); i++) { await step(20); await p.waitForTimeout(50); }
  for (let i = 0; i < 40; i++) { await step(20); await p.waitForTimeout(40); }
  let rec = !wait, zero = await p.evaluate(() => { window.__snd.length = 0; return performance.now(); });
  const ff = spawn('ffmpeg', ['-nostdin', '-v', 'error', '-y', '-f', 'image2pipe', '-framerate', String(FPS), '-c:v', 'mjpeg', '-i', '-', '-vf', `crop=${width}:${width * 16 / 9}:0:0,format=yuv420p`, '-c:v', 'libx264', '-preset', 'veryfast', '-crf', String(crf), '-g', '60', '-r', String(FPS), out + '/video.mkv'], { stdio: ['pipe', 'inherit', 'inherit'] });
  const end = new Promise(r => ff.on('close', r)); let ticks = 0, frames = 0, left = 0, n = 0, last, closed = false;
  const frame = async () => {
    await step(1000 / FPS); ticks++; if (!rec) return; const { data } = await cdp.send('Page.captureScreenshot', { format: 'jpeg', quality: 93, optimizeForSpeed: true }); last = Buffer.from(data, 'base64');
    if (closed) return; frames++; if (!ff.stdin.write(last)) await new Promise(r => ff.stdin.once('drain', r));
  };
  const sleep = async ms => { left += ms; while (left >= 1000 / FPS) { left -= 1000 / FPS; await frame(); } };
  return {
    // wait 로 열면 begin() 부터 찍는다 (기능별 영상: 들어가는 길은 빼고 홈 화면부터)
    begin: async () => { if (!rec) { zero = await p.evaluate(() => performance.now()); rec = true; } },
    name: 'film', page: p, sleep, errs, sec: () => frames / FPS, clock: () => ticks / FPS,
    now: () => p.evaluate(() => Date.now()),
    tap: async (x, y) => { await p.mouse.move(x, y); await p.mouse.down(); await sleep(70); await p.mouse.up(); },
    drag: async (x1, y1, x2, y2, ms = 300) => { await p.mouse.move(x1, y1); await p.mouse.down(); const k = Math.max(4, Math.round(ms * FPS / 1000)); for (let i = 1; i <= k; i++) { const q = i / k, e = q * q * (3 - 2 * q); await p.mouse.move(x1 + (x2 - x1) * e, y1 + (y2 - y1) * e); await frame(); } await p.mouse.up(); },
    shot: async name => { const f = `${out}/${String(n++).padStart(3, '0')}-${name}.jpg`; if (last) fs.writeFileSync(f, last); return f; },
    state: async () => { const s = await p.evaluate(() => localStorage.getItem('flutter.save_v3')); return s ? JSON.parse(JSON.parse(s)) : null; },
    ui: async () => {
      await p.evaluate(() => { const e = document.querySelector('flt-semantics-placeholder'); if (e) e.click(); });
      return p.evaluate(() => [...document.querySelectorAll('flt-semantics')].map(e => { const r = e.getBoundingClientRect(); const own = e.getAttribute('aria-label') || [...e.childNodes].filter(n => n.nodeType === 3 || n.tagName === 'SPAN').map(n => n.textContent).join(' '); return { t: (own || '').trim(), x: r.x, y: r.y, w: r.width, h: r.height, b: e.getAttribute('role') === 'button' || e.hasAttribute('flt-tappable') }; }).filter(e => (e.t || e.b) && e.w > 0));
    },
    close: async () => { closed = true; const s = await p.evaluate(() => window.__snd); fs.writeFileSync(out + '/sound.json', JSON.stringify({ zero, dur: frames / FPS, log: s })); ff.stdin.end(); await end; await br.close(); },
  };
};
