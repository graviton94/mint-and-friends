import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/photo_cards.dart';
import 'package:mint_and_friends/game/trips.dart';
import 'package:mint_and_friends/game/tuning.dart';
import 'package:mint_and_friends/services/notify_service.dart';

/// D-298 친구 여행: 자리 · 비용 · 정해진 선물 순서 · 주간 반복 · 지금 부르기 · 재단장 · 저장 · 엽서 카드.
void main() {
  // 2026-12-21 월요일 10시 (주 시작)
  var now = DateTime(2026, 12, 21, 10);
  GameState make() {
    final g = GameState(random: Random(3), clock: () => now)
      ..renewCount = 2
      ..coins = 1e15;
    g.friends.addAll(['dubu', 'kwak', 'nabi']);
    return g;
  }

  setUp(() => now = DateTime(2026, 12, 21, 10));

  test('네 번째 정원이나 첫 재단장 뒤 열리고 회차마다 자리 +1, 최대 3', () {
    expect(Trips.slotsFor(1), 0);
    expect(Trips.slotsFor(1, Trips.openArea - 1), 0);
    expect(Trips.slotsFor(1, Trips.openArea), 1); // 별빛 언덕 (D-345)
    expect(Trips.slotsFor(2, Trips.openArea), 1);
    expect(Trips.slotsFor(3, Trips.openArea), 2);
    expect(Trips.slotsFor(2), 1);
    expect(Trips.slotsFor(3), 2);
    expect(Trips.slotsFor(4), 3);
    expect(Trips.slotsFor(9), 3);
    final g = GameState(random: Random(1), clock: () => now);
    expect(g.tripsOpen, isFalse);
    g.renewCount = 2;
    expect(g.tripsOpen, isTrue);
    expect(g.tripSlotsList.length, 1);
  });

  test('비용은 시간당 수입 × tripCostHours', () {
    final g = make();
    expect(g.tripCost, g.hourlyIncome * Tuning.tripCostHours);
  });

  test('선물은 여행지마다 정해진 순서로 돈다 (보내기 전에 보임)', () {
    final g = make()..renewCount = 4;
    final dest = g.tripDests.first.id;
    final start = Trips.startIndex(dest);
    for (var i = 0; i < 3; i++) {
      final want = Trips.cycle[(start + i) % Trips.cycle.length];
      final kind = g.tripGiftKind(dest);
      if (want == TripGift.gems) {
        expect(kind, anyOf(TripGift.gems, TripGift.stars));
      } else {
        expect(kind, want);
      }
      final f = ['bori', 'dubu', 'kwak'][i];
      final preview = g.tripPreview(f, dest);
      expect(g.sendTrip(i, f, dest), isTrue);
      expect(g.trips[i]!.reward.toJson(), preview.toJson());
    }
    // 같은 친구는 여행 중이라 못 보냄
    expect(g.tripFree('bori'), isFalse);
  });

  test('다이아 선물은 하루 3번까지, 넘으면 별', () {
    final g = make();
    g.tripGemDay = '';
    g.tripGemCount = 0;
    expect(g.tripGemsLeftToday, 3);
    // 오늘 3번 받은 것으로
    final d = g.tripDests.first.id;
    final gemIx = Trips.cycle.indexOf(TripGift.gems);
    g.tripGiftIx[d] = gemIx;
    expect(g.tripGiftKind(d), TripGift.gems);
    g.sendTrip(0, 'bori', d);
    expect(g.tripGemsLeftToday, 2);
    g.tripGemCount = 3;
    g.tripGiftIx[d] = gemIx;
    expect(g.tripGiftKind(d), TripGift.stars);
  });

  test('이번 주 같은 친구 · 여행지: 두 번째 절반, 세 번째부터 별 · 경험치', () {
    final g = make();
    final d = g.tripDests.first.id;
    expect(g.tripRepeat('bori', d), TripRepeat.fresh);
    g.tripGiftIx[d] = Trips.cycle.indexOf(TripGift.energy);
    g.sendTrip(0, 'bori', d);
    now = now.add(Trips.length);
    g.claimTrip(0);
    now = now.add(Trips.rest);
    expect(g.tripRepeat('bori', d), TripRepeat.half);
    g.tripGiftIx[d] = Trips.cycle.indexOf(TripGift.energy);
    final k = g.tripPopular(d) ? 2 : 1;
    expect(
      g.tripPreview('bori', d).energy,
      (Trips.energyGift * 0.5 * k).round(),
    );
    g.sendTrip(0, 'bori', d);
    now = now.add(Trips.length + Trips.rest);
    g.claimTrip(0);
    expect(g.tripRepeat('bori', d), TripRepeat.swapped);
    final r = g.tripPreview('bori', d);
    expect(r.coins, 0);
    expect(r.energy, 0);
    expect(r.stars > 0 || r.xp > 0, isTrue);
    // 다음 주 월요일이면 처음으로
    now = DateTime(2026, 12, 28, 0, 1);
    expect(g.tripRepeat('bori', d), TripRepeat.fresh);
  });

  test('인기 여행지: 1·5·9 / 2·6·10 … 주마다, 원격 마스크가 우선', () {
    final w = Trips.weekOf(now);
    final on = [
      for (var s = 0; s < 12; s++)
        if (Trips.popular(s, w)) s,
    ];
    expect(on.length, 3);
    expect(on.map((s) => s % 4).toSet().length, 1);
    final next = [
      for (var s = 0; s < 12; s++)
        if (Trips.popular(s, w + 1)) s,
    ];
    expect(next.first, (on.first + 1) % 4);
    Tuning.tripPopularMask = 0x5; // 1 · 3 스테이지
    expect(Trips.popular(0, w), isTrue);
    expect(Trips.popular(1, w), isFalse);
    expect(Trips.popular(2, w), isTrue);
    Tuning.tripPopularMask = 0;
  });

  test('주는 월요일 0시에 바뀐다', () {
    expect(
      Trips.weekOf(DateTime(2026, 12, 27, 23, 59)),
      Trips.weekOf(DateTime(2026, 12, 21)),
    );
    expect(
      Trips.weekOf(DateTime(2026, 12, 28)),
      Trips.weekOf(DateTime(2026, 12, 21)) + 1,
    );
    expect(
      Trips.untilNextWeek(DateTime(2026, 12, 27, 23)),
      const Duration(hours: 1),
    );
  });

  test('지금 부르기: 다녀온 만큼만, 엽서 · 수첩 · 하트는 없음', () {
    final g = make();
    final d = g.tripDests.first.id;
    g.tripGiftIx[d] = Trips.cycle.indexOf(TripGift.coins);
    g.sendTrip(0, 'bori', d);
    final full = g.trips[0]!.reward.coins;
    final hearts = g.deliveries['bori'] ?? 0;
    now = now.add(const Duration(hours: 3));
    final before = g.coins;
    final r = g.recallTrip(0)!;
    expect(r.recalled, isTrue);
    expect(r.got.coins, closeTo(full / 2, 1));
    expect(g.coins - before, greaterThan(0));
    expect(r.firstRecorded, isFalse);
    expect(g.tripBook, isEmpty);
    expect(g.deliveries['bori'] ?? 0, hearts);
    // 쉬는 시간도 절반
    expect(g.tripRestUntil('bori'), now.add(const Duration(hours: 3)));

    // 엽서 차례에 부르면 엽서 대신 별 · 경험치
    g.tripGiftIx[d] = Trips.cycle.indexOf(TripGift.postcard);
    g.sendTrip(0, 'dubu', d);
    now = now.add(const Duration(hours: 3));
    final r2 = g.recallTrip(0)!;
    expect(r2.got.postcards, 0);
    expect(g.postcards[d] ?? [], isEmpty);
  });

  test('끝까지 다녀오면 수첩 +1 · 하트, 첫 여행엔 엽서 없음(순서대로만)', () {
    final g = make();
    final d = g.tripDests.first.id;
    g.tripGiftIx[d] = Trips.cycle.indexOf(TripGift.stars);
    expect(g.tripFirst('bori', d), isTrue);
    g.sendTrip(0, 'bori', d);
    now = now.add(Trips.length);
    final r = g.claimTrip(0)!;
    expect(r.firstRecorded, isTrue);
    expect(r.got.postcards, 0);
    expect(g.tripBook.length, 1);
    expect(g.tripFirst('bori', d), isFalse);
    expect(g.tripDot, isFalse);
  });

  test('재단장: 여행 간 친구를 보낸 코인은 남은 코인으로 친다', () {
    final g = make()..renewCount = 4;
    final d = g.tripDests.first.id;
    g.coins = 1e12;
    g.sendTrip(0, 'bori', d);
    g.sendTrip(1, 'dubu', d);
    final out = g.trips[0]!.cost + g.trips[1]!.cost;
    expect(g.tripCoinsOut, closeTo(out, 1));
    // renew() 와 같은 처리
    final json = g.toJson();
    final h = make()..loadJson(json);
    expect(h.tripCoinsOut, closeTo(out, 1));
  });

  test('저장 · 불러오기 그대로', () {
    final g = make()..renewCount = 3;
    final d = g.tripDests.first.id;
    g.sendTrip(0, 'bori', d);
    g.tripBook.add('kwak||$d');
    g.postcards[d] = [const Postcard('kwak', '', true)];
    g.tripRest['nabi'] = now.add(const Duration(hours: 2));
    final h = make()..loadJson(g.toJson());
    expect(h.trips[0]!.friend, 'bori');
    expect(h.trips[0]!.reward.toJson(), g.trips[0]!.reward.toJson());
    expect(h.tripBook, g.tripBook);
    expect(h.postcards[d]!.single.key, 'kwak||1');
    expect(h.tripRestUntil('nabi'), g.tripRestUntil('nabi'));
    expect(h.tripGiftIx, g.tripGiftIx);
    expect(h.tripWeekCount, g.tripWeekCount);
  });

  test('엽서 4장 → 사진 카드, 등급은 추억 점수 (황금까지)', () {
    const a = [
      Postcard('bori', '', false),
      Postcard('bori', '', false),
      Postcard('bori', '', false),
      Postcard('bori', '', false),
    ];
    expect(Postcard.score(a), 0);
    expect(Postcard.gradeIndex(0), 0);
    const b = [
      Postcard('bori', 'a', true),
      Postcard('dubu', 'b', true),
      Postcard('kwak', 'c', true),
      Postcard('nabi', '', true),
    ];
    expect(Postcard.score(b), 10);
    expect(Postcard.gradeIndex(10), 2);
    expect(Postcard.gradeIndex(Trips.shinyScore), 1);

    final g = make();
    final d = g.tripDests.first.id;
    g.postcards[d] = [
      const Postcard('dubu', '', false),
      const Postcard('kwak', '', false),
      const Postcard('nabi', '', false),
    ];
    g.tripGiftIx[d] = Trips.cycle.indexOf(TripGift.postcard);
    final cards = g.cardCount;
    g.sendTrip(0, 'bori', d);
    now = now.add(Trips.length);
    final r = g.claimTrip(0)!;
    expect(r.card, isA<PhotoCard>());
    expect(r.used.length, 4);
    expect(r.postcardsNow, 0);
    expect(g.cardCount, cards + 1);
    final c = r.card! as PhotoCard;
    expect(c.bg, d);
    expect(c.friend, 'bori');
    expect(c.grade.index, lessThanOrEqualTo(CardGrade.gold.index));
  });

  test('사진 카드 자세: 키 5칸 · 6칸 모두 읽힘', () {
    const c = PhotoCard(
      'bori',
      '',
      'yard',
      CardGrade.normal,
      CardEffect.coins,
      pose: 'wave',
    );
    expect(PhotoCard.parse(c.key)!.pose, 'wave');
    const d = PhotoCard('bori', '', 'yard', CardGrade.normal, CardEffect.coins);
    expect(d.key.split('|').length, 5);
    expect(PhotoCard.parse(d.key)!.pose, '');
  });

  test('카드 효과는 효과마다 천장에 점점 가까워짐', () {
    for (final e in CardEffect.values) {
      final cap = PhotoCards.caps[e]!;
      expect(PhotoCards.effective(e, 0), 0);
      expect(PhotoCards.effective(e, cap * 10), lessThan(cap));
      expect(
        PhotoCards.effective(e, cap * 0.01),
        closeTo(cap * 0.01, cap * 0.001),
      );
    }
  });

  test('코인 선물은 돌아온 때 수입으로 (줄지는 않음)', () {
    final g = make();
    g.lifetimeCoins = g.runStartCoins + 1e6; // 이번 회차에 번 코인 (여행 비용 상한, D-404)
    final d = g.tripDests.first.id;
    g.tripGiftIx[d] = Trips.cycle.indexOf(TripGift.coins);
    g.earnRate = 1000;
    g.sendTrip(0, 'bori', d);
    final sent = g.trips[0]!.reward.coins;
    g.earnRate = 4000; // 다녀오는 동안 수입 4배
    now = now.add(Trips.length);
    final r = g.claimTrip(0)!;
    expect(r.got.coins, closeTo(sent * 4, 1));
    g.tripGiftIx[d] = Trips.cycle.indexOf(TripGift.coins);
    g.sendTrip(0, 'dubu', d);
    final sent2 = g.trips[0]!.reward.coins;
    g.earnRate = 10; // 재단장 등으로 떨어져도
    now = now.add(Trips.length);
    expect(g.claimTrip(0)!.got.coins, sent2);
  });

  test('여행 복귀 알림: 90분 안에 돌아오는 여행은 하나로 묶는다 (D-301)', () {
    final g = make()..renewCount = 4;
    final dest = g.tripDests.first.id;
    g.sendTrip(0, 'bori', dest);
    now = now.add(const Duration(minutes: 30));
    g.sendTrip(1, 'dubu', dest);
    now = now.add(const Duration(hours: 3));
    g.sendTrip(2, 'kwak', dest);
    final ev = NotifyService.tripEvents(
      g.tripSlotsList.whereType<Trip>().toList(),
    );
    expect(ev.length, 2);
    // 둘째 친구가 돌아오는 때에, 여럿 문구로
    expect(ev[0].$1, g.trips[1]!.end);
    expect(ev[0].$2, contains('tripMany'));
    expect(ev[1].$1, g.trips[2]!.end);
    expect(ev[1].$2, isNot(contains('tripMany')));
  });
}
