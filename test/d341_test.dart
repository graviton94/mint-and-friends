import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/event_pass.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/trips.dart';
import 'package:mint_and_friends/services/ads_service.dart';
import 'package:mint_and_friends/services/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud_two_devices_test.dart' show FakeStore;

/// D-341: 산 것이 사라지지 않게 · 그 달 패스만 회수 · 돌아온 친구 선물 · 늦은 광고 보상.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const uid = 'u1';
  late DateTime now;
  late FakeStore store;
  setUp(() {
    now = DateTime(2027, 1, 10, 12);
    store = FakeStore();
  });
  GameState game() => GameState(random: Random(1), clock: () => now);
  final pack = Gems.packs.first;

  Future<(SaveService, GameState)> boot(Map<String, Object> disk) async {
    SharedPreferences.setMockInitialValues(disk);
    final s = SaveService(await SharedPreferences.getInstance(), store: store);
    final g = game();
    s.loadLocal(g);
    return (s, g);
  }

  Map<String, Object> disk(SaveService s) => {
    for (final k in s.prefs.getKeys()) k: s.prefs.get(k)!,
  };

  /// main.dart 의 지급 순서 그대로.
  void buy(SaveService s, GameState g, String id, String product) {
    g.notePaid(id);
    if (product == Offers.eventPass) {
      g.grantEventPass();
    } else if (product == Starter.productId) {
      g.grantStarter();
    } else {
      g.grantGemPack(Gems.pack(product)!);
    }
    s.saveLocal(g);
    s.recordPaid(g, id, product);
  }

  Future<void> attach(
    SaveService s,
    GameState g, {
    bool cloud = true,
    String to = uid,
  }) async {
    expect(await s.attach(to, g, askUser: (_, _) async => cloud), isTrue);
    await pumpEventQueue();
  }

  /// 이 계정의 서버 저장 (다른 기기에서 Lv20).
  Future<void> cloudAt20({String to = uid}) async {
    final (b, gb) = await boot({});
    gb.level = 20;
    gb.gems = 7;
    await attach(b, gb, cloud: false, to: to);
  }

  group('산 것', () {
    test('산 뒤 서버 저장을 골라도 다시 받고, 한 번만 받는다', () async {
      await cloudAt20();
      final (a, g) = await boot({});
      g.level = 4;
      final before = g.gems;
      buy(a, g, 'GPA.1', pack.id);
      final got = g.gems - before;
      expect(got, greaterThan(0));
      await attach(a, g);
      expect(g.level, 20);
      expect(g.gems, 7 + got);
      expect(g.purchaseCount, 1);
      // 서버에도 올라갔고, 다시 켜도 또 주지 않는다
      final cloud = GameState()..load(store.docs[uid]!['data'] as String);
      expect(cloud.gems, 7 + got);
      final (a2, g2) = await boot(disk(a));
      await attach(a2, g2);
      expect(g2.gems, 7 + got);
    });

    test('묻는 창이 떠 있는 동안 결제가 끝나도 남는다', () async {
      await cloudAt20();
      final (a, g) = await boot({});
      g.level = 4;
      var got = 0;
      final ok = await a.attach(
        uid,
        g,
        askUser: (_, _) async {
          final b = g.gems;
          buy(a, g, 'GPA.2', pack.id);
          got = g.gems - b;
          return true;
        },
      );
      expect(ok, isTrue);
      expect(g.level, 20);
      expect(g.gems, 7 + got);
    });

    test('다른 기기가 서버를 바꿔 불러온 때에도 남는다', () async {
      final (a, g) = await boot({});
      g.level = 5;
      await attach(a, g);
      final (b, gb) = await boot({});
      await attach(b, gb);
      gb.level = 21;
      await b.upload(gb);
      // a 는 아직 모른 채 결제 → 올리다가 부딪혀 서버 것을 고른다
      SharedPreferences.setMockInitialValues({});
      final start = g.gems;
      buy(a, g, 'GPA.3', pack.id);
      final got = g.gems - start;
      expect(await a.upload(g), isTrue);
      expect(g.level, 21);
      expect(g.gems, gb.gems + got);
      final cloud = GameState()..load(store.docs[uid]!['data'] as String);
      expect(cloud.paidIds, contains('GPA.3'));
      expect(cloud.gems, gb.gems + got);
    });

    test('로그인 전에 산 것은 처음 붙은 계정에만', () async {
      await cloudAt20();
      await cloudAt20(to: 'u2');
      final (a, g) = await boot({});
      g.level = 4;
      final b = g.gems;
      buy(a, g, 'GPA.4', pack.id);
      final got = g.gems - b;
      await attach(a, g);
      expect(g.gems, 7 + got);
      a.detach();
      await attach(a, g, to: 'u2');
      expect(g.level, 20);
      expect(g.gems, 7);
    });

    test('결제 목록이 없는 예전 버전 저장: 결제 수가 맞으면 또 주지 않는다', () async {
      final (a, g) = await boot({});
      g.level = 5;
      await attach(a, g, cloud: false);
      buy(a, g, 'GPA.5', pack.id);
      await a.upload(g);
      // 예전 버전 기기가 받아서 다시 올렸다 (모르는 값은 빠진다)
      final old = g.toJson()..remove('paid');
      old['level'] = 22;
      expect((GameState()..loadJson(old)).paidKnown, isFalse);
      store.docs[uid] = {
        ...store.docs[uid]!,
        'data': (game()..loadJson(old)).encode().replaceFirst(
          RegExp(r'"paid":\[[^\]]*\],?'),
          '',
        ),
        'stamp': 'old',
      };
      final had = g.gems;
      expect(await a.upload(g), isTrue);
      expect(g.level, 22);
      expect(g.gems, had);
    });

    test('새싹 정원도 다시 받는다', () async {
      await cloudAt20();
      final (a, g) = await boot({});
      g.level = 4;
      buy(a, g, 'GPA.6', Starter.productId);
      await attach(a, g);
      expect(g.level, 20);
      expect(g.starterBought, isTrue);
      expect(g.passActive, isTrue);
      expect(g.gems, 7 + Starter.gems);
    });
  });

  group('패스 환불', () {
    test('1월 패스를 환불해도 2월 패스는 남는다', () {
      final g = game()
        ..level = 20
        ..areaBest = 1;
      expect(g.currentEvent?.id, 'onsen');
      g.grantEventPass();
      g.notePassOrder('GPA.jan');
      g.eventStep = 3;
      now = DateTime(2027, 2, 5, 12);
      expect(g.currentEvent?.id, 'cocoa');
      g.grantEventPass();
      g.notePassOrder('GPA.feb');
      expect(g.eventPasses, {'onsen', 'cocoa'});
      final h = game()..loadJson(g.toJson());
      expect(h.passOrders, g.passOrders);
      expect(h.passSteps, g.passSteps);
      expect(h.passSteps['onsen'], 3);
      var back = 0;
      for (var i = 0; i < 3; i++) {
        final r = EventPass.premium[i];
        if (r.kind == RewardKind.gems) back += h.rewardAmount(r);
      }
      final gems = h.gems;
      expect(h.revokePurchase('GPA.jan', Offers.eventPass, 0), isTrue);
      expect(h.eventPasses, {'cocoa'});
      expect(h.hasEventPass, isTrue);
      expect(h.gems, gems - back);
      // 2월 것을 환불하면 2월 패스가
      expect(h.revokePurchase('GPA.feb', Offers.eventPass, 0), isTrue);
      expect(h.eventPasses, isEmpty);
    });

    test('어느 달인지 모르는 예전 결제: 주인을 아는 패스는 건드리지 않는다', () {
      final g = game()
        ..level = 20
        ..areaBest = 1;
      g.eventPasses.add('onsen'); // 예전 버전에서 산 1월 패스
      g.ownedOutfits.add('bori:onsen');
      now = DateTime(2027, 2, 5, 12);
      expect(g.currentEvent?.id, 'cocoa');
      g.grantEventPass();
      g.notePassOrder('GPA.feb');
      expect(g.revokePurchase('GPA.old', Offers.eventPass, 0), isTrue);
      expect(g.eventPasses, {'cocoa'});
      expect(g.ownedOutfits, isNot(contains('bori:onsen')));
    });
  });

  test('재단장: 돌아와 기다리는 친구의 선물은 남고, 코인 선물과 여행 중인 친구만 정리한다', () {
    final g = game()..renewCount = 4;
    g.level = 30;
    g.friends.addAll(['bori', 'dubu', 'nabi']);
    final d = g.tripDests.first.id;
    Trip trip(String f, TripReward r, Duration ago) => Trip(
      friend: f,
      look: '',
      dest: d,
      start: now.subtract(ago),
      cost: 100,
      reward: r,
    );
    const long = Duration(days: 2);
    g.trips = [
      trip('bori', const TripReward(gems: 9), long),
      trip('dubu', const TripReward(coins: 500), long),
      trip('nabi', const TripReward(gems: 9), const Duration(minutes: 5)),
    ];
    expect(g.tripCoinsOut, greaterThanOrEqualTo(600));
    expect([for (final t in g.trips) g.tripKeeps(t)], [true, false, false]);
    g.coins = 1e15;
    g.lifetimeCoins = 1e30;
    g.runStartCoins = 0;
    g.upgrades[UpgradeType.basketTier] = Renewal.needBasketTier;
    g.currentArea = g.renewNeedArea;
    expect(g.canRenew, isTrue);
    g.renew();
    expect([for (final t in g.trips) t?.friend], ['bori', null, null]);
    final gems = g.gems;
    final slot = g.tripReadySlot('bori')!;
    expect(g.claimTrip(slot)!.got.gems, 9);
    expect(g.gems, gems + 9);
  });

  test('늦게 온 광고 보상은 다음 번에 바로, 한 번만', () async {
    AdsService.rewardedWait = Duration.zero;
    addTearDown(() => AdsService.rewardedWait = const Duration(seconds: 8));
    final ads = AdsService(isAdFree: () => false);
    var told = 0;
    ads.onLateReward = () => told++;
    ads.lateReward();
    expect(told, 1);
    expect(ads.rewardedReady, isTrue);
    expect(await ads.showRewarded(), isTrue);
    expect(ads.rewardOwed, isFalse);
  });
}
