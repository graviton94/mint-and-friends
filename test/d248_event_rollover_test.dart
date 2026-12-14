import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/event_pass.dart';
import 'package:mint_and_friends/game/game_state.dart';

/// 1월(온천) -> 2월(코코아) 넘어갈 때 받지 않은 칸 보상 정산 (D-248 점검).
/// 실제 유저 경로: 그대로 켜 둔 채 넘어감 · 1월에 끄고 2월에 켬 · 3월에야 돌아옴.
void main() {
  late DateTime now;
  GameState make() =>
      GameState(random: Random(7), clock: () => now)..areaBest = 1;
  GameState reload(GameState g) =>
      GameState(random: Random(7), clock: () => now)..loadJson(g.toJson());

  setUp(() {
    EventPass.debugEvent = null;
    EventPass.ready = (_) => true;
    now = DateTime(2027, 1, 25, 21);
  });

  /// 정산 전에 계산한 '받지 않은 재화' 합 (정산 시점 값과 같아야 한다).
  Map<RewardKind, int> left(GameState g, {required bool pass}) {
    final out = <RewardKind, int>{};
    for (final premium in [false, true]) {
      if (premium && !pass) continue;
      final claimed = premium ? g.eventClaimedPrem : g.eventClaimedFree;
      final list = premium ? EventPass.premium : EventPass.free;
      for (var i = 0; i < g.eventStep; i++) {
        if (claimed.contains(i)) continue;
        final r = list[i];
        out[r.kind] = (out[r.kind] ?? 0) + g.rewardAmount(r);
      }
    }
    return out;
  }

  test('켜 둔 채 자정을 넘김: 무료 줄 일부만 받은 경우 남은 것만 쪽지로', () {
    final g = make();
    expect(g.currentEvent?.id, 'onsen');
    g.eventStep = 12;
    for (final i in [0, 1, 4]) {
      expect(g.claimEventStep(i, premium: false), isNotNull);
    }
    final want = left(g, pass: false);
    final lucky0 = g.boostTokens[BoostKind.lucky] ?? 0;
    final coins0 = g.boostTokens[BoostKind.coins] ?? 0;
    final energy0 = g.boostTokens[BoostKind.energy] ?? 0;
    now = DateTime(2027, 2, 1, 0, 0, 5);
    g.tick(1);
    expect(g.currentEvent?.id, 'cocoa');
    expect(g.eventStep, 0);
    expect(g.eventClaimedFree, isEmpty);
    final m = g.mail.where((m) => m.id == 'event-left-onsen').single;
    expect(m.reward.energy, want[RewardKind.energy] ?? 0);
    expect(m.reward.coins, want[RewardKind.coins] ?? 0);
    expect(m.reward.stars, want[RewardKind.stars] ?? 0);
    expect(m.reward.gems, want[RewardKind.gems] ?? 0);
    // 부스트 · 배지는 바로 (칸 3 행운 15, 칸 7 코인 30, 칸 9 배지, 칸 12 는 아직)
    expect(g.boostTokens[BoostKind.lucky], lucky0 + 15);
    expect(g.boostTokens[BoostKind.coins], coins0 + 30);
    expect(g.boostTokens[BoostKind.energy] ?? 0, energy0);
    expect(g.badges, contains('onsen'));
    // 끝까지 못 갔으면 마지막 보상(기념품 · 의상)은 없다
    expect(g.souvenirs, isNot(contains('onsen')));
    expect(g.ownedOutfits, isNot(contains('bori:onsen')));
    // 쪽지를 받으면 그대로 들어온다
    final gems0 = g.gems, en0 = g.energy;
    g.claimMail(m.id);
    expect(g.gems, gems0 + m.reward.gems);
    expect(g.energy, greaterThanOrEqualTo(en0 + m.reward.energy));
  });

  test('1월에 끄고 2월에 켬 (저장 -> 불러오기): 패스 줄까지 한 통으로', () {
    final g = make();
    g.currentEvent;
    g.eventStep = EventPass.steps;
    g.grantEventPass();
    g.claimEventStep(0, premium: true);
    final want = left(g, pass: true);
    now = DateTime(2027, 2, 3, 8);
    final g2 = reload(g);
    g2.computeOffline();
    g2.tick(1);
    expect(g2.currentEvent?.id, 'cocoa');
    final m = g2.mail.where((m) => m.id == 'event-left-onsen').single;
    expect(m.reward.gems, want[RewardKind.gems]);
    expect(m.reward.energy, want[RewardKind.energy]);
    expect(g2.ownedOutfits, contains('bori:onsen'));
    expect(g2.souvenirs, contains('onsen'));
    // 패스는 1월 것만, 2월 패스는 새로 사야 한다
    expect(g2.hasEventPass, isFalse);
    // 다시 불러와도 두 번 주지 않는다
    final g3 = reload(g2)..tick(1);
    g3.currentEvent;
    expect(g3.mail.where((m) => m.id.startsWith('event-left')).length, 1);
  });

  test('다 받은 사람은 쪽지가 없다', () {
    final g = make();
    g.currentEvent;
    g.eventStep = EventPass.steps;
    for (var i = 0; i < EventPass.steps; i++) {
      g.claimEventStep(i, premium: false);
    }
    now = DateTime(2027, 2, 1, 12);
    g.tick(1);
    expect(g.currentEvent?.id, 'cocoa');
    expect(g.mail.where((m) => m.id.startsWith('event-left')), isEmpty);
  });

  test('2월 그림이 아직 없을 때: 1월 정산은 하고 2월은 열지 않는다', () {
    final g = make();
    g.currentEvent;
    g.eventStep = 5;
    EventPass.ready = (e) => e.id != 'cocoa';
    now = DateTime(2027, 2, 1, 12);
    g.tick(1);
    expect(g.currentEvent, isNull);
    expect(g.mail.any((m) => m.id == 'event-left-onsen'), isTrue);
  });

  test('1월 31일 23시 59분에는 아직 정산하지 않는다', () {
    final g = make();
    g.currentEvent;
    g.eventStep = 5;
    now = DateTime(2027, 1, 31, 23, 59, 59);
    g.tick(1);
    expect(g.currentEvent?.id, 'onsen');
    expect(g.eventStep, 5);
    expect(g.mail.any((m) => m.id.startsWith('event-left')), isFalse);
  });

  test('3월에야 돌아옴: 온천 정산, 코코아는 건너뛰고 봄 이벤트', () {
    final g = make();
    g.currentEvent;
    g.eventStep = 4;
    now = DateTime(2027, 3, 2, 12);
    final g2 = reload(g)..tick(1);
    expect(g2.currentEvent?.id, 'bloom');
    expect(g2.mail.any((m) => m.id == 'event-left-onsen'), isTrue);
    expect(g2.mail.any((m) => m.id == 'event-left-cocoa'), isFalse);
  });

  test('기기 시계를 1월로 되돌려도 정산이 다시 일어나지 않는다', () {
    final g = make();
    g.currentEvent;
    g.eventStep = 5;
    now = DateTime(2027, 2, 1, 12);
    g.tick(1);
    now = DateTime(2027, 1, 30, 12);
    g.tick(1);
    g.currentEvent;
    expect(g.mail.where((m) => m.id.startsWith('event-left')).length, 1);
  });
}
