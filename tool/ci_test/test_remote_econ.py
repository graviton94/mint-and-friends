"""경제 모델과 실제 진도를 견주는 표 검사 (D-444): python3 -m unittest discover -s tool/ci_test -p 'test_*.py'"""
import json, random, sys, unittest
from pathlib import Path

TOOL = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TOOL))
import bq_econ as be

REF = json.loads((TOOL / 'balance/model_ref.json').read_text())
SES = {'M': 1, 'L': 2, 'A': 4, 'F': 6}


def people(slow=1.0, state='C', n=8, days=60, rev=0, first=0, kinds='MLAF'):
    """모델 그대로(slow=1) 또는 그보다 slow 배 느리게 노는 가짜 사람들."""
    out = []
    for t in kinds:
        for i in range(n):
            for d in range(1, days + 1):
                m = max(1, min(365, int(d / slow)))
                lv = REF[t]['level'][m - 1]
                up = REF[t]['up'].get(str(lv // 5 * 5), {})
                out.append(dict(k=(first, t, i), n=d, ses=SES[t], mins=20.0, level=lv, renew=1, path=None, rev=rev,
                                area=1 + sum(g <= m for g in REF[t]['garden']), bloom=0, inc=int(REF[t]['inc'].get(str(lv), 10) * 100),
                                up='.'.join(str(up.get(q, 0)) for q in be.UP), st=state * len(be.UP)))
    return out


def run(rows):
    lines = []
    return be.report(rows, REF, lines.append), '\n'.join(lines)


class Econ(unittest.TestCase):
    def test_on_model_no_signal(self):
        tips, text = run(people())
        self.assertEqual(tips, [])
        day = REF['F']['garden'][5]
        self.assertIn(f'7번째 {day}(8)/{day}', text)
        self.assertIn('- 없음', text)

    def test_slow_garden(self):
        tips, _ = run(people(slow=1.6))
        self.assertTrue(any('느림' in x and 'area_star_scale' in x for x in tips), tips)

    def test_fast_garden(self):
        tips, _ = run(people(slow=0.6))
        self.assertTrue(any('빠름' in x for x in tips), tips)

    def test_level_gate_means_too_cheap(self):
        tips, _ = run(people(state='G'))
        self.assertTrue(any('up_growth_flowerSpark 높이기' in x for x in tips), tips)

    def test_suggested_keys_exist(self):
        keys = json.loads((TOOL / 'econ_keys.json').read_text())
        for q in be.UP:
            if q not in ('spawnLevel', 'basketTier'):
                self.assertIn(f'up_growth_{q}', keys)
        for k in ('area_star_scale', 'star_step_first'):
            self.assertIn(k, keys)

    def test_few_people_no_judgement(self):
        self.assertEqual(run(people(slow=2, n=1, days=15, kinds='A'))[0], [])

    def test_short_visits_are_counted_apart(self):
        _, text = run(people() + people(slow=9, n=50, days=2, first=1))
        self.assertIn('232명 가운데 3일 이상 논 32명', text)
        self.assertEqual(text.split('[정원', 1)[1], run(people())[1].split('[정원', 1)[1])

    def test_before_the_new_record(self):
        rows = people()
        for r in rows:
            r['up'] = r['st'] = r['inc'] = None
        self.assertIn('기록이 아직 없다', run(rows)[1])

    def test_before_and_after_a_change(self):
        _, text = run(people() + people(slow=1.3, rev=1, first=1))
        self.assertIn('rev 0 | 100%', text)
        self.assertRegex(text, r'rev 1 \| [89]\d%')

    def test_no_person_is_printed(self):
        rows = people(kinds='L')
        for r in rows:
            r['k'] = 'SECRET%s' % (r['k'],)
        self.assertNotIn('SECRET', run(rows)[1])


if __name__ == '__main__':
    unittest.main()
