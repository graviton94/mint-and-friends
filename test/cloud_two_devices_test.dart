import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/services/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 서버 흉내: 문서 하나 + 조건부 쓰기 (Firestore 트랜잭션과 같은 규칙).
class FakeStore implements CloudStore {
  final Map<String, Map<String, dynamic>> docs = {};
  int writes = 0;

  @override
  Future<Map<String, dynamic>?> read(String id) async =>
      docs[id] == null ? null : {...docs[id]!};

  @override
  Future<ForeignWrite?> write(
    String id,
    Map<String, dynamic> doc, {
    required String? expect,
  }) async {
    final cur = docs[id];
    if (cur != null && cur['stamp'] != expect) {
      return ForeignWrite(cur['data'] as String?, cur['stamp'] as String?);
    }
    docs[id] = {...doc};
    writes++;
    return null;
  }
}

/// 두 기기에서 같은 계정을 쓸 때 (D-140): 뒤에 켜 둔 예전 기기가 새 진행을 덮어쓰지 않는다.
void main() {
  const uid = 'u1';
  late DateTime now;
  setUp(() => now = DateTime(2026, 12, 1, 10));

  Future<(SaveService, GameState)> device(FakeStore store) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final save = SaveService(prefs, store: store);
    final g = GameState(random: Random(1), clock: () => now);
    return (save, g);
  }

  Future<bool> attach(
    SaveService s,
    GameState g, {
    bool answerCloud = true,
    List<String>? asked,
  }) => s.attach(
    uid,
    g,
    askUser: (l, c) async {
      asked?.add('ask');
      return answerCloud;
    },
  );

  test('예전 기기가 아무것도 안 했으면: 조용히 새 진행을 불러온다', () async {
    final store = FakeStore();
    final (sa, a) = await device(store);
    final (sb, b) = await device(store);
    expect(await attach(sa, a), isTrue);
    expect(await attach(sb, b), isTrue); // B 도 같은 계정 (A 저장을 받음)
    // A 에서 많이 진행
    a.level = 12;
    a.currentArea = 2;
    expect(await sa.upload(a), isTrue);
    // B 는 뒤에 켜져 있다가 올리려 한다 → 덮어쓰지 않고 A 진행을 받는다
    var loaded = 0;
    sb.onCloudLoaded = () => loaded++;
    expect(await sb.upload(b), isTrue);
    expect(b.level, 12);
    expect(loaded, 1);
    final saved = GameState()..load(store.docs[uid]!['data'] as String);
    expect(saved.level, 12);
  });

  test('예전 기기에서도 진행했으면: 어느 쪽을 쓸지 묻고, 기기를 고르면 그걸 올린다', () async {
    final store = FakeStore();
    final (sa, a) = await device(store);
    final (sb, b) = await device(store);
    final askedA = <String>[];
    await attach(sa, a, asked: askedA);
    final asked = <String>[];
    await attach(sb, b, answerCloud: false, asked: asked);
    a.level = 12;
    await sa.upload(a);
    b.level = 3;
    b.currentArea = 1; // B 에서도 진행
    expect(await sb.upload(b), isTrue);
    expect(asked, ['ask']);
    expect(b.level, 3);
    final saved = GameState()..load(store.docs[uid]!['data'] as String);
    expect(saved.level, 3);
    // 이제 A 에서 더 하고 올리려 하면 A 도 물어본다 (조용히 덮어쓰지 않음)
    a.level = 13;
    expect(await sa.upload(a), isTrue);
    expect(askedA, ['ask']);
  });

  test('같은 기기에서 계속 올리면 묻지 않는다', () async {
    final store = FakeStore();
    final (sa, a) = await device(store);
    final asked = <String>[];
    await attach(sa, a, asked: asked);
    for (var i = 0; i < 5; i++) {
      a.level = 2 + i;
      expect(await sa.upload(a), isTrue);
    }
    expect(asked, isEmpty);
    expect(store.writes, greaterThanOrEqualTo(5));
  });

  group('화단을 모르는 옛 버전과 함께 쓸 때 (D-421)', () {
    /// 옛 버전이 이어받아 올린 셈: 화단이 빠지고 표가 바뀐다.
    void oldWrites(FakeStore store, {Map<String, int>? beds}) {
      final doc = store.docs[uid]!;
      final j = jsonDecode(doc['data'] as String) as Map<String, dynamic>;
      j.remove('beds');
      if (beds != null) j['beds'] = beds;
      j['stars'] = 77;
      store.docs[uid] = {...doc, 'data': jsonEncode(j), 'stamp': 'old'};
    }

    Map<String, int> cloudBeds(FakeStore store) =>
        (GameState()..load(store.docs[uid]!['data'] as String)).beds;

    /// 화단을 가꿔 올린 기기.
    Future<(SaveService, GameState)> grown(FakeStore store) async {
      final (s, g) = await device(store);
      g.level = 30;
      g.currentArea = 5;
      await attach(s, g);
      g.beds = {'1:0': 3, '2:1': 2};
      expect(await s.upload(g), isTrue);
      return (s, g);
    }

    /// 앱을 껐다 켬: 기기에 남은 것만으로 다시.
    Future<(SaveService, GameState)> reopen(FakeStore store) async {
      final s = SaveService(
        await SharedPreferences.getInstance(),
        store: store,
      );
      final g = GameState(random: Random(1), clock: () => now);
      expect(s.loadLocal(g), isTrue);
      return (s, g);
    }

    test('다시 켜면 진행은 클라우드, 화단은 남고 서버에도 되살아난다', () async {
      final store = FakeStore();
      await grown(store);
      oldWrites(store);
      final (s, g) = await reopen(store);
      final asked = <String>[];
      expect(await attach(s, g, asked: asked), isTrue);
      await s.upload(g); // 뒤에서 올리던 것이 끝나길 기다린다
      expect(asked, isEmpty);
      expect(g.stars, 77);
      expect(g.beds, {'1:0': 3, '2:1': 2});
      expect(cloudBeds(store), {'1:0': 3, '2:1': 2});
    });

    test('자리마다 높은 단계를 남긴다', () async {
      final store = FakeStore();
      await grown(store);
      oldWrites(store, beds: {'1:0': 1, '2:1': 3, '3:4': 1});
      final (s, g) = await reopen(store);
      await attach(s, g);
      expect(g.beds, {'1:0': 3, '2:1': 3, '3:4': 1});
    });

    test('켜 둔 채 올리다 만나도 (물음에서 클라우드를 골라도) 남는다', () async {
      for (final played in [false, true]) {
        final store = FakeStore();
        final (s, g) = await grown(store);
        oldWrites(store);
        if (played) g.level = 31;
        expect(await s.upload(g), isTrue);
        expect(g.stars, 77, reason: '$played');
        expect(g.beds, {'1:0': 3, '2:1': 2}, reason: '$played');
        expect(cloudBeds(store), {'1:0': 3, '2:1': 2}, reason: '$played');
      }
    });

    test('다른 계정의 저장에는 섞지 않는다', () async {
      final store = FakeStore();
      await grown(store);
      oldWrites(store);
      store.docs['u2'] = store.docs[uid]!;
      final (s, g) = await reopen(store);
      final ok = await s.attach('u2', g, askUser: (l, c) async => true);
      expect(ok, isTrue);
      expect(g.stars, 77);
      expect(g.beds, isEmpty);
    });
  });
}
