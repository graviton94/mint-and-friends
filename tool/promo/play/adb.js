// 에뮬레이터 뒷단: adb 로 누르고, 접근성 트리로 글자를 읽고, 저장 파일을 읽기만 한다.
const { execFile } = require('child_process'); const fs = require('fs');
const PKG = 'io.github.graviton94.mintandfriends';
const PREF = `/data/data/${PKG}/shared_prefs/FlutterSharedPreferences.xml`;
const run = (args, o = {}) => new Promise((ok, no) => execFile('adb', args, { maxBuffer: 64e6, timeout: 30000, ...o }, (e, out) => e ? no(e) : ok(out)));
const sh = (c, o) => run(['shell', c], o);
const sleep = ms => new Promise(r => setTimeout(r, ms));
const un = s => s.replace(/&#(\d+);/g, (_, n) => String.fromCodePoint(+n)).replace(/&#x([0-9a-f]+);/gi, (_, n) => String.fromCodePoint(parseInt(n, 16))).replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"').replace(/&apos;/g, "'").replace(/&amp;/g, '&');
exports.PKG = PKG; exports.PREF = PREF; exports.sh = sh; exports.run = run; exports.sleep = sleep;
// 기기 안의 눈과 손(Eye.java)에 한 줄씩 묻는다
const net = require('net'); let eye, wait = [], buf = '';
const link = () => new Promise((ok, no) => { const s = net.connect(9555, '127.0.0.1', () => ok(s)); s.setEncoding('utf8'); s.on('error', no); s.on('data', d => { buf += d; let i; while ((i = buf.indexOf('\n')) >= 0) { const l = buf.slice(0, i); buf = buf.slice(i + 1); const w = wait.shift(); if (w) w(l); } }); s.on('close', () => { eye = null; buf = ''; wait.splice(0).forEach(w => w('ERR closed')); }); });
const ask = async c => {
  if (!eye) { await run(['forward', 'tcp:9555', 'localabstract:mint_eye']); eye = await link(); }
  return new Promise((ok, no) => { const t = setTimeout(() => { if (eye) eye.destroy(); no(Error('eye timeout ' + c)); }, 15000); wait.push(l => { clearTimeout(t); l.startsWith('ERR') ? no(Error(l)) : ok(l); }); eye.write(c + '\n'); });
};
exports.ask = ask;
exports.open = async (out, k) => {
  let n = 0; const px = v => Math.round(v * k);
  return {
    name: 'adb', sleep,
    tap: (x, y) => ask(`tap ${px(x)} ${px(y)}`),
    drag: (x1, y1, x2, y2, ms = 300) => ask(`drag ${px(x1)} ${px(y1)} ${px(x2)} ${px(y2)} ${ms}`),
    back: () => ask('key 4'),
    shot: async name => { const f = `${out}/shots/${String(n++).padStart(3, '0')}-${name}.png`; try { fs.writeFileSync(f, await run(['exec-out', 'screencap', '-p'], { encoding: 'buffer' })); } catch (e) { } return f; },
    now: async () => +(await sh('date +%s%3N')).trim(),
    state: async () => { const x = await sh(`cat ${PREF}`); const m = x.match(/<string name="flutter\.save_v3">([\s\S]*?)<\/string>/); return m ? JSON.parse(un(m[1])) : null; },
    ui: async () => JSON.parse(await ask('ui')).map(e => ({ t: e.t.trim(), x: e.x / k, y: e.y / k, w: e.w / k, h: e.h / k, b: e.b, p: e.p })).filter(e => e.p === PKG && (e.t || e.b) && e.w > 0 && e.h > 0),
  };
};
