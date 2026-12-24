"""이달의 이벤트 그림 고르기 (D-382)."""
import sys
import tempfile
import unittest
from datetime import datetime, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import verify_season_assets as v


class EventPicture(unittest.TestCase):
    def test_month_turns_two_days_early_in_korea(self):
        at = lambda *a: v.event_month(datetime(*a, tzinfo=timezone.utc))
        self.assertEqual(at(2027, 1, 29, 14, 59), '2027-01')  # 한국 29일 23:59
        self.assertEqual(at(2027, 1, 29, 15, 0), '2027-02')  # 한국 30일 0:00
        self.assertEqual(at(2027, 1, 30, 1, 23), '2027-02')  # 예약 시각
        self.assertEqual(at(2026, 12, 30, 1, 23), '2027-01')

    def test_folder(self):
        with tempfile.TemporaryDirectory() as t:
            root = Path(t) / 'season'
            for m in ('2027-01', '2027-02'):
                (Path(t) / 'event' / m).mkdir(parents=True)
            name = lambda m: getattr(v.event_folder(root, m), 'name', None)
            self.assertEqual(name('2027-01'), '2027-01')
            self.assertEqual(name('2027-02'), '2027-02')
            self.assertEqual(name('2026-12'), '2027-01')  # 미리 알리기
            self.assertIsNone(name('2027-03'))  # 지난 이벤트는 다시 걸지 않는다


    def test_repository_months(self):
        root = Path(__file__).resolve().parents[2] / 'docs/store/season'
        feb = v.verify_season('winter', root, '2027-02')
        jan = v.verify_season('winter', root, '2027-01')
        for lang in v.LOCALES:
            self.assertEqual(len(feb[lang]['phoneScreenshots']), 8)
            self.assertEqual(feb[lang]['phoneScreenshots'][:7], jan[lang]['phoneScreenshots'][:7])
            self.assertEqual(feb[lang]['phoneScreenshots'][7].parent.name, '2027-02')
        self.assertEqual(len(v.verify_season('spring', root, '2027-04')['ko']['phoneScreenshots']), 7)


if __name__ == '__main__':
    unittest.main()
