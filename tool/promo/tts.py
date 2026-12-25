#!/usr/bin/env python3
"""홍보 영상 나레이션: 에피소드 JSON 의 vo 줄을 Google Cloud TTS(Chirp 3 HD)로 ogg 로 만든다 (tool/promo/tts/ 에 커밋해 다시 쓴다).

사용: python3 tool/promo/tts.py <outDir> <lang,lang> <episode.json>...
인증: GOOGLE_APPLICATION_CREDENTIALS (Actions 에서는 google-github-actions/auth 가 넣어 준다)
같은 문장은 다시 만들지 않는다 (파일 이름에 문장 해시).
"""
import base64, hashlib, json, os, sys

import google.auth
import google.auth.transport.requests
import requests

VOICE = {'ko': 'ko-KR', 'en': 'en-US', 'ja': 'ja-JP', 'es': 'es-US', 'id': 'id-ID', 'vi': 'vi-VN', 'de': 'de-DE', 'tr': 'tr-TR'}
NAME = os.environ.get('PROMO_VOICE', 'Aoede')


def key(text):
    return hashlib.sha1(text.encode()).hexdigest()[:10]


def main():
    out, langs, eps = sys.argv[1], sys.argv[2].split(','), sys.argv[3:]
    cred, _ = google.auth.default(scopes=['https://www.googleapis.com/auth/cloud-platform'])
    cred.refresh(google.auth.transport.requests.Request())
    s = requests.Session()
    s.headers['Authorization'] = f'Bearer {cred.token}'
    if getattr(cred, 'quota_project_id', None) or os.environ.get('GCP_PROJECT'):
        s.headers['x-goog-user-project'] = cred.quota_project_id or os.environ['GCP_PROJECT']
    sample = os.environ.get('PROMO_SAMPLE') == '1'
    for name in NAME.split(','):
      for ep in eps:
        for shot in json.load(open(ep)).get('shots', []):
            vo = shot.get('vo')
            if not vo or (sample and not shot.get('sample')):
                continue
            for lang in langs:
                text = vo.get(lang)
                if not text:
                    continue
                path = os.path.join(out, name, lang, f'{key(text)}.ogg')
                if os.path.exists(path):
                    continue
                os.makedirs(os.path.dirname(path), exist_ok=True)
                r = s.post('https://texttospeech.googleapis.com/v1/text:synthesize', json={
                    'input': {'text': text},
                    'voice': {'languageCode': VOICE[lang], 'name': f'{VOICE[lang]}-Chirp3-HD-{name}'},
                    'audioConfig': {'audioEncoding': 'OGG_OPUS', 'sampleRateHertz': 48000},
                })
                if r.status_code != 200:
                    sys.exit(f'{lang} {shot["id"]}: {r.status_code} {r.text[:300]}')
                open(path, 'wb').write(base64.b64decode(r.json()['audioContent']))
                print(name, lang, shot['id'], path)


if __name__ == '__main__':
    main()
