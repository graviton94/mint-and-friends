"""출시 버전 → 원격 설정 자동화 검사: python3 -m unittest discover -s tool/ci_test -p 'test_*.py'"""
import contextlib, copy, io, json, os, subprocess, sys, tempfile, unittest
from pathlib import Path
from unittest import mock

TOOL = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TOOL))
import live_version as lv
import remote_config_set as rc

LIVE = {'version': {'versionNumber': '38'}, 'conditions': [{'name': 'c'}], 'parameters': {
    'latest_version_code': {'defaultValue': {'value': '1096'}, 'valueType': 'NUMBER'},
    'min_version_code': {'defaultValue': {'value': '1094'}, 'valueType': 'NUMBER'},
    'coin_scale': {'defaultValue': {'value': '0.9'}, 'conditionalValues': {'c': {'value': '1'}}, 'valueType': 'NUMBER'}}}


class Res(io.BytesIO):
    headers = {'ETag': 'e1'}


def call(*args, tpl=LIVE):
    """가짜 Firebase 로 실행: (오류 문구 또는 None, 게시한 본문 목록, 요청 수)."""
    puts, n = [], [0]

    def fake(req):
        n[0] += 1
        if req.get_method() == 'PUT':
            assert req.get_header('If-match') == 'e1'
            puts.append(json.loads(req.data))
        return Res(json.dumps(tpl).encode())
    err = None
    with mock.patch.dict(os.environ, ACCESS_TOKEN='t', PROJECT='p'), \
            mock.patch('urllib.request.urlopen', fake), contextlib.redirect_stdout(io.StringIO()):
        try:
            rc.run(list(args))
        except rc.BadValue as e:
            err = str(e)
    return err, puts, n[0]


class RemoteConfig(unittest.TestCase):
    def test_1107_changes_only_latest(self):
        err, puts, _ = call('latest_version_code=1107')
        want = copy.deepcopy(LIVE)
        want['parameters']['latest_version_code']['defaultValue']['value'] = '1107'
        self.assertIsNone(err)
        self.assertEqual(puts, [want])

    def test_bad_values_never_reach_firebase(self):
        for v in ('', ' ', 'abc', '1107.5', '-1107', '0', 'nan', 'inf', '1e3', '1107\n', 'store-1.2.1-1107', 'null'):
            err, puts, n = call(f'latest_version_code={v}')
            self.assertTrue(err, v)
            self.assertEqual((puts, n), ([], 0), v)
        for a in ('latest_version_code', 'nope=1', 'coin_scale=', 'coin_scale=nan'):
            self.assertTrue(call(a)[0], a)
        self.assertTrue(call()[0])

    def test_older_version_refused(self):
        for a in ('latest_version_code=1095', 'latest_version_code=999', 'min_version_code=1093'):
            err, puts, _ = call(a)
            self.assertIn('낮은', err)
            self.assertEqual(puts, [])
        self.assertEqual(len(call('latest_version_code=1095', '--allow-lower')[1]), 1)

    def test_one_bad_value_blocks_all(self):
        self.assertEqual(call('coin_scale=0.8', 'latest_version_code=')[1:], ([], 0))
        self.assertEqual(call('coin_scale=0.8', 'latest_version_code=1')[1], [])

    def test_same_value_dry_run_and_show_do_not_publish(self):
        for a in (['latest_version_code=1096'], ['latest_version_code=1107', '--dry-run'], ['show']):
            err, puts, _ = call(*a)
            self.assertEqual((err, puts), (None, []), a)

    def test_economy_change_is_ranged_and_stamped(self):
        err, puts, _ = call('up_growth_flowerSpark=1.75')
        p = puts[0]['parameters']
        self.assertEqual((err, p['up_growth_flowerSpark']['defaultValue'], p['econ_rev']['defaultValue']),
                         (None, {'value': '1.75'}, {'value': '1'}))
        for a in ('up_growth_flowerSpark=3', 'landmark_scale=0', 'up_open_teaPower=1'):
            err, puts, n = call(a)
            self.assertIn('사이여야', err)
            self.assertEqual((puts, n), ([], 0))
        self.assertNotIn('econ_rev', call('area_mushroom_forest_open=1')[1][0]['parameters'])

    def test_unknown_flag(self):
        self.assertTrue(call('latest_version_code=1107', '--dryrun')[0])

    def test_command_line_error_is_clear(self):
        r = subprocess.run([sys.executable, TOOL / 'remote_config_set.py', 'latest_version_code='], capture_output=True, text=True)
        self.assertEqual(r.returncode, 1)
        self.assertIn('::error::원격 설정을 바꾸지 않았습니다', r.stdout)
        self.assertNotIn('Traceback', r.stderr)


def rel(state, *codes):
    return {'releaseName': 'r', 'releaseLifecycleState': 'RELEASE_LIFECYCLE_STATE_' + state,
            'activeArtifacts': [{'versionCode': c} for c in codes]}


def trk(status, *codes):
    return {'status': status, 'versionCodes': [str(c) for c in codes]}


class LiveVersion(unittest.TestCase):
    def test_published(self):
        self.assertEqual(lv.pick([rel('PUBLISHED', 1107)], [trk('completed', 1107)]), 1107)

    def test_in_review_keeps_previous(self):
        self.assertEqual(lv.pick([rel('IN_REVIEW', 1107), rel('PUBLISHED', 1106)], [trk('completed', 1107)]), 1106)

    def test_staged_or_halted_is_not_latest(self):
        for st in ('inProgress', 'halted'):
            self.assertEqual(lv.pick([rel('PUBLISHED', 1107), rel('PUBLISHED', 1106)],
                                     [trk(st, 1107), trk('completed', 1106)]), 1106)

    def test_nothing_live_is_an_error(self):
        for s, t in (([], []), ([rel('IN_REVIEW', 1107)], []), ([rel('PUBLISHED')], []),
                     ([rel('PUBLISHED', 1107)], [trk('inProgress', 1107)])):
            with self.assertRaises(lv.NoLiveVersion):
                lv.pick(s, t)

    def test_output_only_on_success(self):
        for s, code, text in (([rel('PUBLISHED', 1107)], 0, 'code=1107\n'), ([], 1, '')):
            with tempfile.NamedTemporaryFile('r') as f, mock.patch.dict(os.environ, GITHUB_OUTPUT=f.name), \
                    mock.patch.object(lv, 'fetch', return_value=(s, [])), contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(lv.main(), code)
                self.assertEqual(f.read(), text)


if __name__ == '__main__':
    unittest.main()
