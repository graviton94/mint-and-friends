// 여행 수첩 보상 (D-395) · 내일 선물 (D-396).
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/ui/explain_ui.dart';
import 'package:mint_and_friends/ui/tomorrow_ui.dart';
import 'package:mint_and_friends/ui/trip_ui.dart';
import 'package:mint_and_friends/ui/widgets/why_tap.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GameState trips() => GameState()
    ..tutorial = 99
    ..level = 30
    ..renewCount = 4
    ..areaBest = 5
    ..friends.addAll(['bori', 'dubu', 'kwak', 'nabi']);

  test('수첩: 3명이면 다이아 5, 같은 친구가 다른 옷으로 가도 한 명', () {
    final g = trips();
    final d = g.tripDests.first.id;
    g.tripBook.addAll(['bori||$d', 'bori|winter|$d', 'dubu||$d']);
    expect(g.tripBeen(d), {'bori', 'dubu'});
    expect(g.tripBookReady(d), isFalse);
    expect(g.claimTripBook(d), 0);
    g.tripBook.add('nabi|pajama|$d'); // 예전에 다녀온 기록도 그대로 센다
    expect(g.tripBookDot, isTrue);
    expect(g.tripDot, isTrue);
    final gems = g.gems;
    expect(g.claimTripBook(d), 5);
    expect(g.gems, gems + 5);
    expect(g.claimTripBook(d), 0); // 한 번만
    expect(g.tripBookNext(d), (6, 10));
    // 저장하고 불러와도 다시 받지 못한다
    final h = GameState()
      ..loadJson(jsonDecode(jsonEncode(g.toJson())) as Map<String, dynamic>);
    expect(h.tripBookReady(d), isFalse);
    expect(h.tripBookNext(d), (6, 10));
  });

  test('수첩: 열 명을 다 모으면 한 곳에서 다이아 30, 그 뒤엔 없음', () {
    final g = trips();
    final d = g.tripDests.first.id;
    g.tripBook.addAll([for (final f in Friends.all.take(10)) '${f.id}||$d']);
    var sum = 0;
    while (g.tripBookReady(d)) {
      sum += g.claimTripBook(d);
    }
    expect(sum, 30);
    expect(g.tripBookNext(d), isNull);
  });

  GameState newbie(int day) => GameState()
    ..tutorial = 99
    ..stats[Stat.daysPlayed] = day
    ..stats[Stat.spawns] = 20
    ..placed = {0};

  test('내일 선물: 1 · 2일째만, 실제로 올 선물과 같다', () {
    expect(newbie(1).tomorrowGift?.gems, Beginner.day2.gems);
    expect(newbie(2).tomorrowGift?.gems, Beginner.day3.gems);
    expect(newbie(3).tomorrowGift, isNull);
    // 첫 장식 전에는 조용히
    expect((newbie(1)..placed = {}).tomorrowGift, isNull);
    // 바구니를 거의 안 누른 사람에게는 선물이 안 오니 약속하지 않는다
    expect((newbie(1)..stats[Stat.spawns] = 3).tomorrowGift, isNull);
  });

  test('곧 만날 친구: 첫 정원이면 세이지, 만났으면 다음 정원 친구', () {
    final g = newbie(1);
    expect(g.nextFriendDue?.id, 'dubu');
    g.friends.add('dubu');
    expect(g.nextFriendDue?.id, 'kwak');
  });

  test('인사는 하루 한 번, 쪽지함 점은 열면 꺼진다', () {
    final g = newbie(1);
    expect(g.takeGoodbye(), isTrue);
    expect(g.takeGoodbye(), isFalse);
    expect(g.tomorrowMailNew, isTrue);
    g.seenTomorrowMail();
    expect(g.tomorrowMailNew, isFalse);
    g.stats[Stat.daysPlayed] = 2;
    expect(g.takeGoodbye(), isTrue);
    expect(g.tomorrowMailNew, isTrue);
  });

  // 줄바꿈용 숨은 글자(U+2060)를 빼고 찾는다
  String plain(String t) =>
      t.replaceAll(RegExp('[\u200b\u2060]'), '').replaceAll('\u00a0', ' ');
  Finder label(String key) => find.byWidgetPredicate(
    (w) =>
        w is RichText && plain(w.text.toPlainText()).contains(plain(tr(key))),
  );

  Future<void> open(WidgetTester t, void Function(BuildContext) go) async {
    await t.runAsync(() async {
      await L10n.instance.init();
      await L10n.instance.setLanguage('ko');
    });
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (c) =>
                TextButton(onPressed: () => go(c), child: const Text('go')),
          ),
        ),
      ),
    );
    await t.tap(find.text('go'));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('여행 창: 설명은 처음 한 번만 저절로', (t) async {
    final g = trips();
    await open(t, (c) => showTripSheet(c, g));
    expect(label('ex.ok'), findsWidgets);
    await t.pumpWidget(const SizedBox());
    await open(t, (c) => showTripSheet(c, g));
    expect(label('ex.ok'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('새 기능 소개로 봤으면 여행 창에서 또 뜨지 않는다', (t) async {
    final g = trips();
    await open(t, (c) => showTripNotice(c, g));
    expect(label('trip.noticeGo'), findsWidgets);
    expect(g.tipsSeen, contains(Explain.trip.tip));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('내일 봐! 를 누르면 나간다, 더 놀래는 남는다', (t) async {
    for (final (k, want) in [('bye', true), ('stay', false)]) {
      bool? got;
      await open(
        t,
        (c) async => got = await showTomorrow(c, newbie(1), 'back'),
      );
      await t.tap(label('tomorrow.$k').first);
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 400));
      expect(got, want, reason: k);
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('물음표 말풍선은 누를 때까지 남는다', (t) async {
    await open(t, (_) {});
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: HintLabel(hint: 'long hint', child: Text('word')),
          ),
        ),
      ),
    );
    final hint = find.textContaining('long hint', findRichText: true);
    await t.tap(find.text('word'));
    await t.pump(const Duration(milliseconds: 300));
    expect(hint, findsWidgets);
    await t.pump(const Duration(seconds: 20));
    expect(hint, findsWidgets);
    await t.tapAt(const Offset(10, 10));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    expect(hint, findsNothing);
  });
}
