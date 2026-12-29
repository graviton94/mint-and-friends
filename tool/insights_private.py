#!/usr/bin/env python3
"""지표를 저장소에 남기지 않고 지금 보는 사람에게만 보여 준다 (D-330).
사용: python3 tool/insights_private.py [일수=7] [ga|first20|update|orders|growth|ads|front|econ]
일회용 열쇠를 만들어 insights.yml 을 돌리고, 로그에 찍힌 암호문을 받아 여기서 푼다. 열쇠와 결과는 파일로 남지 않는다."""
import base64, gzip, json, os, re, subprocess, sys, tempfile, time

REPO = 'graviton94/mint-and-friends'
BRANCH = 'ccr-dfef2a86-bm7r83'
WF = f'repos/{REPO}/actions/workflows/insights.yml'


def run(*a, data=None):
    return subprocess.run(a, input=data, capture_output=True, check=True).stdout


def api(path):
    return json.loads(run('gh', 'api', path))


days = sys.argv[1] if len(sys.argv) > 1 else '7'
mode = sys.argv[2] if len(sys.argv) > 2 else 'ga'
with tempfile.TemporaryDirectory() as d:
    key, dk = f'{d}/k.pem', f'{d}/dk'
    run('openssl', 'genpkey', '-algorithm', 'RSA', '-pkeyopt', 'rsa_keygen_bits:3072', '-out', key)
    pub = base64.b64encode(run('openssl', 'pkey', '-in', key, '-pubout', '-outform', 'DER')).decode()
    last = max([r['id'] for r in api(f'{WF}/runs?per_page=5')['workflow_runs']] or [0])
    run('gh', 'api', '-X', 'POST', f'{WF}/dispatches', '-f', f'ref={BRANCH}', '-f', f'inputs[days]={days}',
        '-f', f'inputs[mode]={mode}', '-f', f'inputs[pub]={pub}')
    rid = None
    for _ in range(90):
        time.sleep(4)
        new = [r for r in api(f'{WF}/runs?per_page=5')['workflow_runs'] if r['id'] > last]
        if new:
            rid = new[-1]['id']
            if new[-1]['status'] == 'completed':
                break
    else:
        sys.exit(f'끝나지 않음: run {rid}')
    job = api(f'repos/{REPO}/actions/runs/{rid}/jobs')['jobs'][0]
    log = run('gh', 'api', f"repos/{REPO}/actions/jobs/{job['id']}/logs").decode()
    k = re.search(r'KEY:([A-Za-z0-9+/=]+):', log)
    if not k:
        sys.exit(f"암호문이 없음: run {rid} {new[-1]['conclusion']}")
    open(dk, 'wb').write(run('openssl', 'pkeyutl', '-decrypt', '-inkey', key, '-pkeyopt', 'rsa_padding_mode:oaep',
                             data=base64.b64decode(k[1])))
    os.chmod(dk, 0o600)
    body = base64.b64decode(''.join(re.findall(r'DAT:([A-Za-z0-9+/=]+):', log)))
    print(gzip.decompress(run('openssl', 'enc', '-d', '-aes-256-cbc', '-pbkdf2', '-pass', f'file:{dk}', data=body)).decode())
