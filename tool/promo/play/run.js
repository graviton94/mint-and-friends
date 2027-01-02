// node run.js 장면 출력폴더 : 에뮬레이터를 조작하며 처음부터 끝까지 끊지 않고 녹화한다.
const fs = require('fs'); const { spawn } = require('child_process'); const A = require('./adb');
(async () => {
  const [, , name, out] = process.argv; fs.mkdirSync(out + '/shots', { recursive: true });
  const sc = require('./scenes')[name]; const T = m => Math.max(20, m * 60 - (Date.now() - t0) / 1000); const b = await A.open(out, +process.env.DENS / 160);
  let t0 = Date.now(); const mmss = () => { const s = (Date.now() - t0) / 1000; return `${String(s / 60 | 0).padStart(2, '0')}:${(s % 60).toFixed(1).padStart(4, '0')}`; };
  const log = m => { const l = `${mmss()} ${m}`; console.log(l); fs.appendFileSync(out + '/log.txt', l + '\n'); };
  const ch = m => { log('## ' + m); fs.appendFileSync(out + '/timecodes.txt', `${mmss()}\t${m}\n`); return b.shot(m.replace(/[^\w가-힣]+/g, '_')); };
  const B = require('./bot')(b, log); B._vnow = b.now; B.ch = (...a) => ch(...a);
  await A.sh('rm -f /sdcard/rec*.mp4');
  // 소리: 기기가 내는 소리를 scrcpy 로 그대로 받는다 (REC=sc 면 그림도 함께, 아니면 그림은 screenrecord)
  const R = process.env.RATE || 8000000, sc2 = process.env.REC === 'sc', fd = fs.openSync(out + '/scrcpy.txt', 'a');
  const args = ['--no-window', '--no-playback', '--no-control', '--audio-codec=aac', '--audio-bit-rate=160K', '--audio-source=output', ...(sc2 ? ['--max-fps=30', '--video-bit-rate=' + R, '--record=' + out + '/raw.mp4'] : ['--no-video', '--record=' + out + '/sound.m4a'])];
  const au = spawn(process.env.SCRCPY || 'scrcpy', args, { stdio: ['ignore', fd, fd] }); au.on('error', e => log('scrcpy ' + e)); au.on('exit', c => log('scrcpy exit ' + c));
  for (let i = 0; i < 40 && !/Recording started/.test(fs.readFileSync(out + '/scrcpy.txt', 'utf8')); i++) await b.sleep(250);
  fs.writeFileSync(out + '/t_sound', String(Date.now()));
  let dead = false; const rec = sc2 ? null : spawn('adb', ['shell', `screenrecord --bit-rate ${R} --time-limit 0 /sdcard/rec.mp4`], { stdio: 'inherit' });
  if (rec) rec.on('exit', c => { dead = true; log('recorder exit ' + c); }); else dead = true;
  await b.sleep(1500); t0 = Date.now(); fs.writeFileSync(out + '/t_video', String(t0 - 1500));
  await A.sh(`monkey -p ${A.PKG} -c android.intent.category.LAUNCHER 1`);
  const stop = setTimeout(() => { log('time limit'); finish(); }, (+process.env.LIMIT || 1500) * 1000);
  // 무엇이 느리게 하는지 남긴다
  for (const s of [40, 120, 400]) setTimeout(() => { A.sh('top -b -n 1 -m 14').then(x => fs.appendFileSync(out + '/top.txt', x)).catch(() => { }); require('child_process').exec('top -b -n 1 | head -20; pactl list short sink-inputs', (e, x) => fs.appendFileSync(out + '/top.txt', '\n== 컴퓨터\n' + x)); }, s * 1000);
  let done = false;
  const finish = async () => { if (done) return; done = true; clearTimeout(stop); ch('끝'); await b.sleep(1500); await A.sh('pkill -INT screenrecord').catch(() => { }); for (let i = 0; i < 40 && !dead; i++) await b.sleep(500); au.kill('SIGINT'); await b.sleep(4000); if (rec) await A.run(['pull', '/sdcard/rec.mp4', out + '/raw.mp4'], { timeout: 600000 }).catch(e => log(String(e))); process.exit(0); };
  try { await sc.run(b, B, ch, T); } catch (e) { log('ERR ' + e.stack); }
  await finish();
})();
