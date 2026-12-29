// D-433 ~ D-438 (1.4.0): 여는 날 · 이벤트 값 · 씨앗 정리 · 도우미 · 배경 효과 · 모두의 꽃 · 엔딩.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/event_pass.dart';
import 'package:mint_and_friends/game/finale.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/photo_cards.dart';
import 'package:mint_and_friends/game/tuning.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mint_and_friends/ui/finale_ui.dart';
import 'package:mint_and_friends/ui/story_talk.dart';

var _now = DateTime(2027, 1, 5, 12);
GameState _game() => GameState(random: Random(1), clock: () => _now)
  ..level = 60
  ..startedAt = DateTime(2026, 1, 1);

void _open(int n) {
  Tuning.orchardOpen = n > 6;
  Tuning.forestOpen = n > 7;
  Tuning.cloudOpen = n > 8;
  Tuning.bambooOpen = n > 9;
  Tuning.candyOpen = n > 10;
  Tuning.springOpen = n > 11;
}

void _finish(GameState g, int area) {
  g.currentArea = area;
  g.areaBest = max(g.areaBest, area);
  Garden.visited = Garden.sequence(g.areaTop).take(g.areaTop + 1).toList();
  g.placed = {for (var i = 0; i < Garden.slotsPerArea; i++) i};
  for (var a = 0; a <= area; a++) {
    g.landmarks[a] = 1;
  }
}

/// [span] 일에 걸쳐 [n] 일 놀며 하루 [s] 개씩 번 사람.
GameState _earner(int n, int span, int s) {
  final g = _game();
  for (var i = 0; i < n; i++) {
    final d = _now.subtract(
      Duration(days: span - (n == 1 ? 0 : (span - 1) * i ~/ (n - 1))),
    );
    g.starDays['${d.year}-${d.month}-${d.day}'] = s;
  }
  return g;
}

void main() {
  final ready = Garden.ready;
  setUp(() {
    Garden.ready = (_) => true;
    _now = DateTime(2027, 1, 5, 12);
    Garden.visited = [];
    _open(7);
  });
  tearDown(() {
    Garden.ready = ready;
    Garden.visited = [];
    _open(0);
  });

  group('여는 날', () {
    test('달력 날짜까지 며칠인지 알려 준다. 날이 지나도 안 열렸으면 날 수는 모른다', () {
      final g = _game();
      _finish(g, 6);
      expect(g.waitingArea!.area.id, 'mushroom_forest');
      expect(g.waitingArea!.days, 10);
      _now = DateTime(2027, 1, 14, 23, 50);
      expect(g.waitingArea!.days, 1);
      _now = DateTime(2027, 1, 15, 0, 5);
      expect(g.waitingArea!.days, isNull);
      Tuning.areaDays['mushroom_forest'] = 20270120;
      addTearDown(() => Tuning.areaDays.addAll(Tuning.areaDaysDefault));
      expect(g.waitingArea!.days, 5);
      Tuning.areaDays['mushroom_forest'] = 0;
      expect(g.waitingArea!.days, isNull);
    });

    test('막 시작한 사람은 열린 정원이라도 시작한 날부터의 날 수를 채워야 한다', () {
      _open(12);
      final g = _game()
        ..startedAt = DateTime(2026, 12, 26)
        ..stars = 1 << 30;
      _finish(g, 6);
      expect(g.ageDays, 10);
      expect(g.nextArea, isNull);
      expect(g.atRoadEnd, isTrue);
      expect(g.buildPath(), isFalse);
      expect(g.waitingArea!.days, 20);
      // 재단장 조건도 아직 못 가는 정원까지 바라지 않는다
      g.renewCount = 12;
      expect(g.renewNeedArea, 7);
      _now = DateTime(2027, 1, 25, 0, 1);
      expect(g.nextArea, 7);
      expect(g.waitingArea, isNull);
      expect(g.buildPath(), isTrue);
    });

    test('한 번 들어간 정원은 날 수로 막지 않는다', () {
      _open(12);
      final g = _game()..startedAt = _now;
      _finish(g, 8);
      g.currentArea = 6;
      expect(g.nextArea, 7);
    });

    test('여는 날 수는 정원 순서대로 늘고, 기본 날짜도 순서대로다', () {
      final need = AreaCalendar.needDays.values.toList();
      expect(need, [...need]..sort());
      final days = Tuning.areaDaysDefault.values.toList();
      expect(days, [...days]..sort());
      expect(Tuning.areaDaysDefault.keys, AreaCalendar.needDays.keys);
    });

    test('시작한 날은 저장된다. 없는 예전 저장은 논 날 수로 어림한다', () {
      final g = _game();
      final h = _game()..loadJson(g.toJson());
      expect(h.startedAt, DateTime(2026, 1, 1));
      final j =
          (jsonDecode(jsonEncode(g.toJson())) as Map).cast<String, dynamic>()
            ..remove('born');
      j['stats'] = {'daysPlayed': 41};
      final old = _game()..loadJson(j);
      expect(old.ageDays, 40);
      expect(old.toJson()['born'], isNotNull);
    });

    test('기다리는 창의 날짜는 8개 언어로 요일까지', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      await L10n.instance.init();
      for (final l in L10n.supported.keys) {
        await L10n.instance.setLanguage(l);
        final s = fmtDay(DateTime(2027, 1, 15));
        expect(s, contains('15'), reason: l);
        expect(s, isNot(contains('|')), reason: l);
        expect(s, isNot(contains('{')), reason: l);
      }
    });
  });

  group('이벤트 정원 값', () {
    int cost(GameState g) {
      final e = EventPass.byId('onsen')!;
      g.eventCostBase.clear();
      return g.eventDecorCost(e.id);
    }

    test('주말에만 오는 사람은 매일 오는 사람보다 싸다', () {
      _now = DateTime(2027, 1, 20, 12);
      final daily = _earner(7, 7, 400), weekend = _earner(3, 9, 400);
      expect(cost(weekend), lessThan(cost(daily) * .5));
    });

    test('새 정원이 남아 있는 동안은 회차가 올라도 하루 수입보다 많이 받지 않는다', () {
      _now = DateTime(2027, 1, 20, 12);
      final a = _earner(7, 7, 400)..renewCount = 2;
      final b = _earner(7, 7, 400)..renewCount = 12;
      final c = _earner(7, 7, 400)
        ..renewCount = 12
        ..bloom = Bloom.waters;
      expect(cost(b), lessThanOrEqualTo((cost(a) * 2.05).round()));
      expect(cost(c), greaterThan(cost(b)));
    });
  });

  group('씨앗 강화 정리', () {
    test('없앤 강화와 끝을 넘긴 단계의 씨앗을 돌려준다', () {
      final j = (jsonDecode(jsonEncode(_game().toJson())) as Map)
          .cast<String, dynamic>();
      j['seeds'] = 100;
      j['perks'] = {
        'autoMemory': 1,
        'learning': 22,
        'orderBook': 11,
        'starWish': 5,
        'incomeUp': 3,
      };
      final g = _game()..loadJson(j);
      final learn = Renewal.of(SeedPerk.learning);
      final book = Renewal.of(SeedPerk.orderBook);
      expect(
        g.seeds,
        100 + 12 + learn.costAt(20) + learn.costAt(21) + book.costAt(10),
      );
      expect(g.perkLv(SeedPerk.learning), 20);
      expect(g.perkLv(SeedPerk.orderBook), 10);
      expect(g.perkLv(SeedPerk.starWish), 5);
      expect(g.perkMaxed(SeedPerk.learning), isTrue);
      // 다시 불러와도 두 번 돌려주지 않는다
      final h = _game()..loadJson(g.toJson());
      expect(h.seeds, g.seeds);
    });

    test('사과 상자 미리 열기는 바구니 미리 열기 2단계로', () {
      final j = (jsonDecode(jsonEncode(_game().toJson())) as Map)
          .cast<String, dynamic>();
      j['perks'] = {'basketPreopen': 1, 'appleMemory': 1};
      final g = _game()..loadJson(j);
      expect(g.perkLv(SeedPerk.basketPreopen), 2);
      expect(Renewal.of(SeedPerk.basketPreopen).costs, [120, 600]);
    });
  });

  group('강화 도우미', () {
    test('지난 회차에 올린 단계까지 한 번에, 코인은 손으로 살 때와 같이', () {
      GameState make() => _game()
        ..coins = 1e9
        ..upgradeBest.addAll({
          UpgradeType.flowerPower: 12,
          UpgradeType.income: 9,
        });
      final g = make()..seedPerks[SeedPerk.autoBuy] = 1;
      g.tick(3.1);
      expect(g.lv(UpgradeType.flowerPower), 12);
      expect(g.lv(UpgradeType.income), 9);
      final h = make();
      for (final (t, n) in [
        (UpgradeType.flowerPower, 12),
        (UpgradeType.income, 9),
      ]) {
        while (h.lv(t) < n) {
          h.buyUpgrade(t);
        }
      }
      h.tick(3.1);
      expect(g.coins, closeTo(h.coins, 1));
      final p = g.helperProgress;
      expect(p.now, p.best);
      // 다 따라잡았으면 가장 싼 것(바구니 한 칸)부터 하나씩
      final next = g.upgradeCost(UpgradeType.basketTier), had = g.coins;
      g.tick(3.1);
      expect(had - g.coins, closeTo(next, 1));
    });

    test('친구도 챙기기를 심으면 싼 친구 레벨도 올린다', () {
      GameState make() => _game()
        ..coins = 1e6
        ..friends.add('bori')
        ..seedPerks[SeedPerk.autoBuy] = 1
        ..stats[Stat.orders] = 1000;
      final g = make();
      g.deliveries['bori'] = 1000;
      for (var i = 0; i < 400; i++) {
        g.tick(3.1);
      }
      expect(g.friendLevel('bori'), 0);
      final h = make()..seedPerks[SeedPerk.helperFriends] = 1;
      h.deliveries['bori'] = 1000;
      for (var i = 0; i < 400; i++) {
        h.tick(3.1);
      }
      expect(h.friendLevel('bori'), greaterThan(0));
    });
  });

  group('배경 효과', () {
    test('다 꾸민 정원에서만 별로 사고, 재단장해도 남고, 껐다 켤 수 있다', () {
      final g = _game()..stars = 100000;
      _finish(g, 2);
      g.landmarks.remove(2);
      expect(g.stageFxOpen(1), isTrue);
      expect(g.stageFxOpen(2), isFalse);
      expect(g.stageFxOpen(3), isFalse);
      final was = g.stars;
      expect(g.buyStageFx(1), isTrue);
      expect(was - g.stars, StageFx.price(1));
      expect(g.buyStageFx(1), isFalse);
      g.toggleStageFx(1);
      expect(g.stageFxOn(1), isFalse);
      final h = _game()..loadJson(g.toJson());
      expect(h.ownsStageFx(1), isTrue);
      expect(h.stageFxOn(1), isFalse);
      h.toggleStageFx(1);
      expect(h.stageFxOn(1), isTrue);
      h
        ..level = 60
        ..upgrades[UpgradeType.basketTier] = 30
        ..lifetimeCoins = 1e15;
      h.renew();
      expect(h.ownsStageFx(1), isTrue);
    });

    test('별이 모자라면 못 산다', () {
      final g = _game()..stars = StageFx.price(1) - 1;
      _finish(g, 1);
      expect(g.buyStageFx(1), isFalse);
      expect(g.stars, StageFx.price(1) - 1);
    });

    test('값은 그 정원 별의 절반', () {
      expect(
        [for (var a = 0; a < 12; a++) StageFx.price(a)],
        [for (var a = 0; a < 12; a++) (Garden.areaStars(a) / 2).round()],
      );
    });
  });

  group('모두의 꽃과 엔딩', () {
    GameState last() {
      _open(12);
      final g = _game()..stars = 0;
      _finish(g, 11);
      return g;
    }

    test('마지막 정원을 다 꾸며야 열린다', () {
      final g = last();
      expect(g.bloomHere, isTrue);
      g.landmarks.remove(11);
      expect(g.bloomOpen, isFalse);
      g.landmarks[11] = 1;
      g.currentArea = 10;
      expect(g.bloomHere, isFalse);
    });

    test('열두 번 물을 주면 엔딩, 6번째 황금 · 엔딩 뒤 무지개 카드', () {
      final g = last();
      expect(g.waterBloom(), isFalse);
      g.stars = Bloom.price * 12;
      for (var i = 1; i <= 12; i++) {
        expect(g.endingDue, isFalse);
        expect(g.waterBloom(), isTrue);
        expect(g.bloom, i);
        expect(g.cards.containsKey(Bloom.goldCard.key), i >= 6);
      }
      expect(g.stars, 0);
      expect(g.endingDue, isTrue);
      expect(g.bloomToday, isTrue);
      expect(g.waterBloom(), isFalse);
      final h = _game()..loadJson(g.toJson());
      expect(h.bloom, 12);
      expect(h.endingDue, isTrue);
      final x0 = h.cardFx(CardEffect.coins);
      h.finishEnding();
      expect(h.endingSeen, isTrue);
      expect(h.cards[Bloom.endCard.key], 1);
      expect(h.cardFx(CardEffect.coins) - x0, closeTo(.025, .001));
      h.finishEnding();
      expect(h.cards[Bloom.endCard.key], 1);
      _now = _now.add(const Duration(days: 1));
      expect(h.bloomToday, isFalse);
    });

    test('물을 준 만큼은 재단장해도 남는다', () {
      final g = last()..stars = Bloom.price;
      g.waterBloom();
      g
        ..upgrades[UpgradeType.basketTier] = 30
        ..lifetimeCoins = 1e15;
      g.renew();
      expect(g.bloom, 1);
    });

    test('마지막 장 다시 보기는 엔딩을 보기 전에 꽃 이야기를 보여 주지 않는다', () {
      final scene = TalkScene.forDiaryPage(11)!;
      final g = last();
      expect(scene.chapter(g), contains('ending:1'));
      expect(scene.chapter(g), isNot(contains('ending:2')));
      g.eventStorySeen.addAll(GameState.bloomScenes);
      expect(scene.chapter(g), containsAllInOrder(['ending:2', 'ending:3']));
    });

    test('물을 들고 오는 친구는 그 정원의 친구, 그림도 모두 있다', () {
      expect(Bloom.guests, hasLength(Garden.areas.length));
      for (final (i, (who, art)) in Bloom.guests.indexed) {
        expect(CreditsScreen.friendsOf(Garden.areas[i]), contains(who));
        expect(File('assets/art/story/$art.webp').existsSync(), isTrue);
      }
      final all = {for (final a in Garden.areas) ...CreditsScreen.friendsOf(a)};
      expect(all, {for (final f in Friends.all) f.id});
    });

    test('엔딩 카드는 저장했다 읽어도 같은 카드', () {
      expect(PhotoCard.parse(Bloom.endCard.key)!.bg, Bloom.endBg);
      expect(PhotoCard.parse(Bloom.goldCard.key)!.friend, 'bori');
    });
  });

  group('예전 저장 옮기기 (D-439)', () {
    Map<String, dynamic> old(void Function(Map<String, dynamic> j) f) {
      final g = _game()
        ..renewCount = 5
        ..coins = 1e12;
      final j =
          (jsonDecode(jsonEncode(g.toJson())) as Map).cast<String, dynamic>()
            ..['econ'] = 3
            ..remove('runPrice')
            ..remove('tips');
      f(j);
      return j;
    }

    test('업데이트하던 회차의 재단장 조건은 어려워지지 않는다', () {
      for (final run in [5, 8, 11, 14]) {
        final g = _game()..loadJson(old((j) => j['renew'] = run));
        if (g.renewCount != run) continue;
        expect(
          g.renewNeedArea,
          lessThanOrEqualTo(Renewal.needAreaBefore(run)),
          reason: '$run',
        );
      }
    });

    test('강화 도우미를 옛값에 산 사람은 차이만큼 씨앗을 돌려받는다. 한 번만', () {
      final a = _game()..loadJson(old((j) => j['perks'] = {}));
      final b = _game()..loadJson(old((j) => j['perks'] = {'autoBuy': 1}));
      expect(b.seeds - a.seeds, 90);
      expect(b.mail.singleWhere((m) => m.id == 'seeds-140').args, {'n': '90'});
      expect(a.mail.where((m) => m.id == 'seeds-140'), isEmpty);
      final c = _game()..loadJson(b.toJson());
      expect(c.seeds, b.seeds);
      expect(c.mail.where((m) => m.id == 'seeds-140').length, 1);
    });

    test('업데이트 안 한 다른 폰을 거쳐 와도 보정은 한 번, 배경 효과는 그대로', () {
      final a = _game()
        ..loadJson(
          old((j) {
            j['perks'] = {'autoBuy': 1};
            j['up'] = {'teaPower': 20, 'stardustPower': 10};
          }),
        );
      a.stageFx.add('yard');
      var j = a.toJson();
      for (var i = 0; i < 3; i++) {
        // 1.3.8 이 다시 저장한 모습: 모르는 칸은 버리고 경제 번호는 3
        final back = (jsonDecode(jsonEncode(j)) as Map).cast<String, dynamic>()
          ..['econ'] = 3
          ..remove('stageFx')
          ..remove('runPrice');
        final b = _game()..loadJson(back);
        expect(b.seeds, a.seeds);
        expect(b.lv(UpgradeType.teaPower), a.lv(UpgradeType.teaPower));
        expect(
          b.lv(UpgradeType.stardustPower),
          a.lv(UpgradeType.stardustPower),
        );
        expect(b.stageFx, {'yard'});
        expect(b.mail.where((m) => m.id == 'seeds-140').length, 1);
        j = b.toJson();
      }
    });

    test('재단장한 사람의 자동 줄은 그 자리에서 8단계부터', () {
      final g = _game()..loadJson(old((j) {}));
      for (final t in Upgrades.autoLines) {
        expect(g.lv(t), greaterThanOrEqualTo(Upgrades.autoStart), reason: '$t');
      }
      expect(g.coins, 1e12);
    });
  });

  test('화면 코드가 쓰는 문구 키는 모두 있다', () {
    final d = jsonDecode(File('assets/i18n/ko.json').readAsStringSync()) as Map;
    final miss = {
      for (final f in Directory('lib/ui').listSync(recursive: true))
        if (f is File && f.path.endsWith('.dart'))
          for (final m in RegExp(
            r"\btr\(\s*'([\w.]+)'",
          ).allMatches(f.readAsStringSync()))
            if (!d.containsKey(m[1])) '${f.path} ${m[1]}',
    };
    expect(miss, isEmpty);
  });
}
