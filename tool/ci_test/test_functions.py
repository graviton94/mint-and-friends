"""서버 함수 테스트 (D-324): 결제 판정 · 계정 삭제가 백업까지 지우는지. 네트워크 없이 돈다."""
import inspect
import pathlib
import sys
import unittest
from unittest import mock

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[2] / 'functions'))
with mock.patch('firebase_admin.initialize_app'):
    import main


class Judge(unittest.TestCase):
    def test_real_purchase(self):
        self.assertEqual(main.judge_purchase(200, {'purchaseState': 0, 'consumptionState': 0}), 'ok')
        self.assertEqual(main.judge_purchase(200, {}), 'ok')

    def test_fake_cancelled_or_used(self):
        for st in (400, 404, 410):
            self.assertEqual(main.judge_purchase(st, {}), 'invalid')
        self.assertEqual(main.judge_purchase(200, {'purchaseState': 1}), 'invalid')
        self.assertEqual(main.judge_purchase(200, {'purchaseState': 0, 'consumptionState': 1}), 'invalid')

    def test_cannot_tell(self):
        for st in (401, 403, 429, 500, 503):
            self.assertEqual(main.judge_purchase(st, {}), 'unknown')
        self.assertEqual(main.judge_purchase(200, {'purchaseState': 2}), 'unknown')


class FakeDb:
    """경로 → 문서. 하위 컬렉션은 부모를 지워도 남는다 (Firestore 와 같게)."""

    def __init__(self, docs):
        self.docs = dict(docs)

    def collection(self, name):
        return FakeCol(self, name)


class FakeCol:
    def __init__(self, db, path):
        self.db, self.path = db, path

    def document(self, name):
        return FakeDoc(self.db, f'{self.path}/{name}')

    def list_documents(self, page_size=None):
        n = self.path.count('/') + 1
        return [FakeDoc(self.db, p) for p in list(self.db.docs)
                if p.startswith(self.path + '/') and p.count('/') == n]


class FakeDoc:
    def __init__(self, db, path):
        self.db, self.path = db, path

    def collection(self, name):
        return FakeCol(self.db, f'{self.path}/{name}')

    def get(self):
        d = self.db.docs.get(self.path)
        return mock.Mock(exists=d is not None, to_dict=lambda: d)

    def delete(self):
        self.db.docs.pop(self.path, None)


class DeleteAccount(unittest.TestCase):
    def test_removes_backups_and_keeps_others(self):
        db = FakeDb({
            'users/a': {}, 'users/a/backups/renew1': {}, 'users/a/backups/renew2': {},
            'users/a/friends/b': {}, 'profiles/a': {'code': 'ABCD2345'}, 'codes/ABCD2345': {'uid': 'a'},
            'inbox/a': {}, 'inbox/a/items/1': {},
            'users/b': {}, 'users/b/backups/renew1': {}, 'purchases/GPA.1': {'uid': 'a'},
        })
        with mock.patch.object(main.firestore, 'client', return_value=db), \
                mock.patch.object(main.auth, 'delete_user') as gone:
            r = inspect.unwrap(main.deleteAccount)(mock.Mock(auth=mock.Mock(uid='a')))
        self.assertEqual(r, {'ok': True})
        gone.assert_called_once_with('a')
        self.assertEqual(set(db.docs), {'users/b', 'users/b/backups/renew1', 'purchases/GPA.1'})


if __name__ == '__main__':
    unittest.main()
