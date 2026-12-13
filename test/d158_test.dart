import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';

/// 도감 줄 보상 · 출석 도장 (D-158).
void main() {
  late DateTime now;
  GameState make() => GameState(random: Random(3), clock: () => now);
  setUp(() => now = DateTime(2026, 12, 10, 12));

  test('도감 줄: 5단계를 다 찾으면 받을 수 있고 한 번만', () {
    final g = make();
    g.highest[Chain.flower] = 12;
    expect(g.bookRowClaimable(Chain.flower, 0), isTrue);
    expect(g.bookRowClaimable(Chain.flower, 1), isTrue);
    expect(g.bookRowClaimable(Chain.flower, 2), isFalse);
    final before = g.gems;
    expect(g.claimBookRow(Chain.flower, 0), BookRows.gems[0]);
    expect(g.claimBookRow(Chain.flower, 0), 0);
    expect(g.gems, before + BookRows.gems[0]);
    expect(g.bookRowsDoneCount, 2);
  });

  test('도감 줄: 20단계 줄부터 그 체인 반짝 선물 확률 +0.5%p', () {
    final g = make();
    g.highest[Chain.flower] = 20;
    final base = g.giftChance(Chain.flower);
    g.claimBookRow(Chain.flower, 2);
    expect(g.giftChance(Chain.flower), closeTo(base, 1e-12));
    g.claimBookRow(Chain.flower, 3);
    expect(g.giftChance(Chain.flower), closeTo(base + BookRows.spark, 1e-12));
    expect(g.giftChance(Chain.snack), lessThan(g.giftChance(Chain.flower)));
  });

  test('출석 도장: 하루 하나, 5개면 반짝 선물 3 + 다이아 5, 7개면 앨범 사진', () {
    final g = make();
    final gems0 = g.gems;
    g.debugStamp();
    g.debugStamp(); // 같은 날은 하나
    expect(g.stamps, 1);
    for (var d = 1; d < 5; d++) {
      now = now.add(const Duration(days: 1));
      g.debugStamp();
    }
    expect(g.stamps, 5);
    expect(g.gems, gems0 + CheckIn.stampBonusGems);
    expect(g.bonusSpecials, CheckIn.stampBonusSpecials);
    for (var d = 5; d < 7; d++) {
      now = now.add(const Duration(days: 1));
      g.debugStamp();
    }
    expect(g.album.length, 1);
    expect(g.album.first, startsWith('${Friends.starter}:'));
    // D-239: 도장 7개 = 무작위 사진 카드 한 장
    expect(g.cardCount, 1);
    // 저장 · 불러오기
    final g2 = make()..loadJson(g.toJson());
    expect(g2.stamps, 7);
    expect(g2.album, g.album);
    expect(g2.cards, g.cards);
    expect(g2.bonusSpecials, CheckIn.stampBonusSpecials);
  });

  test('도장 보상 반짝 선물은 다음 바구니에서 나온다', () {
    final g = make();
    g.level = 10;
    g.tutorial = 99;
    for (final c in g.unlockedCells) {
      g.board[c] = null;
    }
    g.bonusSpecials = 2;
    var specials = 0;
    for (var i = 0; i < 2; i++) {
      final c = g.spawnForTest();
      if (c != null && g.board[c]!.special == 1) specials++;
    }
    expect(specials, 2);
    expect(g.bonusSpecials, 0);
  });

  test('출석 주기가 돌아도 도장은 남고, 7개를 채운 다음 도장부터 새 판 (D-162)', () {
    final g = make();
    g.debugStamp();
    expect(g.stamps, 1);
    g.checkInCount = 0;
    now = now.add(const Duration(days: 1));
    g.claimCheckIn();
    expect(g.stamps, 1);
    for (var d = 1; d < 7; d++) {
      now = now.add(const Duration(days: 1));
      g.debugStamp();
    }
    expect(g.stamps, 7);
    now = now.add(const Duration(days: 1));
    g.debugStamp();
    expect(g.stamps, 1);
  });
}
