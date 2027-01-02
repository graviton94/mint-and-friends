// 에뮬레이터 뒷단: adb 로 누르고, 접근성 트리로 글자를 읽고, 저장 파일을 읽기만 한다.
const { execFile } = require('child_process'); const fs = require('fs');
const PKG = 'io.github.graviton94.mintandfriends';
const PREF = `/data/data/${PKG}/shared_prefs/FlutterSharedPreferences.xml`;
const run = (args, o = {}) => new Promise((ok, no) => execFile('adb', args, { maxBuffer: 64e6, timeout: 30000, ...o }, (e, out) => e ? no(e) : ok(out)));
const sh = (c, o) => run(['shell', c], o);
const sleep = ms => new Promise(r => setTimeout(r, ms));
const un = s => s.replace(/&#(\d+);/g, (_, n) => String.fromCodePoint(+n)).replace(/&#x([0-9a-f]+);/gi, (_, n) => String.fromCodePoint(parseInt(n, 16))).replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"').replace(/&apos;/g, "'").replace(/&amp;/g, '&');
exports.PKG = PKG; exports.PREF = PREF; exports.sh = sh; exports.run = run; exports.sleep = sleep;
exports.open = async (out, k) => {
  let n = 0; const px = v => Math.round(v * k);
  return {
    name: 'adb', sleep,
    tap: (x, y) => sh(`input tap ${px(x)} ${px(y)}`),
    drag: (x1, y1, x2, y2, ms = 300) => sh(`input swipe ${px(x1)} ${px(y1)} ${px(x2)} ${px(y2)} ${ms}`),
    shot: async name => { const f = `${out}/shots/${String(n++).padStart(3, '0')}-${name}.png`; try { fs.writeFileSync(f, await run(['exec-out', 'screencap', '-p'], { encoding: 'buffer' })); } catch (e) { } return f; },
    now: async () => +(await sh('date +%s%3N')).trim(),
    state: async () => { const x = await sh(`cat ${PREF}`); const m = x.match(/<string name="flutter\.save_v3">([\s\S]*?)<\/string>/); return m ? JSON.parse(un(m[1])) : null; },
    ui: async () => {
      await sh('rm -f /sdcard/ui.xml; uiautomator dump /sdcard/ui.xml >/dev/null 2>&1'); const x = await sh('cat /sdcard/ui.xml');
      return [...x.matchAll(/<node [^>]*>/g)].map(([s]) => { const a = q => un((s.match(new RegExp(` ${q}="([^"]*)"`)) || [, ''])[1]); const [x1, y1, x2, y2] = a('bounds').match(/-?\d+/g).map(Number); return { t: (a('text') || a('content-desc')).trim(), x: x1 / k, y: y1 / k, w: (x2 - x1) / k, h: (y2 - y1) / k, b: a('clickable') === 'true', p: a('package') }; }).filter(e => e.p === PKG && (e.t || e.b) && e.w > 0);
    },
  };
};
