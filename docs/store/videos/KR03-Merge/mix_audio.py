import subprocess,sys,json, pathlib, numpy as np, wave, os
asset=pathlib.Path(os.environ.get("MINT_PROMO_AUDIO", "../../mint-promo-src/assets/audio"))
source=pathlib.Path(sys.argv[1]); dur=float(sys.argv[2]); out=sys.argv[3]; mode=sys.argv[4] if len(sys.argv)>4 else 'A'
rate=44100; pcm=np.zeros((round(rate*dur),2),dtype=np.float32)
for sec,sfx,vol in json.loads(source.read_text()):
    raw=subprocess.check_output(['ffmpeg','-v','error','-i',str(asset/(sfx+'.ogg')),'-ar',str(rate),'-ac','2','-f','f32le','-'])
    samples=np.frombuffer(raw,dtype=np.float32).reshape(-1,2)*vol
    n=round(sec*rate); k=min(len(samples),len(pcm)-n)
    if n>=0 and k>0: pcm[n:n+k]+=samples[:k]
peak=float(abs(pcm).max())
if peak>0: pcm *= .63/peak
with wave.open(out,'wb') as w:
    w.setnchannels(2);w.setsampwidth(2);w.setframerate(rate);w.writeframes((np.clip(pcm,-1,1)*32767).astype('<i2').tobytes())
print('peak',.63,'seconds',dur)
