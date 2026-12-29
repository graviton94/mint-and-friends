// D-430: 열린 마지막 정원에서 멈추고 재단장으로 이끈다. 새 정원이 열리면 거기서 이어진다.
import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/tuning.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/ui/next_way_ui.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/widgets/rich_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

GameState _game() =>
    GameState(random: Random(1), clock: () => DateTime(2027, 1, 5, 12))
      ..level = 60
      ..startedAt = DateTime(2026);

/// [area] 를 다 꾸몄다.
void _finish(GameState g, int area) {
  g.currentArea = area;
  g.areaBest = max(g.areaBest, area);
  Garden.visited = Garden.sequence(g.areaTop).take(g.areaTop + 1).toList();
  g.placed = {for (var i = 0; i < Garden.slotsPerArea; i++) i};
  g.landmarks[area] = 1;
}

void main() {
  final readyBefore = Garden.ready;
  setUp(() {
    Garden.ready = (_) => true;
    Tuning.orchardOpen = true;
    Tuning.forestOpen = false;
    Garden.visited = [];
  });
  tearDown(() {
    Garden.ready = readyBefore;
    Tuning.orchardOpen = false;
    Tuning.forestOpen = false;
    Garden.visited = [];
  });

  test('열린 마지막 정원을 다 꾸미면 별이 있어도 길을 놓지 못한다', () {
    final g = _game()..stars = 1 << 30;
    _finish(g, 5);
    expect(g.nextArea, 6);
    expect(g.atRoadEnd, isFalse);
    expect(g.canBuildPath, isTrue);
    _finish(g, 6);
    expect(g.nextArea, isNull);
    expect(g.atRoadEnd, isTrue);
    expect(g.canBuildPath, isFalse);
    expect(g.buildPath(), isFalse);
    expect(g.currentArea, 6);
    expect(g.starGoal!.kind, GoalKind.way);
  });

  test('새 정원이 열리면 그 자리에서 길부터 이어지고 다시 알린다', () {
    final g = _game()..stars = 1 << 30;
    _finish(g, 6);
    final end = g.starGoal!.key;
    Tuning.forestOpen = true;
    expect(g.nextArea, 7);
    expect(g.canBuildPath, isTrue);
    expect(g.starGoal!.key, isNot(end));
    expect(g.buildPath(), isTrue);
    expect(Garden.areaAt(g.currentArea).id, 'mushroom_forest');
    expect(Garden.areaAt(g.currentArea).round, 1);
    // 저장하고 다시 불러와도 같다
    final h = _game()..loadJson(g.toJson());
    expect(Garden.areaAt(h.currentArea).id, 'mushroom_forest');
  });

  test('재단장 조건은 열린 정원 수를 넘지 않는다', () {
    final g = _game()
      ..renewCount = 6
      ..priceRuns = 1;
    expect(Renewal.needArea(6), 8);
    expect(g.renewNeedArea, 7);
    g.upgrades[UpgradeType.basketTier] = Renewal.needBasketTier;
    g.lifetimeCoins = 1e30;
    _finish(g, 6);
    expect(g.gardensDone, 7);
    expect(g.canRenew, isTrue);
    expect(g.renewRecommended, isTrue, reason: '갈 곳이 재단장뿐');
    Tuning.forestOpen = true;
    expect(g.canRenew, isFalse, reason: '이제 여덟 번째 정원이 있다');
  });

  test('옛 정원을 한 번 더 지난 저장: 새 정원 별값이 밀리지 않고, 다음 회차에는 건너뛴다', () {
    // 과수원까지 가고 앞마당을 한 번 더 꾸미던 저장
    final g = _game()..renewCount = 5;
    g.currentArea = g.areaBest = 7;
    Garden.visited = Garden.sequence(7).take(8).toList();
    expect(Garden.visited.last, 'yard');
    final want = Garden.areaStars(6) * 1.7;
    Tuning.forestOpen = true;
    _finish(g, 7);
    expect(g.nextArea, 8);
    expect(Garden.areaAt(8).id, 'mushroom_forest');
    expect(Garden.areaStars(8), closeTo(want, 2));
    expect(g.gardensDone, 7, reason: '같은 정원은 한 번만 센다');
    g.stars = 1 << 30;
    expect(g.buildPath(), isTrue);
    expect(g.currentArea, 8);
    // 다음 회차: 과수원 다음은 두 번째 앞마당이 아니라 버섯 숲
    _finish(g, 6);
    expect(g.nextArea, 8);
    expect(g.buildPath(), isTrue);
    expect(Garden.areaAt(g.currentArea).id, 'mushroom_forest');
  });

  test('겹친 정원이 없는 저장의 별값은 그대로', () {
    expect(
      [
        for (var a = 0; a < 7; a++)
          (Garden.areaStars(a) / Tuning.areaStarScale).round(),
      ],
      [24, 160, 480, 1000, 2200, 7000, 12800],
    );
  });

  for (final lang in ['ko', 'en', 'ja', 'es', 'id', 'vi', 'de', 'tr']) {
    for (final can in [true, false]) {
      testWidgets('여기까지 창: 글이 잘리지 않는다 ($lang, 재단장 $can)', (t) async {
        SharedPreferences.setMockInitialValues({'lang': 'ko'});
        await t.runAsync(() async {
          await L10n.instance.init();
          await L10n.instance.setLanguage(lang);
          await Art.init();
          for (final (family, file) in [
            ('Jua', 'assets/fonts/Jua.ttf'),
            ('MochiyPop', 'assets/fonts/MochiyPopOne-ja.ttf'),
            ('NunitoVi', 'assets/fonts/Nunito-Vietnamese.ttf'),
          ]) {
            await (FontLoader(family)..addFont(rootBundle.load(file))).load();
          }
        });
        final g = _game()..renewCount = 5;
        g.upgrades[UpgradeType.basketTier] = Renewal.needBasketTier;
        if (can) g.lifetimeCoins = 4.6e12;
        _finish(g, Garden.live.length - 1);
        t.view.physicalSize = const Size(1080, 2400);
        t.view.devicePixelRatio = 3;
        addTearDown(t.view.reset);
        late BuildContext ctx;
        await t.pumpWidget(
          MaterialApp(
            theme: buildTheme(),
            home: Builder(
              builder: (c) {
                ctx = c;
                return const Scaffold();
              },
            ),
          ),
        );
        bool? got;
        showRoadEnd(ctx, g).then((v) => got = v);
        await t.pump();
        await t.pump(const Duration(seconds: 1));
        final texts = t.renderObjectList<RenderParagraph>(
          find.descendant(
            of: find.byType(RichDialog),
            matching: find.byType(RichText),
          ),
        );
        expect(texts, isNotEmpty);
        for (final p in texts) {
          expect(p.didExceedMaxLines, isFalse, reason: p.text.toPlainText());
        }
        await t.tap(find.byType(FilledButton).last);
        await t.pump(const Duration(seconds: 1));
        expect(got, isTrue);
      });
    }
  }
}
