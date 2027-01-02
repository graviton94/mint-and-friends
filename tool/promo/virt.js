// 가상 시계: 시간 · 타이머 · 화면 그리기를 우리가 한 칸씩 돌린다 (끊김 없는 30fps 녹화)
(() => {
  let t = 0; const base = window.__virtBase || Date.now(); const RDate = Date;
  const raf = []; let rafId = 0; const timers = new Map(); let tid = 0;
  performance.now = () => t;
  class VDate extends RDate { constructor(...a) { if (a.length) super(...a); else super(base + t); } static now() { return base + t; } }
  window.Date = VDate;
  window.requestAnimationFrame = cb => { rafId++; raf.push([rafId, cb]); return rafId; };
  window.cancelAnimationFrame = id => { const i = raf.findIndex(r => r[0] === id); if (i >= 0) raf.splice(i, 1); };
  window.setTimeout = (cb, ms = 0, ...a) => { tid++; timers.set(tid, { at: t + Math.max(0, +ms || 0), cb, a }); return tid; };
  window.clearTimeout = id => timers.delete(id);
  window.setInterval = (cb, ms = 0, ...a) => { tid++; const id = tid; const iv = Math.max(1, +ms || 1);
    const run = () => { timers.set(id, { at: t + iv, cb: () => { run(); cb(...a); }, a: [] }); }; run(); return id; };
  window.clearInterval = id => timers.delete(id);
  window.__step = (dt) => {
    const end = t + dt;
    for (let guard = 0; guard < 10000; guard++) {
      let nid = null, nx = null;
      for (const [id, x] of timers) if (x.at <= end && (!nx || x.at < nx.at)) { nid = id; nx = x; }
      if (!nx) break;
      t = Math.max(t, nx.at); timers.delete(nid);
      try { typeof nx.cb === 'function' ? nx.cb(...nx.a) : eval(nx.cb); } catch (e) { console.error(e); }
    }
    t = end;
    const cbs = raf.splice(0);
    for (const [, cb] of cbs) { try { cb(t); } catch (e) { console.error(e); } }
    return t;
  };
})();
