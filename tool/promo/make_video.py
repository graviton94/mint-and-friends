"""녹화한 프레임(record.js 출력)을 에피소드의 compose 대로 이어 붙여 MP4 로.
python3 tool/promo/make_video.py <episode.json> <프레임 폴더(record.js 의 outDir)> <언어> <출력 폴더>
→ <출력 폴더>/<compose.name>-<언어>.mp4 (1080×1920, 30fps, H.264 high, yuv420p)"""
import json
import subprocess
import sys

ep, rec, lang, out = sys.argv[1:5]
c = json.load(open(ep))['compose']
FPS = 30
args, chains, lens = ['ffmpeg', '-y', '-loglevel', 'error'], [], []
for i, part in enumerate(c['parts']):
    args += ['-framerate', str(FPS), '-start_number', str(part.get('from', 0)), '-i', f"{rec}/{lang}/{part['id']}/f%04d.jpg"]
    trim = f"trim=end_frame={part['to'] - part.get('from', 0)}," if 'to' in part else ''
    chains.append(f'[{i}:v]{trim}setpts=PTS-STARTPTS,format=yuv420p[p{i}]')
    if 'to' in part:
        lens.append((part['to'] - part.get('from', 0)) / FPS)
x = c.get('xfade', 0.4)
cur, t = '[p0]', 0.0
for i in range(1, len(c['parts'])):
    t += lens[i - 1] - (x if i > 1 else 0)
    chains.append(f'{cur}[p{i}]xfade=transition=fade:duration={x}:offset={t - x:.3f},format=yuv420p[x{i}]')
    cur = f'[x{i}]'
f = f"{out}/{c['name']}-{lang}.mp4"
args += ['-filter_complex', ';'.join(chains), '-map', cur, '-c:v', 'libx264', '-profile:v', 'high', '-crf', '18',
         '-preset', 'slow', '-r', str(FPS), '-movflags', '+faststart', f]
subprocess.run(args, check=True)
print(f)
