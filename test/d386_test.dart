import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/event_garden.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/i18n/names.dart';
import 'package:mint_and_friends/services/ads_service.dart';
import 'package:mint_and_friends/services/billing_service.dart';
import 'package:mint_and_friends/services/social_service.dart';
import 'package:mint_and_friends/ui/decor_ui.dart';
import 'package:mint_and_friends/ui/field_ui.dart';
import 'package:mint_and_friends/ui/home_screen.dart';
import 'package:mint_and_friends/ui/social_ui.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/widgets/confetti.dart';
import 'package:mint_and_friends/ui/widgets/frame_box.dart';
import 'package:mint_and_friends/ui/widgets/settings_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'social_test.dart' show FakeBackend;

class _Ads extends AdsService {
  _Ads() : super(isAdFree: () => false);
  Completer<void>? open;
  int shown = 0;
  @override
  Future<void> maybeShowInterstitial() {
    shown++;
    return (open = Completer<void>()).future;
  }
}

/// 졸업 정원 칸을 모르는 옛 규칙의 서버.
class _OldRules extends FakeBackend {
  @override
  Future<void> putProfile(
    String uid,
    Map<String, dynamic> data, {
    bool stampInvite = false,
    bool stampName = false,
  }) {
    if (data.containsKey('field')) {
      return Future.error(SocialException('failed'));
    }
    return super.putProfile(
      uid,
      data,
      stampInvite: stampInvite,
      stampName: stampName,
    );
  }
}

/// D-386: 구매 축하 순서 · 졸업 정원의 크기, 끌기, 꾸미기 버튼, 친구에게 보이기.
void main() {
  final now = DateTime(2026, 12, 30, 12);

  GameState graduated({int area = 0}) {
    final g = GameState(random: Random(5), clock: () => now)
      ..setTutorial(99)
      ..storyIntroSeen = true
      ..level = 21
      ..coins = 500
      ..renewCount = 2
      ..areaBest = 4
      ..currentArea = area
      ..boostTrialOffered = true;
    g.stats[Stat.daysPlayed] = 30;
    g.claimCheckIn();
    g.friends.addAll(['bori', 'dubu', 'kwak']);
    g.tipsSeen.addAll(['upGuide', 'upgrades', 'boost']);
    g.markFieldIntroSeen();
    g.markTripNotice();
    g.eventStorySeen.addAll([
      'scrap',
      for (var i = 0; i < 13; i++) 'meet:$i',
      for (final a in Garden.areas)
        for (final n in [1, 2]) 'mid:${a.id}:$n',
    ]);
    return g;
  }

  Finder says(String s) => find.byWidgetPredicate((w) {
    final t = switch (w) {
      Text(:final data, :final textSpan) => data ?? textSpan?.toPlainText(),
      RichText(:final text) => text.toPlainText(),
      _ => null,
    };
    return t != null && t.replaceAll('\u2060', '').contains(s);
  });
  final thanks = find.byType(DecorStage);
  final talk = find.byWidgetPredicate((w) => '${w.runtimeType}' == '_TalkView');

  Future<void> init(WidgetTester t) async {
    SharedPreferences.setMockInitialValues({'tutorial_v1': 99});
    await t.runAsync(() async {
      await L10n.instance.init();
      await L10n.instance.setLanguage('ko');
      await Art.init();
    });
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
  }

  Future<void> pumps(WidgetTester t, int n) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
  }

  /// 장식 보여 주기는 진짜 시계로 잰다.
  Future<void> live(WidgetTester t, int ms) async {
    for (var i = 0; i < ms ~/ 200; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await t.pump(const Duration(milliseconds: 200));
    }
  }

  Future<_Ads> home(WidgetTester t, GameState g) async {
    await init(t);
    final ads = _Ads();
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: HomeScreen(
          key: UniqueKey(),
          game: g,
          ads: ads,
          billing: BillingService(),
          openSettings: (_) {},
        ),
      ),
    );
    await pumps(t, 4);
    return ads;
  }

  Future<void> end(WidgetTester t) async {
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 60));
  }

  testWidgets('구매 축하: 광고가 닫힌 뒤에 창이 뜬다', (t) async {
    final g = graduated()..stars = 900;
    g.renewCount = 1; // 다시 꾸미는 정원은 창을 쉰다 (D-404)
    g.areaBest = 1;
    g.placed = {0, 1};
    final ads = await home(t, g);
    expect(g.placeDecor(2), isTrue);
    await live(t, 2400);
    expect(ads.shown, 1);
    expect(thanks, findsNothing, reason: '광고를 보는 동안');
    ads.open!.complete();
    await live(t, 1000);
    expect(thanks, findsOneWidget);
    final d = Garden.areaAt(0).decor[2];
    expect(says(decorName(d)), findsWidgets);
    // 정원 이름표처럼 랜드마크까지 센다 (D-426)
    expect(says('3/9'), findsWidgets);
    await t.tap(says(tr('common.ok')).hitTestable().first);
    await live(t, 400);
    expect(thanks, findsNothing);
    await end(t);
  });

  testWidgets('구매 축하: 광고 → 이야기 장면 → 축하 창', (t) async {
    final g = graduated()..stars = 900;
    g.eventStorySeen.remove('scrap');
    g.eventStorySeen.remove('meet:1');
    g.friends.remove('dubu');
    g.renewCount = 1;
    g.areaBest = 1; // 첫 정원을 꾸미는 동안에는 전면 광고가 없다 (D-390)
    g.placed = {0};
    final ads = await home(t, g);
    expect(g.placeDecor(1), isTrue); // 세이지를 만난다
    expect(g.friends, contains('dubu'));
    await live(t, 2600);
    expect(ads.shown, 1);
    expect(talk, findsNothing, reason: '광고가 먼저');
    ads.open!.complete();
    await live(t, 2000);
    expect(talk, findsOneWidget);
    expect(thanks, findsNothing, reason: '장면이 먼저');
    await t.tap(says(tr('story.skip')).hitTestable().first);
    await live(t, 1600);
    await t.tap(says('어서 와').hitTestable().last); // 장면 끝의 버튼
    await live(t, 1200);
    expect(talk, findsNothing);
    await live(t, 1000);
    expect(thanks, findsOneWidget);
    await end(t);
  });

  testWidgets('다시 꾸미는 정원 (D-404): 장식마다 창도 전면 광고도 없다', (t) async {
    final g = graduated()..stars = 900;
    g.renewCount = 2;
    g.areaBest = 4;
    g.currentArea = 0;
    g.placed = {0, 1};
    expect(g.revisitArea, isTrue);
    final ads = await home(t, g);
    expect(g.placeDecor(2), isTrue);
    await live(t, 5000);
    expect(thanks, findsNothing);
    expect(ads.shown, 0);
    // 첫 정원을 지나면 광고는 원래대로, 창은 여전히 없다
    g.currentArea = 1;
    expect(g.placeDecor(3), isTrue);
    await live(t, 5000);
    expect(ads.shown, 1);
    ads.open!.complete();
    await live(t, 2000);
    expect(thanks, findsNothing);
    await end(t);
  });

  testWidgets('한 번에 놓기도 같은 순서로 한 창에', (t) async {
    final g = graduated()..stars = 60;
    g.renewCount = 1; // 다시 꾸미는 정원은 창을 쉰다 (D-404)
    g.areaBest = 1;
    g.placed = {0, 1};
    g.stars = [for (var i = 2; i < 5; i++) g.decorCost(i)]
        .fold(0, (a, b) => a + b);
    final n = g.bulkDecorPlan.length;
    expect(n, greaterThan(1));
    expect(n, lessThan(6));
    final ads = await home(t, g);
    g.placeAllDecor();
    await live(t, 2400);
    expect(ads.shown, 1);
    expect(thanks, findsNothing);
    ads.open!.complete();
    await live(t, 1000);
    expect(says(tr('decorBulk.title', {'n': n})), findsWidgets);
    await end(t);
  });

  testWidgets('졸업 정원의 꾸미기: 살 수 있는 새 장식이 있으면 옮겨 갈지 묻는다', (t) async {
    final g = graduated()
      ..stars = 900
      ..setShowcase(FieldGarden.view);
    final r = g.decorReady!;
    expect(r.area, g.currentArea);
    await home(t, g);
    Future<void> tapDecorate() async {
      await t.tap(says(tr('menu.decorate')).hitTestable().first);
      await pumps(t, 5);
    }

    await tapDecorate();
    expect(find.byType(FieldEditor), findsNothing);
    final name = decorName(Garden.areaAt(r.area).decor[r.slot]);
    expect(says('구매 가능해요'), findsWidgets);
    expect(says('으로'), findsWidgets);
    // 졸업 정원 꾸미기도 그대로 고를 수 있다
    await t.tap(says(tr('decor.readyNo')).hitTestable().first);
    await pumps(t, 6);
    expect(find.byType(FieldEditor), findsOneWidget);
    Navigator.of(t.element(find.byType(FieldEditor))).pop();
    await pumps(t, 12);
    await tapDecorate();
    await t.tap(says(tr('decor.readyYes')).hitTestable().first);
    await pumps(t, 6);
    expect(find.byType(FieldEditor), findsNothing);
    expect(says(name).hitTestable(), findsWidgets);
    await end(t);

    // 별이 모자라면 바로 졸업 정원 꾸미기
    final g2 = graduated()
      ..stars = 0
      ..setShowcase(FieldGarden.view);
    expect(g2.decorReady, isNull);
  });

  testWidgets('졸업 정원: 끄는 동안에는 게임을 건드리지 않고, 놓을 때 한 번 적는다', (t) async {
    await init(t);
    final g = graduated(area: 3);
    final o = g.fieldCatalog.first;
    g.fieldAdd(o);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: FieldEditor(game: g),
      ),
    );
    await pumps(t, 4);
    var told = 0;
    g.addListener(() => told++);
    final piece = find.byKey(ValueKey('field-${o.key}'));
    final from = (g.field[0].x, g.field[0].y);
    final before = t.getCenter(piece.first);
    final hold = await t.startGesture(before);
    for (var i = 0; i < 20; i++) {
      await hold.moveBy(const Offset(4, 0));
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(told, 0);
    expect(t.getCenter(piece.first).dx, greaterThan(before.dx + 40));
    expect(find.byKey(const ValueKey('field-size')), findsNothing);
    await hold.up();
    await t.pump();
    expect(told, 1);
    expect(g.field[0].x, greaterThan(from.$1 + 0.1));
    expect(g.field[0].y, closeTo(from.$2, 0.001));

    // 크기 막대: 끝까지 밀면 가장 크게, 바닥 자리는 그대로
    final bar = find.byKey(const ValueKey('field-size'));
    expect(bar, findsOneWidget);
    final size = t.getSize(piece.first), foot = g.field[0].y;
    await t.drag(find.byType(GameSlider), const Offset(300, 0));
    await pumps(t, 2);
    expect(g.field[0].scale, FieldGarden.maxScale);
    expect(g.field[0].y, foot);
    expect(t.getSize(piece.first).width, greaterThan(size.width * 1.5));
    await end(t);
  });

  test('크기 저장 · 불러오기, 예전 저장은 원래 크기', () {
    final g = graduated(area: 3);
    g.fieldAdd(g.fieldCatalog[0]);
    g.fieldAdd(g.fieldCatalog[1]);
    expect(g.field[0].toJson().length, 4);
    g.fieldResize(0, 9);
    expect(g.field[0].scale, FieldGarden.maxScale);
    g.landmarks[0] = 3;
    g.setFieldLandmark(0);
    g.fieldResize(-1, 0.1);
    expect(g.fieldLandmarkScale, FieldGarden.lmMinScale);
    final h = GameState()..loadJson(g.toJson());
    expect(h.field[0].scale, FieldGarden.maxScale);
    expect(h.field[1].scale, 1);
    expect(h.fieldLandmarkScale, FieldGarden.lmMinScale);
    expect(h.fieldArea.decor[0].scale, FieldGarden.maxScale);
    expect(FieldPiece.fromJson(['d:0:1', 0, .5, .5])!.scale, 1);
  });

  test('친구에게 보이는 졸업 정원: 그대로 옮기고, 이상한 값은 버린다', () {
    final g = graduated(area: 3);
    for (final o in g.fieldCatalog.take(20)) {
      g.fieldAdd(o);
    }
    g.fieldMove(2, 0.2, 0.9);
    g.fieldResize(2, 1.4);
    g.landmarks[1] = 4;
    g.setFieldLandmark(1);
    g.fieldResize(-1, 1.2);
    g.setFieldBg(Garden.areaAt(2).id);
    final text = g.fieldShare;
    expect(text.length, lessThan(700));
    expect(RegExp(r'^[A-Za-z0-9_:;,-]{0,700}$').hasMatch(text), isTrue);
    final v = GameState();
    expect(v.loadFieldShare(text), isTrue);
    expect(v.field.length, FieldGarden.maxPieces);
    for (var i = 0; i < v.field.length; i++) {
      expect(v.field[i].key, g.field[i].key);
      expect(v.field[i].x, closeTo(g.field[i].x, 0.001));
      expect(v.field[i].scale, g.field[i].scale);
    }
    expect(v.fieldArea.id, g.fieldArea.id);
    expect(v.fieldLandmark, 1);
    expect(v.landmarkLook(1), 4);
    expect(v.fieldArea.landmarkScale, 1.2);

    for (final bad in [
      '',
      ';',
      'nowhere;;d:0:99,0,1,1,1',
      'yard;x,y;souv,1;d:-1:0,0,500,500,100;d:0:1,99,500,500,100',
      'yard;9999,1,500,500,100;d:0:1,0,a,b,c',
      'x' * 900,
    ]) {
      final b = GameState();
      expect(b.loadFieldShare(bad), isFalse, reason: bad);
      expect(b.fieldArea.decor, isEmpty);
    }
    final far = GameState()..loadFieldShare('yard;;d:0:1,0,99999,-99999,99999');
    expect(far.field.single.x, FieldGarden.maxX);
    expect(far.field.single.scale, FieldGarden.maxScale);
    // 아직 안 연 사람은 아무것도 보내지 않는다
    expect(GameState().fieldShare, '');
  });

  test('대표 정원: 고른 정원을 친구에게 그대로, 이상한 값은 버린다', () {
    GameState read(String text, {int area = 3}) => GameState()
      ..currentArea = area
      ..loadFieldShare(text);
    final g = graduated(area: 3)..fieldAdd(graduated(area: 3).fieldCatalog[0]);
    expect(g.fieldShare, isNot(startsWith('h,')));
    g.setShowcase(FieldGarden.view);
    expect(read(g.fieldShare).showcaseArea, FieldGarden.view);
    expect(read(g.fieldShare).field, hasLength(1));
    // 지난 구역: 장식 디자인 · 랜드마크까지
    g.decorStyle['1:4'] = 2;
    g.landmarks[1] = 3;
    g.setShowcase(1);
    final past = read(g.fieldShare);
    expect(past.showcaseArea, 1);
    expect(past.styleOf(1, 4), 2);
    expect(past.landmarkLevel(1), greaterThanOrEqualTo(3));
    expect(past.field, hasLength(1));
    // 이벤트 정원
    final ev = EventGardens.all.first;
    g.eventGardens[ev.event] = {0, 5};
    g.setShowcase(ev.view);
    final e = read(g.fieldShare);
    expect(e.showcaseArea, ev.view);
    expect(e.eventPlaced(ev.event), {0, 5});
    expect(RegExp(r'^[A-Za-z0-9_:;,-]{0,700}$').hasMatch(g.fieldShare), isTrue);
    for (final bad in [
      'h,9,00000000,0;',
      'h,x,0,0;',
      'h,1,--------,0;',
      'h,1;',
      'h,2000,,0;',
      'h,-1,0,0;',
    ]) {
      expect(read(bad).showcaseArea, isNull, reason: bad);
    }
  });

  Future<SocialService> social(FakeBackend b) async {
    SocialConfig.writeGap = Duration.zero;
    SharedPreferences.setMockInitialValues({});
    final s = SocialService(
      prefs: await SharedPreferences.getInstance(),
      uid: () => 'me',
      backend: b,
      random: Random(1),
    );
    return s;
  }

  test('프로필: 졸업 정원을 함께 올리고, 서버가 그 칸을 모르면 나머지는 올린다', () async {
    final g = graduated(area: 3)..fieldAdd(graduated(area: 3).fieldCatalog[0]);
    final b = FakeBackend();
    await (await social(b)).refresh(g, force: true);
    expect(b.profiles['me']!['field'], g.fieldShare);
    final plain = FakeBackend();
    await (await social(plain)).refresh(GameState(), force: true);
    expect(plain.profiles['me']!.containsKey('field'), isFalse);
    final old = _OldRules();
    await (await social(old)).refresh(g, force: true);
    expect(old.profiles['me']!['level'], 21);
    expect(old.profiles['me']!.containsKey('field'), isFalse);
  });

  testWidgets('친구 정원 구경: 대표 정원부터, 작은 그림으로 다른 정원', (t) async {
    await init(t);
    final g = graduated(area: 3);
    for (final o in g.fieldCatalog.take(4)) {
      g.fieldAdd(o);
    }
    g.setShowcase(FieldGarden.view);
    final s = await social(FakeBackend());
    final p = SocialProfile.ofGame(
      'you',
      g,
      name: '친구',
      code: 'ABCDEFGH',
      avatar: 'bori',
    );
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () =>
                  showVisitSheet(c, s, GameState(), SocialFriend('you', p)),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('go'));
    await pumps(t, 5);
    expect(find.byKey(const ValueKey('visit-2000')), findsOneWidget);
    await t.tap(says(areaName(Garden.areaAt(2))).hitTestable().last);
    await pumps(t, 3);
    expect(find.byKey(const ValueKey('visit-2')), findsOneWidget);
    expect(says(tr('field.title')), findsWidgets);
    await end(t);
  });

  // D-388: 화면 맨 위에 놓여 터지는 순간이 화면 밖이었다
  testWidgets('축하 창의 꽃가루는 창 위쪽에서 터진다', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: const GameDialog(
          banner: 'gold',
          title: Text('축하해요'),
          content: Text('선물'),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));
    final box = t.getRect(find.byType(ConfettiBurst));
    final title = t.getRect(
      find.byWidgetPredicate(
        (w) =>
            w is Text &&
            (w.data ?? w.textSpan?.toPlainText() ?? '').replaceAll(
                  '\u2060',
                  '',
                ) ==
                '축하해요',
      ),
    );
    expect(box.center.dx, closeTo(180, 1));
    expect(box.bottom, lessThan(title.top));
    expect(title.top - box.bottom, lessThan(140));
    await t.pumpWidget(const SizedBox());
  });
}
