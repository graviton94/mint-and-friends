// 홍보 영상 렌더: 웹 빌드를 가짜 시계로 30fps 프레임마다 정확히 찍는다 (프레임 드랍 없음).
// node render.js <timeline.json> <outdir> [probe]
//   probe: 프레임 대신 shot 지점만 저장 (좌표 찾기용)
const { chromium } = require('playwright');
const fs = require('fs');
const [, , tlPath, out, mode] = process.argv;
const probe = mode === 'probe';
const FPS = 30;
const DT = 1000 / FPS;
(async () => {
  const tl = JSON.parse(fs.readFileSync(tlPath, 'utf8'));
  fs.mkdirSync(out, { recursive: true });
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const ctx = await b.newContext({ viewport: { width: 360, height: 640 }, deviceScaleFactor: probe ? 1 : 3, hasTouch: false });
  const p = await ctx.newPage();
  await p.clock.install({ time: new Date('2026-12-18T10:00:00') });
  // rAF 타임스탬프를 가짜 시계에 묶는다 (실제 시간이 섞이면 친구가 6배로 달렸다)
  await p.addInitScript(() => {
    window.requestAnimationFrame = (cb) => setTimeout(() => cb(performance.now()), 16);
    window.cancelAnimationFrame = (id) => clearTimeout(id);
  });
  await p.goto(tl.url);
  // 부팅: 진짜 시간도 흘려 에셋을 받게 한다
  for (let i = 0; i < (tl.boot || 60); i++) {
    await p.clock.runFor(100);
    await p.waitForTimeout(60);
  }
  let n = 0;
  let mouse = null;
  let rec = true;
  const frame = async () => {
    await p.clock.runFor(DT);
    if (!probe && rec) {
      await p.screenshot({ path: `${out}/f${String(n).padStart(5, '0')}.png` });
    }
    if (rec) n++;
  };
  const hold = async (ms) => {
    const k = Math.round(ms / DT);
    for (let i = 0; i < k; i++) {
      if (probe) {
        await p.clock.runFor(DT);
        if (i % 6 === 0) await p.waitForTimeout(5);
        n++;
      } else await frame();
    }
  };
  for (const s of tl.steps) {
    if ('rec' in s) { rec = s.rec; continue; }
    if (s.wait) await hold(s.wait);
    else if (s.real) {
      // 화면엔 안 담기는 대기 (로딩 넘기기): 시계를 흘리되 프레임은 저장 안 함
      for (let i = 0; i < Math.round(s.real / 100); i++) {
        await p.clock.runFor(100);
        await p.waitForTimeout(20);
      }
    } else if (s.tap) {
      const [x, y] = s.tap;
      await p.mouse.move(x, y);
      // 누르고 떼기는 프레임 없이 바로 (스크린샷이 실제 시간을 잡아먹어 길게 누르기로 읽혔다)
      await p.mouse.down();
      await p.clock.runFor(90);
      await p.mouse.up();
      await hold(90);
    } else if (s.drag) {
      const [x1, y1, x2, y2, ms] = s.drag;
      await p.mouse.move(x1, y1);
      await p.mouse.down();
      await p.clock.runFor(120);
      const k = Math.max(1, Math.round(ms / DT));
      for (let i = 1; i <= k; i++) {
        const t = i / k;
        const e = t < 0.5 ? 2 * t * t : 1 - Math.pow(-2 * t + 2, 2) / 2;
        await p.mouse.move(x1 + (x2 - x1) * e, y1 + (y2 - y1) * e);
        await frame();
      }
      await hold(80);
      await p.mouse.up();
    } else if (s.shot) {
      await p.screenshot({ path: `${out}/${s.shot}.png` });
      console.log('shot', s.shot, 'frame', n, (n / FPS).toFixed(2) + 's');
    }
  }
  console.log('frames', n);
  await b.close();
})();
