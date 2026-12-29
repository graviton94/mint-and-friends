import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/dress.dart';
import 'package:mint_and_friends/game/event_pass.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/photo_cards.dart';
import 'package:mint_and_friends/services/social_service.dart';
import 'package:mint_and_friends/ui/board/skins.dart';

/// 화면 꾸미기 (D-446): 배경 · 보드 세트, 아이콘 테두리, 친구 옷 선물, 패스 한정 카드.
void main() {
  var now = DateTime(2027, 2, 10, 10);
  GameState fresh() => GameState(random: Random(1), clock: () => now);
  GameState load(GameState g, [Map<String, Object?> more = const {}]) => fresh()
    ..loadJson({
      ...jsonDecode(jsonEncode(g.toJson())) as Map<String, dynamic>,
      ...more,
    });
  setUp(() => now = DateTime(2027, 2, 10, 10));

  test('그림 · 이름 · 색이 모두 있다', () {
    final ko =
        jsonDecode(File('assets/i18n/ko.json').readAsStringSync()) as Map;
    expect({for (final d in Dress.all) d.key}.length, Dress.all.length);
    for (final d in Dress.all) {
      expect(ko.containsKey(d.nameKey), isTrue, reason: d.nameKey);
      switch (d.kind) {
        case DressKind.set:
          expect(Skins.all.where((s) => s.id == d.id).length, 1);
          for (final p in ['tl', 'top', 'bl', 'pat']) {
            expect(File('assets/art/skins/${d.id}_$p.webp').existsSync(), true);
          }
        case DressKind.ring:
          expect(File('assets/art/skins/ring_${d.id}.webp').existsSync(), true);
        case DressKind.outfit:
          expect(Outfits.byId(d.id)!.limited, isTrue);
          for (final p in ['idle', 'happy', 'sleep', 'wave']) {
            final f = 'assets/art/friends/${d.friend}_${d.id}_$p.webp';
            expect(File(f).existsSync(), true, reason: f);
          }
      }
    }
    expect(Skins.all.length, Dress.of(DressKind.set).length);
  });

  test('이미 지난 조건은 쪽지 한 통으로 한 번만 받는다', () {
    final g = load(fresh(), {'level': 36});
    expect(g.dress, {'set:wood', 'ring:sprout', 'ring:vine', 'ring:blossom'});
    final mails = g.mail.where((m) => m.id.startsWith('dress-'));
    expect(mails.length, 1);
    expect(mails.first.bodyKey, 'dress.mailBody');
    expect(g.dressDot(), isTrue);
    expect(g.skin, isNull); // 저절로 바꾸지 않는다
    final again = load(g);
    expect(again.mail.where((m) => m.id.startsWith('dress-')).length, 1);
  });

  test('쓰는 세트 · 테두리는 저장되고, 안 받은 것은 쓸 수 없다', () {
    final g = load(fresh(), {'level': 36});
    g.wearDress(DressKind.set, 'night');
    expect(g.skin, isNull);
    g.wearDress(DressKind.set, 'wood');
    g.wearDress(DressKind.ring, 'vine');
    g.seeDress(DressKind.set);
    final b = load(g);
    expect((b.skin, b.ring), ('wood', 'vine'));
    expect(b.dressDot(DressKind.set), isFalse);
    expect(b.dressDot(DressKind.ring), isTrue);
    b.wearDress(DressKind.set, null);
    expect(load(b).skin, isNull);
    // 모르는 값 (새 버전에서 예전 버전으로 온 저장)
    expect(load(g, {'skin': 'later', 'ring': 3}).skin, isNull);
  });

  test('옷은 그 친구를 만난 뒤에 받는다', () {
    final base = load(fresh());
    final without = load(base, {'level': 56});
    final has = without.friends.contains('danpung');
    expect(without.ownsOutfit('danpung', 'magic'), has);
    without.friends.add('danpung');
    final met = load(without);
    expect(met.ownsOutfit('danpung', 'magic'), isTrue);
  });

  test('친구 레벨로 받는 옷은 그 친구를 키운 순간에 온다', () async {
    final d = Dress.outfit('danbi', 'lab')!;
    expect(d.by, DressBy.friend);
    final g = load(fresh());
    g.friends.addAll(['danbi', 'malang']);
    g.friendLevels['danbi'] = d.need - 1;
    g.friendLevels['malang'] = d.need - 1;
    g.deliveries['danbi'] =
        Friends.maxAffection * Friends.deliveriesPerAffection;
    g.coins = 1e60;
    final got = <GameEvent>[];
    final sub = g.events.listen(got.add);
    addTearDown(sub.cancel);
    expect(g.dressHave(d), d.need - 1);
    expect(g.levelFriend('danbi'), isTrue);
    expect(g.ownsOutfit('danbi', 'lab'), isTrue);
    expect(g.ownsOutfit('malang', 'parade'), isFalse); // 남의 레벨로는 안 온다
    await Future<void>.delayed(Duration.zero);
    expect(got.whereType<DressEvent>().single.got, [d]);
  });

  test('꾸미기는 수입 · 에너지 · 매력을 바꾸지 않는다', () {
    final g = load(fresh(), {'level': 36});
    final before = (g.incomePerHour, g.energyCap, g.decorScore);
    g.wearDress(DressKind.set, 'wood');
    g.wearDress(DressKind.ring, 'vine');
    expect((g.incomePerHour, g.energyCap, g.decorScore), before);
  });

  group('공개 아이콘의 테두리', () {
    test('서버 규칙 24자 안에서 오가고, 예전 글도 그대로 읽는다', () {
      expect(Dress.ringCode.length, Dress.of(DressKind.ring).length);
      expect(Dress.ringCode.values.toSet().length, Dress.ringCode.length);
      for (final f in Friends.all) {
        for (final o in ['', for (final o in Outfits.all) o.id]) {
          final face = o.isEmpty ? f.id : '${f.id}:$o';
          for (final r in Dress.ringCode.keys) {
            final raw = avatarWithRing(face, r);
            expect(raw.length, lessThanOrEqualTo(24), reason: raw);
            expect((safeAvatar(raw), avatarRing(raw)), (face, r));
          }
          expect((safeAvatar(face), avatarRing(face)), (face, null));
        }
      }
    });

    test('프로필을 쓰고 읽어도 얼굴과 테두리가 남는다', () {
      final p = SocialProfile.fromMap('u', {'avatar': 'dubu:winter:b'});
      expect((p.avatar, p.ring), ('dubu:winter', 'blossom'));
      expect(p.toMap()['avatar'], 'dubu:winter:b');
      expect(p.copyWith(avatar: 'bori').toMap()['avatar'], 'bori::b');
      final bad = SocialProfile.fromMap('u', {'avatar': 'dubu::?'});
      expect((bad.avatar, bad.ring), ('dubu', null));
    });
  });

  group('둘째 날에 열리는 메뉴 (D-447)', () {
    test('첫날에는 없고, 다음 날 첫 세트와 함께 열린다', () {
      final g = fresh()..tick(1);
      g.areaBest = 1;
      g.tick(1);
      expect(g.onInstallDay, isTrue);
      expect(g.friendsOpen, isFalse);
      expect(g.dress, isEmpty);
      now = now.add(const Duration(days: 1));
      g.tick(1);
      expect(g.friendsOpen, isTrue);
      expect(g.dress, {'set:flower'});
      final n = g.mail.length;
      g.tick(1);
      expect(g.dress, {'set:flower'});
      expect(g.mail.length, n);
    });

    test('첫 앞마당을 꾸미는 동안에는 세트를 주지 않는다', () {
      final g = fresh()..tick(1);
      now = now.add(const Duration(days: 1));
      g.tick(1);
      expect(g.inFirstYard, isTrue);
      expect(g.friendsOpen, isTrue);
      expect(g.dress, isEmpty);
    });

    test('초대로 온 사람은 첫날에도 친구 메뉴가 보인다', () {
      final g = fresh()..tick(1);
      expect(g.friendsOpen, isFalse);
      expect(g.acceptInvite('u1', 'A'), isTrue);
      expect(g.friendsOpen, isTrue);
    });
  });

  group('패스 한정 카드', () {
    tearDown(() => EventPass.debugEvent = null);

    test('달마다 황금 · 10칸 황금 · 20칸 무지개, 서로 다른 카드', () {
      for (final e in EventPass.events) {
        final c = PhotoCards.passCards(e);
        expect([for (final x in c) x.$1], [0, 10, 20]);
        expect(
          [for (final x in c) x.$2.grade],
          [CardGrade.gold, CardGrade.gold, CardGrade.rainbow],
        );
        expect({for (final x in c) x.$2.scene}.length, 3);
      }
    });

    test('업데이트 전에 산 사람도 빠진 카드를 받는다', () {
      final jan = EventPass.byId('onsen')!;
      final cards = [for (final c in PhotoCards.passCards(jan)) c.$2.key];
      EventPass.debugEvent = jan;
      final g = load(fresh(), {'level': 20})..currentArea = 2;
      expect(g.currentEvent, jan);
      g.grantEventPass();
      g.eventStep = 20;
      g.claimEventStep(9, premium: true);
      g.cards.clear();
      final h = load(g);
      expect(h.cards.keys.toSet(), {cards[0], cards[1]});
      expect(load(h).cards[cards[0]], 1);
    });

    test('칸을 받을 때 카드가 오고, 안 받고 끝나도 한 번에 챙겨 준다', () {
      final feb = EventPass.byId('cocoa')!;
      final cards = [for (final c in PhotoCards.passCards(feb)) c.$2.key];
      EventPass.debugEvent = feb;
      final g = load(fresh(), {'level': 20})..currentArea = 2;
      expect(g.currentEvent, feb);
      g.grantEventPass();
      expect(g.cards.keys.toSet().intersection(cards.toSet()), {cards[0]});
      g.eventStep = 20;
      expect(g.claimEventStep(9, premium: true), isNotNull);
      expect(g.claimEventStep(9, premium: true), isNull);
      expect(g.cards[cards[1]], 1);
      EventPass.debugEvent = null;
      now = DateTime(2027, 3, 2, 10);
      g.currentEvent; // 달이 바뀌어 남은 칸을 정리한다
      expect([for (final k in cards) g.cards[k]], [1, 1, 1]);
    });
  });
}
