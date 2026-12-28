import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/event_garden.dart';
import 'package:mint_and_friends/game/game_state.dart';

void main() {
  late DateTime now;
  GameState make() => GameState(random: Random(5), clock: () => now);
  setUp(() {
    now = DateTime(2026, 1, 1, 12);
    Season.debug = 'winter';
  });
  tearDown(() => Season.debug = null);

  void readyToRenew(GameState g) {
    g.upgrades[UpgradeType.basketTier] = Renewal.needBasketTier;
    // 2회차부터는 가진 씨앗만큼 받아야 재단장할 수 있다 (D-432)
    g.lifetimeCoins = Renewal.coinsForSeeds(
      g.seedsClaimed + max(50, g.renewMinSeeds),
    );
    g.currentArea = g.renewNeedArea;
  }

  test('첫 재단장은 민트 새싹 옷, 두 번째는 세이지 꿀벌 옷', () {
    final g = make();
    readyToRenew(g);
    expect(g.renew(), greaterThan(0));
    expect(g.lastRenewGift!.keepsake?.id, 'sprout');
    expect(g.ownsOutfit('bori', 'sprout'), isTrue);
    readyToRenew(g);
    expect(g.renew(), greaterThan(0));
    expect(g.lastRenewGift!.keepsake?.id, 'bee');
    expect(g.ownsOutfit('dubu', 'bee'), isTrue);
    // 4번째 재단장에는 기념품이 없다
    g.renewCount = 4;
    g.keepsakes.add('k3');
    readyToRenew(g);
    expect(g.renew(), greaterThan(0));
    expect(g.lastRenewGift!.keepsake, isNull);
  });

  test('업데이트 전에 이미 재단장한 유저는 다음 실행 때 한 번에 받고 쪽지 한 통', () {
    final g = make();
    g.renewCount = 4; // 3번 재단장함
    final j = g.toJson();
    final h = make()..loadJson(j);
    expect(h.keepsakes, {'k1', 'k2', 'k3'});
    expect(h.ownsOutfit('bori', 'sprout'), isTrue);
    expect(h.ownsOutfit('dubu', 'bee'), isTrue);
    final mails = h.mail.where((m) => m.id.startsWith('keepsakes'));
    expect(mails.length, 1);
    expect(
      mails.first.args['keeps'],
      'keep.sprout,keep.bee,keep.renew_fountain',
    );
    // 다시 불러와도 또 주지 않는다
    final again = make()..loadJson(h.toJson());
    expect(again.mail.where((m) => m.id.startsWith('keepsakes')).length, 1);
    expect(again.keepsakes.length, 3);
  });

  test('졸업 정원: 첫 재단장 뒤 열리고 장식은 10개까지, 옮기기 · 빼기 · 저장', () {
    final g = make();
    expect(g.fieldOpen, isFalse);
    g.renewCount = 3;
    g.areaBest = 3;
    g.currentArea = 1;
    g.landmarks[0] = 12;
    g.loadJson(g.toJson()); // 기념품 (분수 없음: 2번 재단장)
    expect(g.fieldOpen, isTrue);
    final opts = g.fieldCatalog;
    // 지나온 구역 장식 (같은 그림은 하나만)
    expect(opts.length, greaterThanOrEqualTo(FieldGarden.maxPieces));
    expect(opts.map((o) => o.def.id).toSet().length, opts.length);
    for (final o in opts.take(FieldGarden.maxPieces)) {
      expect(g.fieldAdd(o), isTrue);
    }
    expect(g.fieldAdd(opts[FieldGarden.maxPieces]), isFalse);
    expect(g.fieldAdd(opts.first), isFalse); // 같은 것 두 번은 안 된다
    g.fieldMove(0, 5, -3); // 땅 밖으로는 못 간다
    expect(g.field[0].x, FieldGarden.maxX);
    expect(g.field[0].y, FieldGarden.minY);
    g.fieldRemove(1);
    expect(g.field.length, FieldGarden.maxPieces - 1);
    expect(g.fieldLandmarks, [0]);
    g.setFieldLandmark(0);
    g.setFieldLandmark(3); // 안 지은 랜드마크는 못 세운다
    expect(g.fieldLandmark, 0);
    final h = make()..loadJson(g.toJson());
    expect(h.field.map((p) => p.key), g.field.map((p) => p.key));
    expect(h.field[0].x, FieldGarden.maxX);
    expect(h.fieldLandmark, 0);
    expect(h.isPlaced(FieldGarden.view, 0), isTrue);
    expect(h.fieldArea.decor.length, h.field.length);
  });

  test('기념품 분수 · 사진관 배경은 받은 뒤에만 고를 수 있다', () {
    final g = make();
    g.renewCount = 6; // 5번 재단장
    g.loadJson(g.toJson());
    // 분수는 꾸밈 조각이 아니라 랜드마크 자리에 세운다
    expect(g.fieldCatalog.any((o) => o.key == 'souv:renew_fountain'), isFalse);
    final code = Renewal.keepsakeAt(3)!.landmarkCode;
    expect(g.fieldLandmarks.first, code);
    g.setFieldLandmark(code);
    expect(g.fieldLandmark, code);
    expect((make()..loadJson(g.toJson())).fieldLandmark, code);
    expect(g.fieldCatalog.any((o) => o.key == 'souv:renew_statue'), isFalse);
    expect(g.fieldBgs.first, 'renew_studio');
    expect(g.fieldBgNow, 'renew_studio');
    g.setFieldBg('nope');
    expect(g.fieldBgNow, 'renew_studio');
  });

  test('졸업 정원 번호는 이벤트 정원 · 일반 구역과 겹치지 않는다', () {
    expect(EventGardens.isView(FieldGarden.view), isFalse);
    expect(EventGardens.isView(EventGardens.viewBase + 1), isTrue);
    expect(Renewal.keepsakeOutfit('bori', 'golden')?.done, 10);
    expect(Outfits.byId('sprout')?.limited, isTrue);
  });

  test('대표 정원: 졸업 정원 · 꾸민 이벤트 정원도 고를 수 있고 재단장해도 남는다', () {
    final g = make();
    g.currentArea = 2;
    expect(g.showcaseAllowed(FieldGarden.view), isFalse); // 첫 재단장 전
    final ev = EventGardens.all.first;
    expect(g.showcaseAllowed(ev.view), isFalse); // 안 꾸민 이벤트 정원
    g.eventGardens[ev.event] = {0};
    g.setShowcase(ev.view);
    expect(g.homeArea, ev.view);
    readyToRenew(g);
    expect(g.renew(), greaterThan(0));
    expect(g.homeArea, ev.view); // 재단장해도 그대로
    g.setShowcase(FieldGarden.view);
    expect(g.homeArea, FieldGarden.view);
    final h = make()..loadJson(g.toJson());
    expect(h.homeArea, FieldGarden.view);
    h.setShowcase(0);
    expect(h.homeArea, 0);
  });

  test('졸업 정원 소개 이야기: 첫 재단장 뒤 한 번만', () {
    final g = make();
    expect(g.needsFieldIntro, isFalse);
    readyToRenew(g);
    expect(g.renew(), greaterThan(0));
    expect(g.needsFieldIntro, isTrue);
    g.markFieldIntroSeen();
    expect(g.needsFieldIntro, isFalse);
    final h = make()..loadJson(g.toJson());
    expect(h.needsFieldIntro, isFalse);
  });

  test('부탁에 보이는 별과 실제로 받는 별이 같다 (회차 보너스 포함)', () {
    final g = make();
    readyToRenew(g);
    g.renew();
    expect(g.renewCount, greaterThan(1));
    var checked = 0;
    for (var k = 0; k < 6 && g.orders.isNotEmpty; k++) {
      final o = g.orders[0];
      if (!g.orderGivesStars(o)) break;
      final cell = g.board.indexWhere((it) => it == null);
      if (cell < 0) break;
      g.board[cell] = Item(7000 + k, o.chain, o.level);
      final shown = g.orderShownStars(o);
      expect(shown, greaterThan(o.stars));
      final before = g.stars;
      expect(g.deliver(0), isTrue);
      final got = g.stars - before;
      // 단풍 보너스(운)만 더해질 수 있다
      expect(
        got == shown || got == shown + max(1, shown ~/ 2),
        isTrue,
        reason: 'shown $shown got $got',
      );
      checked++;
    }
    expect(checked, greaterThan(0));
  });
}
