import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/event_garden.dart';
import 'package:mint_and_friends/game/field_theme.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/trips.dart';

void main() {
  late DateTime now;
  GameState make() => GameState(random: Random(5), clock: () => now);
  setUp(() {
    now = DateTime(2026, 12, 30, 12); // 수요일
    Season.debug = 'winter';
  });
  tearDown(() => Season.debug = null);

  /// 네 정원을 꾸미고 첫 재단장을 막 한 유저.
  GameState graduated() => make()
    ..areaBest = 4
    ..currentArea = 0
    ..renewCount = 2;

  /// 이번 주 주제에 어울리는 장식을 [n]개까지 놓는다 (안 어울리는 것은 치운다).
  void put(GameState g, int n) {
    final t = g.fieldTheme!;
    while (g.field.isNotEmpty) {
      g.fieldRemove(0);
    }
    for (final o in g.fieldCatalog.where((o) => t.fits(o.def.id)).take(n)) {
      expect(g.fieldAdd(o), isTrue);
    }
  }

  test('졸업 정원 · 주제는 첫 재단장 뒤에만 열린다', () {
    final g = make()
      ..areaBest = 4
      ..currentArea = 4;
    expect(g.fieldOpen, isFalse);
    expect(g.fieldTheme, isNull);
    expect(g.claimFieldTheme(), isNull);
    g.renewCount = 2;
    expect(g.fieldOpen, isTrue);
    expect(g.fieldTheme, isNotNull);
  });

  test('주제 열두 가지: 장식 id 가 모두 있고, 첫 네 정원 장식만으로 넉넉히 완성된다', () {
    expect(FieldThemes.all.length, 12);
    expect(FieldThemes.all.map((t) => t.id).toSet().length, 12);
    final known = {
      for (final a in Garden.areas)
        for (final d in a.decor) d.id,
      for (final e in EventGardens.all)
        for (final d in e.area.decor) d.id,
    };
    final first = {
      for (var a = 0; a < 4; a++)
        for (final d in Garden.areas[a].decor) d.id,
    };
    for (final t in FieldThemes.all) {
      expect(t.pieces.difference(known), isEmpty, reason: '${t.id}: 없는 장식');
      // 카드 그림도 누구나 본 첫 네 정원 것으로 (아직 안 연 정원을 미리 보여 주지 않는다)
      final art = {t.hero, ...t.mates};
      expect(t.pieces.containsAll(art), isTrue, reason: t.id);
      expect(first.containsAll(art), isTrue, reason: t.id);
      expect(
        Garden.areas.take(4).any((a) => a.id == t.bg),
        isTrue,
        reason: t.id,
      );
      expect(
        t.pieces.intersection(first).length,
        greaterThanOrEqualTo(FieldThemes.need + 2),
        reason: '${t.id}: 고를 여지가 없다',
      );
    }
    // 지난주에 놓은 다섯 개가 그대로 이번 주 완성이 되지 않게 (이웃한 주제는 조금만 겹친다)
    for (var i = 0; i < 12; i++) {
      final a = FieldThemes.all[i], b = FieldThemes.all[(i + 1) % 12];
      expect(
        a.pieces.intersection(b.pieces).intersection(first).length,
        lessThan(FieldThemes.need),
        reason: '${a.id} → ${b.id}',
      );
    }
  });

  test('월요일마다 다음 주제로, 한 주 안에서는 그대로', () {
    final g = graduated();
    final ids = <String>[];
    now = DateTime(2026, 12, 28); // 월요일 0시
    for (var w = 0; w < 13; w++) {
      final id = g.fieldTheme!.id;
      ids.add(id);
      now = now.add(const Duration(days: 6, hours: 23, minutes: 59));
      expect(g.fieldTheme!.id, id); // 일요일 밤까지
      now = now.add(const Duration(minutes: 1));
    }
    expect(ids.toSet().length, 12);
    expect(ids.last, ids.first); // 열세 번째 주에 다시 첫 주제
  });

  test('어울리는 장식 다섯 개를 놓으면 선물, 한 주에 한 번', () {
    final g = graduated();
    put(g, FieldThemes.need - 1);
    expect(g.fieldThemeReady, isFalse);
    expect(g.claimFieldTheme(), isNull);
    put(g, FieldThemes.need);
    expect(g.fieldThemeReady, isTrue);
    final e = g.energy, gems = g.gems;
    expect(g.claimFieldTheme()!.energy, FieldThemes.reward.energy);
    expect(g.energy, e + FieldThemes.reward.energy);
    expect(g.gems, gems); // 다이아는 주지 않는다
    // 다시 놓아도 · 저장을 다시 열어도 이번 주에는 더 없다
    put(g, FieldThemes.need);
    expect(g.fieldThemeReady, isFalse);
    expect(g.claimFieldTheme(), isNull);
    final h = make()..loadJson(g.toJson());
    expect(h.fieldThemeClaimed, isTrue);
    expect(h.fieldThemesDone, 1);
    // 다음 주에는 새 주제로 다시, 한 주를 빼먹어도 잃는 것이 없다
    now = now.add(const Duration(days: 14));
    expect(g.fieldThemeClaimed, isFalse);
    put(g, FieldThemes.need);
    expect(g.claimFieldTheme(), isNotNull);
    expect(g.fieldThemesDone, 2);
  });

  test('새 주제의 빨간 점: 보러 가면 꺼지고, 다음 월요일에 한 번 다시', () {
    final before = make()..areaBest = 4;
    expect(before.fieldThemeNew, isFalse); // 정원이 열리기 전에는 없다
    final g = graduated();
    expect(g.fieldThemeNew, isTrue);
    g.seeFieldTheme();
    expect(g.fieldThemeNew, isFalse);
    final h = make()..loadJson(g.toJson());
    expect(h.fieldThemeNew, isFalse);
    now = now.add(const Duration(days: 7));
    expect(h.fieldThemeNew, isTrue);
    // 보러 가지 않고 완성해도 꺼진다
    put(h, FieldThemes.need);
    expect(h.claimFieldTheme(), isNotNull);
    expect(h.fieldThemeNew, isFalse);
  });

  test('시계를 뒤로 돌려도 다시 받지 못하고, 앞서간 시계를 고치면 다음 주부터 다시', () {
    final g = graduated();
    put(g, FieldThemes.need);
    expect(g.claimFieldTheme(), isNotNull);
    // 이틀 뒤로: 게임 시각은 그대로
    now = now.subtract(const Duration(days: 2));
    expect(g.fieldThemeReady, isFalse);
    // 석 달 앞서간 시계로 받고, 제 날짜로 고쳤다
    final real = now.add(const Duration(days: 7));
    now = now.add(const Duration(days: 90));
    put(g, FieldThemes.need);
    expect(g.claimFieldTheme(), isNotNull);
    now = real;
    expect(g.now, real);
    put(g, FieldThemes.need);
    expect(g.fieldThemeReady, isFalse); // 이번 주는 받은 것으로
    expect(g.fieldThemeWeek, Trips.weekOf(real));
    now = real.add(const Duration(days: 7));
    put(g, FieldThemes.need);
    expect(g.claimFieldTheme(), isNotNull); // 석 달을 기다리지 않는다
  });

  test('장식이 적은 유저: 못 할 주제는 나오지 않고 두 주 연속 같지도 않다', () {
    for (final best in [1, 2, 3]) {
      final g = graduated()..areaBest = best; // 별빛 언덕을 덜 꾸미고 재단장
      String? last;
      for (var w = 0; w < 14; w++) {
        final t = g.fieldTheme;
        if (t != null) {
          expect(
            g.fieldCatalog.where((o) => t.fits(o.def.id)).length,
            greaterThanOrEqualTo(FieldThemes.need),
            reason: '$best ${t.id}',
          );
        }
        if (best == 3) {
          expect(t, isNotNull);
          expect(t!.id, isNot(last));
        }
        last = t?.id;
        now = now.add(const Duration(days: 7));
      }
    }
  });

  test('주 중간에 새 장식을 열어도 이번 주 주제는 바뀌지 않는다', () {
    // 네 번째 정원을 덜 꾸미고 재단장: 별빛 언덕 장식이 드는 주제는 아직 못 한다
    final g = graduated()..areaBest = 3;
    now = DateTime(2026, 12, 28, 12); // 차례는 '밤' 주제
    final id = g.fieldTheme!.id;
    expect(id, isNot(FieldThemes.all.first.id));
    put(g, 3);
    g.areaBest = 4; // 목요일에 별빛 언덕을 다 꾸몄다
    now = now.add(const Duration(days: 3));
    expect(g.fieldTheme!.id, id);
    expect(g.fieldThemePieces(g.fieldTheme!).length, 3);
    // 앱을 다시 켜도 그대로, 다음 주에는 차례대로
    final h = make()..loadJson(g.toJson());
    expect(h.fieldTheme!.id, id);
    now = now.add(const Duration(days: 7));
    expect(h.fieldTheme!.id, FieldThemes.all[1].id);
  });

  test('예전 저장은 그대로: 주제를 완성한 적이 없으면 저장에 새 칸이 없다', () {
    final g = graduated();
    g.fieldAdd(g.fieldCatalog.first);
    final j = g.toJson();
    expect(j.containsKey('fTheme'), isFalse);
    expect(j.containsKey('fPick'), isFalse);
    final h = make()..loadJson(j);
    expect(h.field.length, 1);
    expect(h.fieldThemesDone, 0);
    expect(h.fieldThemeClaimed, isFalse);
  });
}
