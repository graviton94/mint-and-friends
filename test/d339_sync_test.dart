import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/services/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud_two_devices_test.dart' show FakeStore;

/// 앱을 껐다 켤 때의 두 기기 저장 (D-339): 뒤처진 기기의 자동 저장 · 업데이트 쪽지가
/// 저장 시각을 '지금' 으로 바꿔도 다른 기기의 새 진행을 말없이 덮어쓰지 않는다.
void main() {
  const uid = 'u1';
  late DateTime now;
  late FakeStore store;
  setUp(() {
    now = DateTime(2026, 12, 1, 10);
    store = FakeStore();
  });

  GameState game() => GameState(random: Random(1), clock: () => now);
  int cloudLevel() =>
      (GameState()..load(store.docs[uid]!['data'] as String)).level;

  /// 기기의 저장소를 바꿔 끼우며 앱을 켠다.
  Future<(SaveService, GameState)> boot(Map<String, Object> disk) async {
    SharedPreferences.setMockInitialValues(disk);
    final prefs = await SharedPreferences.getInstance();
    final s = SaveService(prefs, store: store);
    final g = game();
    s.loadLocal(g);
    return (s, g);
  }

  Map<String, Object> disk(SaveService s, {bool old = false}) => {
    for (final k in s.prefs.getKeys())
      if (!old || k != 'save_sync') k: s.prefs.get(k)!,
  };

  Future<List<String>> attach(
    SaveService s,
    GameState g, {
    bool cloud = true,
  }) async {
    final asked = <String>[];
    final ok = await s.attach(
      uid,
      g,
      askUser: (_, _) async {
        asked.add('ask');
        return cloud;
      },
    );
    expect(ok, isTrue);
    return asked;
  }

  /// 옛 기기(Lv5) → 7일 뒤 다른 기기가 Lv20 까지. 옛 기기의 저장을 돌려준다.
  Future<Map<String, Object>> behind({bool old = false}) async {
    final (a, ga) = await boot({});
    ga.level = 5;
    await attach(a, ga);
    a.saveLocal(ga);
    final d = disk(a, old: old);
    now = now.add(const Duration(days: 7));
    final (b, gb) = await boot({});
    await attach(b, gb);
    gb.level = 20;
    await b.upload(gb);
    expect(cloudLevel(), 20);
    now = now.add(const Duration(hours: 1));
    return d;
  }

  for (final old in [true, false]) {
    final name = old ? '예전 버전 저장' : '동기화 기록 있음';
    test('뒤처진 기기에서 업데이트 쪽지가 먼저 저장돼도 새 진행을 받는다 ($name)', () async {
      final (a, g) = await boot(await behind(old: old));
      g.addUpdateMail(9999, '9.9.9');
      a.saveLocal(g); // main.dart: 연결 전에 저장
      expect(await attach(a, g), isEmpty);
      expect(g.level, 20);
      expect(cloudLevel(), 20);
    });

    test('첫 연결이 늦어 그 사이 놀았으면 묻는다 ($name)', () async {
      final (a, g) = await boot(await behind(old: old));
      now = now.add(const Duration(minutes: 10));
      a.saveLocal(g);
      expect(await attach(a, g), ['ask']);
      expect(cloudLevel(), 20);
    });
  }

  test('오프라인으로 논 뒤 다시 켜면 (다른 기기도 진행) 묻는다', () async {
    final (a0, g0) = await boot(await behind());
    now = now.add(const Duration(minutes: 30));
    a0.saveLocal(g0); // 연결 없이 30분 놀고 종료
    final (a, g) = await boot(disk(a0));
    expect(await attach(a, g, cloud: false), ['ask']);
    expect(g.level, 5);
    expect(cloudLevel(), 5); // 유저가 고른 대로
  });

  test('한 기기만 쓰면 오프라인으로 놀아도 묻지 않고 올린다', () async {
    final (a0, g0) = await boot({});
    await attach(a0, g0);
    g0.level = 4;
    now = now.add(const Duration(hours: 5));
    a0.saveLocal(g0);
    final (a, g) = await boot(disk(a0));
    expect(await attach(a, g), isEmpty);
    expect(cloudLevel(), 4);
  });

  test('쓰자마자 앱이 죽어도 내가 쓴 저장으로 알아본다', () async {
    final (a0, g0) = await boot({});
    await attach(a0, g0);
    final before = disk(a0);
    g0.level = 6;
    await a0.upload(g0);
    // 응답을 못 받고 죽음: 기록에는 pending 만 남는다
    final rec = a0.prefs.getString('save_sync')!;
    final stamp = store.docs[uid]!['stamp'];
    final d = {
      ...disk(a0),
      'save_sync': (before['save_sync']! as String).replaceFirst(
        '{',
        '{"pending":"$stamp",',
      ),
    };
    expect(rec, contains('$stamp'));
    now = now.add(const Duration(hours: 3));
    final (a, g) = await boot(d);
    g.level = 7;
    expect(await attach(a, g), isEmpty);
    expect(cloudLevel(), 7);
  });
}
