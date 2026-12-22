#!/usr/bin/env bash
set -euo pipefail
# Actual chronological body begins after dismissal pre-roll; A/B cold openings draw from separate real merge moments.
RAW="${1:-rec/ko/merge}"
OUT="${2:-final}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$OUT"
for V in A B; do
 if [ "$V" = "A" ]; then H=146; HK=1; HFX=merge_3; else H=102; HK=1; HFX=merge_2; fi
 python3 - "$HFX" <<'PY'
import sys,json
h=sys.argv[1]
events=[[.82 if h=="merge_3" else .78,h,.9]]
# body starts at output 2.0s, source 2.0s, so source timings equal output timings
for n,t in enumerate([2.70,4.17,5.67,7.17,8.67,10.17,11.67,13.17]):
 events.append([t,'merge_'+str(n%3+1),.88])
events.append([14.4,'open',.7])
open('audio-events.json','w').write(json.dumps(events))
PY
 python3 "$SCRIPT_DIR/mix_audio.py" audio-events.json 17.9 "$V.wav"
 ffmpeg -hide_banner -loglevel error -y -threads 2 -framerate 30 -start_number "$H" -i "$RAW/f%04d.jpg" -framerate 30 -start_number 60 -i "$RAW/f%04d.jpg" -i "$V.wav" -filter_complex_threads 1 -filter_complex "[0:v]trim=duration=2,setpts=PTS-STARTPTS,crop=900:1600:90:180,scale=1080:1920:flags=lanczos,setsar=1[hook];[1:v]trim=duration=15.9,setpts=PTS-STARTPTS,setsar=1[body];[hook][body]concat=n=2:v=1:a=0,format=yuv420p[v]" -map '[v]' -map 2:a -c:v libx264 -preset fast -crf 20 -profile:v high -r 30 -threads 2 -c:a aac -b:a 192k -movflags +faststart -shortest "$OUT/KR03-Merge-ko-$V.mp4"
 ffprobe -v error -show_entries stream=codec_name,width,height,r_frame_rate,nb_frames,duration:format=duration,size -of json "$OUT/KR03-Merge-ko-$V.mp4" >"$OUT/probe-$V.json"
done
