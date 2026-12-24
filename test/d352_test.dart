import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/event_pass.dart';
import 'package:mint_and_friends/game/game_state.dart';

/// D-352 콘텐츠 나누기: 친구 이야기 · 편지 · 랜드마크 모습을 몇 달에 걸쳐 열고,
/// 예전 저장이 이미 연 것은 그대로 둔다.
void main() {
  var now = DateTime(2026, 12, 24, 10);
  final log = <GameEvent>[];
  GameState make() {
    final g = GameState(random: Random(3), clock: () => now)
      ..tutorial = 99
      ..level = 90
      ..coins = 1e30;
    g.events.listen(log.add);
    return g;
  }

  setUp(() => now = DateTime(2026, 12, 24, 10));

  /// 지금까지 나온 알림을 꺼내고 비운다.
  Future<List<T>> take<T extends GameEvent>() async {
    await pumpEventQueue();
    final out = log.whereType<T>().toList();
    log.clear();
    return out;
  }

  Future<List<EpisodeEvent>> parts() => take<EpisodeEvent>();

  /// D-352 전 앱이 쓴 저장 모양: 새 칸이 없다.
  Map<String, dynamic> before(GameState g) => g.toJson()
    ..remove('letters')
    ..remove('epParts')
    ..remove('epAt')
    ..remove('landmarkSeen');

  group('친구 이야기 네 토막', () {
    test('레벨 2 · 10 · 20 · 35 에 하나씩, 한 시간에 하나', () async {
      final g = make()..stats[Stat.orders] = 20;
      final e0 = g.energy;
      await parts();
      final seen = <(int, int, bool)>[];
      for (var lv = 1; lv <= 40; lv++) {
        g.friendLevels['bori'] = lv;
        for (var i = 0; i < 5; i++) {
          g.debugEpisode('bori'); // 부탁을 아무리 많이 해도 레벨이 먼저
          for (final e in await parts()) {
            seen.add((lv, e.step, e.done));
          }
        }
        now = now.add(const Duration(hours: 2));
      }
      expect(seen, [
        (2, 0, false),
        (10, 1, false),
        (20, 2, false),
        (35, 3, true),
      ]);
      expect(g.episodesDone, {'bori'});
      expect(g.episodeParts, isEmpty);
      expect(g.energy, e0 + GameState.episodeReward.energy);
      // 다음은 두 번째 이야기 (D-360)
      expect(g.nextEpisodeLevel('bori'), GameState.episodeLevels2.first);
    });

    test('부탁 20번 전에는 시작하지 않는다', () async {
      final g = make()
        ..stats[Stat.orders] = 19
        ..friendLevels['bori'] = 40;
      await parts();
      g.debugEpisode('bori');
      expect(await parts(), isEmpty);
    });

    test('한꺼번에 올려도 한 시간에 한 토막, 방금 부탁한 친구가 먼저', () async {
      final g = make()..stats[Stat.orders] = 100;
      g.friends.addAll(['dubu', 'kwak']);
      for (final f in ['bori', 'dubu', 'kwak']) {
        g.friendLevels[f] = 40;
      }
      await parts();
      g.debugEpisode('kwak');
      g.debugEpisode('bori');
      expect((await parts()).map((e) => e.friendId), ['kwak']);
      now = now.add(GameState.episodeGap);
      // 다 끝낸 친구가 부탁해도 기다리는 친구 이야기가 이어진다
      g.episodesDone.add('kwak');
      g.debugEpisode('kwak');
      expect((await parts()).single.friendId, 'bori');
      // 시계를 되돌려 마지막이 '미래'여도 멈추지 않는다
      g.lastEpisodeAt = now.add(const Duration(days: 30));
      g.debugEpisode('dubu');
      expect((await parts()).single.friendId, 'dubu');
    });

    test('저장하고 불러와도 이어진다', () async {
      final g = make()..stats[Stat.orders] = 100;
      g.friendLevels['bori'] = 12;
      g.debugEpisode('bori');
      final h = make()..loadJson(g.toJson());
      expect(h.episodePartsOf('bori'), 1);
      expect(h.lastEpisodeAt, g.lastEpisodeAt);
      now = now.add(GameState.episodeGap);
      await parts();
      h.debugEpisode('bori');
      expect((await parts()).single.step, 1);
      expect(h.nextEpisodeLevel('bori'), 20);
    });
  });

  group('예전 저장', () {
    test('끝낸 이야기는 다시 나오지 않고, 하던 이야기는 약속대로 부탁으로 끝난다', () async {
      final g = make()..stats[Stat.orders] = 100;
      g.friends.addAll(['dubu', 'kwak']);
      for (final f in ['bori', 'dubu', 'kwak']) {
        g.friendLevels[f] = 5;
      }
      g.episodesDone.add('bori');
      g
        ..episodeFriend = 'kwak'
        ..episodeStep = 1;
      final h = make()..loadJson(before(g));
      expect(h.episodePartsOf('bori'), 4);
      expect(h.episodePartsOf('kwak'), 2);
      final e0 = h.energy;
      await parts();
      h.debugEpisode('kwak');
      h.debugEpisode('kwak');
      expect((await parts()).map((e) => (e.step, e.done)), [
        (2, false),
        (3, true),
      ]);
      expect(h.episodesDone, {'bori', 'kwak'});
      expect(h.energy, e0 + GameState.episodeReward.energy);
      now = now.add(GameState.episodeGap);
      h.debugEpisode('bori');
      h.debugEpisode('kwak');
      // 아직 안 시작한 친구(레벨 5)는 첫 토막부터
      expect((await parts()).map((e) => (e.friendId, e.step)), [('dubu', 0)]);
    });

    test('이미 받은 편지는 다시 오지 않고, 못 받은 편지만 새 레벨에', () async {
      final g = make();
      g.friends.addAll(['dubu', 'kwak', 'nabi']);
      g.friendLevels.addAll({'dubu': 4, 'kwak': 7, 'nabi': 12, 'bori': 2});
      g.pendingLetters.add('nabi:10');
      final h = make()..loadJson(before(g));
      expect(h.lettersSent, {
        'dubu:3',
        'kwak:3',
        'kwak:5',
        'nabi:3',
        'nabi:5',
        'nabi:10',
      });
      expect(h.pendingLetters, ['nabi:10']);
      h.pendingLetters.clear();
      final got = <String, int>{};
      for (final f in ['bori', 'dubu', 'kwak', 'nabi']) {
        h.deliveries[f] = 100000;
        while (h.friendLevel(f) < 40) {
          final had = h.lettersSent.length;
          expect(h.levelFriend(f), isTrue);
          if (h.lettersSent.length > had) {
            got[h.lettersSent.last] = h.friendLevel(f);
          }
        }
      }
      expect(got, {
        'bori:3': 5,
        'bori:5': 15,
        'bori:10': 30,
        'dubu:5': 15,
        'dubu:10': 30,
        'kwak:10': 30,
      });
      // 새 저장은 받은 것을 그대로 기억한다
      final k = make()..loadJson(h.toJson());
      expect(k.lettersSent, h.lettersSent);
      // 새로 시작한 사람이 레벨 4에서 저장해도 첫 편지를 받은 것으로 치지 않는다
      final n = make()..friendLevels['bori'] = 4;
      expect((make()..loadJson(n.toJson())).lettersSent, isEmpty);
    });

    test('이미 본 랜드마크 모습은 줄어들지 않고, 같은 모습을 두 번 축하하지 않는다', () async {
      final g = make()..areaBest = 3;
      g.landmarks.addAll({0: 22, 1: 35, 2: 12, 3: 60});
      final h = make()..loadJson(before(g));
      expect(h.landmarkSeen, {0: 3, 1: 4});
      expect(Landmarks.stageOf(h.landmarkLook(0)), 3);
      expect(Landmarks.stageOf(h.landmarkLook(1)), 4);
      expect(Landmarks.stageOf(h.landmarkLook(2)), 2);
      expect(Landmarks.stageOf(h.landmarkLook(3)), 4);
      Future<List<int>> looks(int area, int to) async {
        final out = <int>[];
        await parts();
        while (h.landmarkLevel(area) < to) {
          expect(h.upgradeLandmark(area), isTrue);
          for (final e in await take<LandmarkEvent>()) {
            if (e.newStage) out.add(e.level);
          }
        }
        return out;
      }

      expect(await looks(0, 55), [50]); // 셋째 모습은 이미 봤다
      expect(await looks(1, 55), isEmpty);
      expect(await looks(2, 55), [25, 50]);
      // 다시 저장해도 남고, 새로 키운 랜드마크는 새 레벨을 따른다
      final k = make()..loadJson(h.toJson());
      expect(k.landmarkSeen, {0: 3, 1: 4});
      final n = make()..landmarks[0] = 22;
      expect((make()..loadJson(n.toJson())).landmarkSeen, isEmpty);
    });
  });

  test('여행 추천: 수첩에 없는 짝이 엽서 · 인기보다 먼저', () {
    final g = make()
      ..renewCount = 2
      ..currentArea = 3
      ..areaBest = 3
      ..coins = 1e15;
    final ds = [for (final a in g.tripDests) a.id];
    expect(ds.length, greaterThan(1));
    for (final d in ds) {
      g.tripGiftIx[d] = 0; // 어디나 엽서 차례
    }
    for (final miss in ds) {
      g.tripBook
        ..clear()
        ..addAll([
          for (final d in ds)
            if (d != miss) 'bori||$d',
        ]);
      expect(g.tripRecommend('bori')?.dest, miss);
      expect(g.tripRecommend()?.dest, miss);
    }
    // 이번 주에 이미 간 곳은(옷만 바꿔 수첩에 없어도) 앞세우지 않는다
    g.tripWeekCount['bori|${ds.last}'] = 1;
    expect(g.tripRecommend('bori')?.dest, isNot(ds.last));
  });

  test('이벤트 퀘스트: 정원에 두 번 들르기', () {
    expect(EventPass.target[QuestKind.visit], 2);
  });
}
