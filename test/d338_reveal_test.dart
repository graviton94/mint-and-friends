import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/game/photo_cards.dart';
import 'package:mint_and_friends/game/trips.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/ui/reveal_ui.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/widgets/design_width.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 여행 가방 열기 · 사진 카드 카드 뒤집기 (D-338): 6개 언어 × 세 화면에서 끝까지 진행되고, 넘치지 않고, 닫힌다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<BuildContext> open(WidgetTester t, String lang, Size size) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      await L10n.instance.init();
      await L10n.instance.setLanguage(lang);
    });
    late BuildContext ctx;
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        builder: (c, child) => DesignWidth(child: child!),
        home: Builder(
          builder: (c) {
            ctx = c;
            return const Scaffold();
          },
        ),
      ),
    );
    return ctx;
  }

  // 한국어는 낱말이 안 끊기게 보이지 않는 글자가 끼어 있다
  Finder shown(String text) {
    String bare(String s) => s.replaceAll(RegExp('[\u2060\u200B\uFEFF]'), '');
    return find.byWidgetPredicate(
      (w) => w is RichText && bare(w.text.toPlainText()) == bare(text),
    );
  }

  Future<void> run(WidgetTester t, int ms) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  const posts = [
    Postcard('kwak', 'swim', true),
    Postcard('nabi', 'pajama', true),
    Postcard('gomi', '', true),
    Postcard('mint', '', true),
  ];
  Trip trip(String friend, String dest) => Trip(
    friend: friend,
    look: '',
    dest: dest,
    start: DateTime(2026, 12, 23),
    cost: 10,
    reward: const TripReward(coins: 1.23e15, postcards: 1),
    first: true,
    popular: true,
  );

  for (final lang in L10n.supported.keys) {
    for (final size in const [Size(320, 640), Size(360, 800), Size(412, 915)]) {
      testWidgets('가방 열기 $lang ${size.width.toInt()}x${size.height.toInt()}', (
        t,
      ) async {
        final ctx = await open(t, lang, size);
        var closed = false;
        final r = TripResult(
          trip: trip('kwak', 'pond'),
          got: const TripReward(coins: 1.23e15, gems: 3, postcards: 2),
          firstRecorded: true,
          postcardsNow: 3,
        );
        showTripReturn(ctx, r, posts.sublist(0, 3)).then((_) => closed = true);
        await run(t, 1400);
        expect(shown(tr('trip.openBag')), findsOneWidget);
        await t.tapAt(Offset(size.width / 2, size.height / 2));
        await run(t, 6500);
        expect(t.takeException(), isNull);
        await t.tap(find.byType(FilledButton));
        await run(t, 600);
        expect(closed, isTrue);
      });

      testWidgets('카드 뒤집기 $lang ${size.width.toInt()}x${size.height.toInt()}', (
        t,
      ) async {
        final ctx = await open(t, lang, size);
        for (final g in [CardGrade.normal, CardGrade.rainbow]) {
          var closed = false;
          final c = PhotoCard(
            'kwak',
            'winter',
            'snow_village',
            g,
            CardEffect.coins,
            pose: 'wave',
          );
          showCardOpening(
            ctx,
            c,
            owned: {c.key: 1},
            used: g == CardGrade.normal ? posts : const [],
            dest: g == CardGrade.normal ? 'pond' : null,
            onAlbum: () {},
          ).then((_) => closed = true);
          await run(t, g == CardGrade.normal ? 3700 : 800);
          expect(shown(tr('card.flip')), findsOneWidget);
          await t.tapAt(Offset(size.width / 2, size.height * 0.37));
          await run(t, 3200);
          expect(t.takeException(), isNull);
          await t.tap(find.byType(FilledButton));
          await run(t, 600);
          expect(closed, isTrue);
        }
      });
    }
  }

  testWidgets('서두르면 눌러서 건너뛴다', (t) async {
    final ctx = await open(t, 'ko', const Size(360, 800));
    final r = TripResult(
      trip: trip('nabi', 'pond'),
      got: const TripReward(energy: 40, postcards: 1),
      postcardsNow: 1,
    );
    showTripReturn(ctx, r, posts.sublist(0, 1));
    await run(t, 300);
    await t.tapAt(const Offset(180, 400)); // 들어오는 중 → 바로 서 있기
    await t.pump();
    await t.tapAt(const Offset(180, 400)); // 가방 열기
    await run(t, 800);
    await t.tapAt(const Offset(180, 400)); // 선물 건너뛰기
    await run(t, 200);
    await t.tapAt(const Offset(180, 400)); // 엽서 건너뛰기
    await run(t, 500);
    expect(find.byType(FilledButton), findsOneWidget);
  });

  testWidgets('뒤로 가기로 닫아도 결과는 그대로 (이미 저장됨)', (t) async {
    final ctx = await open(t, 'ko', const Size(360, 800));
    var closed = false;
    const c = PhotoCard('nabi', '', 'pond', CardGrade.gold, CardEffect.coins);
    showCardOpening(ctx, c, owned: {c.key: 1}).then((_) => closed = true);
    await run(t, 500);
    await t.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.navigation.name,
      SystemChannels.navigation.codec.encodeMethodCall(
        const MethodCall('popRoute'),
      ),
      (_) {},
    );
    await run(t, 600);
    expect(closed, isTrue);
  });
}
