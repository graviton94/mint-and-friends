"""서버 함수 테스트 (D-324): 결제 판정 · 계정 삭제가 백업과 문의 글까지 지우는지 · 신고한 사람에게는 선물이
안 가는지. 네트워크 없이 돈다."""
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

    def document(self, name='new'):
        return FakeDoc(self.db, f'{self.path}/{name}')

    def list_documents(self, page_size=None):
        n = self.path.count('/') + 1
        return [FakeDoc(self.db, p) for p in list(self.db.docs)
                if p.startswith(self.path + '/') and p.count('/') == n]

    def where(self, filter):  # noqa: A002 (라이브러리와 같은 이름)
        return FakeQuery(self, filter)


class FakeQuery:
    """field == value 하나 · limit."""

    def __init__(self, col, f, n=None):
        assert f.op_string == '==', f.op_string
        self.col, self.f, self.n = col, f, n

    def limit(self, n):
        return FakeQuery(self.col, self.f, n)

    def stream(self):
        hits = [d for d in self.col.list_documents()
                if self.col.db.docs[d.path].get(self.f.field_path) == self.f.value]
        for d in hits[:self.n]:
            yield mock.Mock(reference=d)


class FakeDoc:
    def __init__(self, db, path):
        self.db, self.path = db, path

    def collection(self, name):
        return FakeCol(self.db, f'{self.path}/{name}')

    def get(self, transaction=None):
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
            # 보낸 글: 새 이름(uid_날_번호) · 예전 앱의 임의 이름. 남의 글은 그대로
            'feedback/a_20811_0': {'from': 'a', 'text': 'hi'}, 'feedback/Zz01234567890123456x': {'from': 'a'},
            'feedback/b_20811_0': {'from': 'b', 'text': 'a'},
            **{f'feedback/old{i:017d}': {'from': 'a'} for i in range(430)},
        })
        with mock.patch.object(main.firestore, 'client', return_value=db), \
                mock.patch.object(main.auth, 'delete_user') as gone:
            r = inspect.unwrap(main.deleteAccount)(mock.Mock(auth=mock.Mock(uid='a')))
        self.assertEqual(r, {'ok': True})
        gone.assert_called_once_with('a')
        self.assertEqual(set(db.docs), {'users/b', 'users/b/backups/renew1', 'purchases/GPA.1',
                                        'feedback/b_20811_0'})

    def test_feedback_failure_keeps_the_account(self):
        """문의 글을 못 지우면 계정도 남겨 두고 오류를 돌려준다 (다시 누르면 이어서 지운다)."""
        db = FakeDb({'users/a': {}, 'feedback/a_20811_0': {'from': 'a'}})
        with mock.patch.object(main.firestore, 'client', return_value=db), \
                mock.patch.object(main, '_delete_feedback', side_effect=RuntimeError('x')), \
                mock.patch.object(main.auth, 'delete_user') as gone:
            with self.assertRaises(RuntimeError):
                inspect.unwrap(main.deleteAccount)(mock.Mock(auth=mock.Mock(uid='a')))
        gone.assert_not_called()
        self.assertIn('users/a', db.docs)


class FakeTxn:
    """쓰기만 모은다."""

    def __init__(self):
        self.sets = []

    def set(self, ref, data, merge=False):
        self.sets.append(ref.path)


class SendGift(unittest.TestCase):
    DAY = '2026-12-24'

    def send(self, docs):
        txn = FakeTxn()
        main._gift_txn.to_wrap(txn, FakeDb(docs), 'a', 'b', self.DAY, self.DAY, 'A')
        return txn.sets

    def test_friend_gets_a_gift(self):
        wrote = self.send({'users/a/friends/b': {}})
        self.assertIn('inbox/b/items/new', wrote)
        self.assertIn(f'giftCounts/a_{self.DAY}', wrote)

    def test_reported_sender_is_refused(self):
        """규칙의 reports/{신고자}_{대상}: 받는 b 가 보내는 a 를 신고했다."""
        with self.assertRaises(main.https_fn.HttpsError) as e:
            self.send({'users/a/friends/b': {}, 'reports/b_a': {'from': 'b', 'target': 'a'}})
        # 앱은 '이 친구는 오늘 선물을 많이 받았어요'로 보여 준다: 신고했다는 말이 새지 않는다
        self.assertEqual(e.exception.code, main.https_fn.FunctionsErrorCode.RESOURCE_EXHAUSTED)
        self.assertEqual(e.exception.details, {'reason': 'receiver'})
        self.assertNotIn('report', e.exception.message)

    def test_other_reports_do_not_matter(self):
        """내가 신고한 사람에게 보내기 · 남이 남을 신고한 것은 상관없다."""
        self.assertIn('inbox/b/items/new', self.send({
            'users/a/friends/b': {}, 'reports/a_b': {'from': 'a', 'target': 'b'},
            'reports/c_a': {'from': 'c', 'target': 'a'}, 'reports/b_c': {'from': 'b', 'target': 'c'},
        }))

    def test_not_a_friend_first(self):
        with self.assertRaises(main.https_fn.HttpsError) as e:
            self.send({'reports/b_a': {'from': 'b', 'target': 'a'}})
        self.assertEqual(e.exception.code, main.https_fn.FunctionsErrorCode.FAILED_PRECONDITION)


if __name__ == '__main__':
    unittest.main()
