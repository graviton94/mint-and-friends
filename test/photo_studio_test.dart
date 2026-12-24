import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/event_garden.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/ui/photo_studio.dart';
import 'package:mint_and_friends/ui/share_card.dart';
import 'package:mint_and_friends/ui/sheets.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/widgets/frame_box.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 친구 사진관 (1.3.0): 고를 수 있는 것은 가진 것, 화면에서 놓은 그대로 사진이 나온다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  GameState garden() {
    final g = GameState(
      random: Random(5),
      clock: () => DateTime(2026, 12, 24, 12),
    )..level = 20;
    g.currentArea = 2;
    g.areaBest = 2;
    g.placed = {0, 1, 2};
    g.gems = 500;
    g.friends.addAll(['bori', 'dubu', 'kwak', 'nabi', 'dotori']);
    g.ownedOutfits.addAll({'bori:winter', 'dubu:pajama'});
    g.outfits['bori'] = 'winter';
    return g;
  }

  Future<void> load(WidgetTester t, [String lang = 'ko']) =>
      t.runAsync(() async {
        SharedPreferences.setMockInitialValues({});
        await L10n.instance.init();
        await L10n.instance.setLanguage(lang);
        await Art.init();
      });

  Future<PhotoStudioState> open(
    WidgetTester t,
    GameState g, {
    int? area,
    Size size = const Size(360, 800),
    String lang = 'ko',
  }) async {
    await load(t, lang);
    t.view.physicalSize = size * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: PhotoStudio(game: g, area: area),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));
    return t.state<PhotoStudioState>(find.byType(PhotoStudio));
  }

  ScrollPosition row(WidgetTester t) => t
      .state<ScrollableState>(
        find.descendant(
          of: find.byType(PhotoStudio),
          matching: find.byType(Scrollable),
        ),
      )
      .position;

  /// 고르기 줄은 보이는 칸만 만든다: 없으면 처음부터 밀어 찾는다.
  Future<void> tap(WidgetTester t, String key) async {
    final f = find.byKey(ValueKey(key));
    if (f.evaluate().isEmpty) {
      final p = row(t);
      for (var x = 0.0; f.evaluate().isEmpty; x += 80) {
        expect(x, lessThan(p.maxScrollExtent + 80), reason: '$key 없음');
        p.jumpTo(min(x, p.maxScrollExtent));
        await t.pump();
      }
    }
    await t.ensureVisible(f);
    await t.pump(const Duration(milliseconds: 50));
    await t.tap(f);
    await t.pump(const Duration(milliseconds: 300));
  }

  /// 찰칵을 누르고 사진 창이 그려질 때까지.
  Future<void> shoot(WidgetTester t) async {
    await t.tap(find.byKey(const ValueKey('studio-shoot')));
    for (var i = 0; i < 20; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 60)),
      );
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(GameDialog), findsOneWidget);
  }

  /// 아이콘이 섞인 글까지 찾는다.
  Finder says(String text) => find.byWidgetPredicate(
    (w) =>
        w is RichText &&
        w.text
            .toPlainText(includePlaceholders: false)
            .replaceAll('\u2060', '')
            .contains(text),
  );

  void mock(
    WidgetTester t,
    String channel,
    Future<Object?>? Function(MethodCall c) f,
  ) {
    final m = t.binding.defaultBinaryMessenger;
    m.setMockMethodCallHandler(MethodChannel(channel), f);
    addTearDown(() => m.setMockMethodCallHandler(MethodChannel(channel), null));
  }

  testWidgets('배경은 가 본 정원과 받은 기념품만', (t) async {
    await load(t);
    final g = garden();
    expect(
      [for (final b in studioBackgrounds(g)) b.$1],
      [for (var a = 2; a >= 0; a--) Garden.areaAt(a).id],
    );
    // 재단장하면 이번에 안 닿은 정원은 풍경만 (장식 없이)
    g
      ..currentArea = 0
      ..placed = {0};
    final bgs = studioBackgrounds(g);
    expect(bgs.first, (Garden.areaAt(0).id, 0));
    expect(
      bgs.skip(1).map((b) => b.$2),
      everyElement(isNull),
      reason: '지난 회차 정원',
    );
    expect(bgs.map((b) => b.$1).toSet().length, bgs.length, reason: '겹침 없음');
    // 꾸민 이벤트 정원 · 5회차 기념품 사진관
    final ev = EventGardens.all.first;
    g.eventGardens[ev.event] = {0, 1};
    final studio = Renewal.keepsakes.firstWhere(
      (k) => k.kind == KeepsakeKind.background,
    );
    expect(studioBackgrounds(g), contains((ev.id, ev.view)));
    expect(studioBackgrounds(g).map((b) => b.$1), isNot(contains(studio.id)));
    g.renewCount = studio.done;
    g.keepsakes.add('k${studio.done}');
    expect(studioBackgrounds(g).map((b) => b.$1), contains(studio.id));
  });

  testWidgets('처음 사진: 보던 정원에 민트와 친구 둘이 입은 옷 그대로', (t) async {
    await load(t);
    final g = garden();
    final s = firstShot(g, area: 1);
    expect((s.bg, s.area), (Garden.areaAt(1).id, 1));
    expect(s.friends.length, 3);
    expect(s.friends.first.id, 'bori');
    expect(s.friends.first.outfit, 'winter');
    // 왼쪽 친구는 오른쪽을, 오른쪽 친구는 왼쪽을 본다
    expect(s.friends[1].faceRight, isTrue);
    expect(s.friends[2].faceRight, isFalse);
    // 옷마다 있는 자세만
    for (final f in s.friends) {
      expect(PhotoFriend.posesOf(f.id, f.outfit), contains(f.pose));
    }
  });

  testWidgets('친구는 셋까지: 넷째를 고르면 고른 친구와 자리를 바꾼다', (t) async {
    final g = garden();
    final st = await open(t, g);
    await tap(t, 'studio-tab-friends');
    final before = st.shot.friends.first;
    await tap(t, 'studio-friend-dotori');
    expect(st.shot.friends.length, PhotoShot.maxFriends);
    expect(st.shot.friends.map((f) => f.id), contains('dotori'));
    expect(st.shot.friends.map((f) => f.id), isNot(contains(before.id)));
    final now = st.shot.friends.firstWhere((f) => f.id == 'dotori');
    expect((now.x, now.y, now.size), (before.x, before.y, before.size));
    // 다시 누르면 빠진다
    await tap(t, 'studio-friend-dotori');
    expect(st.shot.friends.length, 2);
    // 모두 빼도 풍경 사진은 찍을 수 있고, 옷 탭은 친구부터 고르라고 한다
    for (final f in [...st.shot.friends]) {
      await tap(t, 'studio-friend-${f.id}');
    }
    expect(st.shot.friends, isEmpty);
    await tap(t, 'studio-tab-outfit');
    expect(find.byKey(const ValueKey('studio-shoot')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('끌면 옮겨지고 손잡이로 커진다. 빈 곳을 끌면 정원이 움직인다', (t) async {
    final g = garden();
    final st = await open(t, g);
    final f = st.shot.friends.first;
    final stage = t.getRect(find.byKey(const ValueKey('studio-stage')));
    final body = t.getRect(find.byKey(ValueKey('studio-${f.id}')));
    final (x0, y0, s0) = (f.x, f.y, f.size);
    await t.dragFrom(body.center, const Offset(-60, -40));
    await t.pump();
    expect(f.x, lessThan(x0 - 0.08));
    expect(f.y, lessThan(y0 - 0.05));
    await t.drag(
      find.byKey(const ValueKey('studio-size')),
      const Offset(40, 0),
      warnIfMissed: false,
    );
    await t.pump();
    expect(f.size, greaterThan(s0 + 0.03));
    final (x1, pan0) = (f.x, st.shot.pan);
    await t.dragFrom(
      stage.topCenter + const Offset(0, 20),
      const Offset(60, 0),
    );
    await t.pump();
    expect(st.shot.pan, lessThan(pan0));
    expect(f.x, x1);
    expect(t.takeException(), isNull);
  });

  testWidgets('안 가진 옷은 입혀만 보고 옷장으로. 사면 바로 찍을 수 있다', (t) async {
    final g = garden();
    final st = await open(t, g);
    await tap(t, 'studio-tab-outfit');
    // 가진 옷은 그대로 찰칵
    expect(find.byKey(const ValueKey('studio-shoot')), findsOneWidget);
    await tap(t, 'studio-outfit-pajama');
    final f = st.shot.friends.first;
    expect(f.outfit, 'pajama');
    expect(st.trying, f);
    expect(find.byKey(const ValueKey('studio-shoot')), findsNothing);
    // 입어보기만으로 다이아 · 옷장은 그대로
    expect((g.gems, g.outfitOf('bori')), (500, 'winter'));
    await tap(t, 'studio-own');
    expect(f.outfit, 'winter');
    expect(find.byKey(const ValueKey('studio-shoot')), findsOneWidget);
    await tap(t, 'studio-outfit-pajama');
    await tap(t, 'studio-wardrobe');
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(SheetFrame), findsOneWidget);
    expect(g.wearOutfit('bori', 'pajama'), StyleResult.ok);
    await t.pump(const Duration(milliseconds: 100));
    Navigator.of(t.element(find.byType(PhotoStudio))).pop();
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(st.trying, isNull);
    expect(find.byKey(const ValueKey('studio-shoot')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('옷을 바꿔 없는 자세가 되면 기본 자세로', (t) async {
    await load(t);
    final f = PhotoFriend('bori')..pose = 'camera';
    expect(PhotoFriend.posesOf('bori', null), contains('camera'));
    expect(PhotoFriend.posesOf('bori', 'winter'), isNot(contains('camera')));
    f.wear('winter');
    expect(f.pose, 'idle');
    expect(f.art.path, 'assets/art/friends/bori_winter_idle.webp');
  });

  testWidgets('모든 친구 · 옷 · 자세의 그림이 있다', (t) async {
    await load(t);
    for (final d in Friends.all) {
      if (!Art.friend(d).available) continue;
      for (final o in [null, for (final x in Art.outfitsFor(d)) x.id]) {
        for (final p in PhotoFriend.posesOf(d.id, o)) {
          expect(
            PhotoFriend.artOf(d.id, o, p).available,
            isTrue,
            reason: '${d.id} $o $p',
          );
        }
      }
    }
  });

  testWidgets('사진: 1080×1350, 놓은 자리에 그려지고 고리는 남지 않는다', (t) async {
    await load(t);
    final g = garden();
    await t.runAsync(() async {
      final shot = firstShot(g, area: 1);
      final a = await ShareCard.renderPhoto(
        shot: shot,
        game: g,
        code: 'K7MP24QX',
      );
      final img = await _decode(a);
      expect((img.width, img.height), (1080, 1350));
      // 친구를 옮기면 사진도 달라진다
      shot.friends.first.moveTo(0.3, 0.7);
      final b = await ShareCard.renderPhoto(
        shot: shot,
        game: g,
        code: 'K7MP24QX',
      );
      expect(b.length, isNot(a.length));
      // 친구 코드가 없어도 그려진다
      expect(
        (await ShareCard.renderPhoto(shot: shot, game: g)).length,
        greaterThan(1000),
      );
    });
  });

  testWidgets('찰칵: 사진 창에 저장과 자랑하기. 갤러리에 남기면 알려 준다', (t) async {
    final g = garden();
    await open(t, g);
    final saved = <String>[];
    mock(t, 'mint/gallery', (c) async {
      saved.add('${c.method}:${(c.arguments as Map)['name']}');
      return true;
    });
    final shared = <String>[];
    mock(t, 'dev.fluttercommunity.plus/share', (c) async {
      shared.add(c.method);
      return '';
    });
    await shoot(t);
    await t.tap(find.byKey(const ValueKey('studio-save')));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(saved.single, startsWith('save:mint_'));
    expect(shared, isEmpty);
    expect(find.byType(GameDialog), findsNothing);
    expect(says(tr('studio.saved')), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pump(const Duration(seconds: 6)); // 알림이 사라질 때까지
  });

  for (final (why, reply) in <(String, Future<Object?> Function())>[
    ('옛 기기라 못 남김', () async => false),
    ('저장 오류', () async => throw PlatformException(code: 'x')),
    ('답이 없음', () => Completer<Object?>().future),
  ]) {
    testWidgets('저장이 안 되면 말없이 공유창으로: $why', (t) async {
      final g = garden();
      await open(t, g);
      mock(t, 'mint/gallery', (_) => reply());
      final temp = Directory.systemTemp.createTempSync('studio');
      addTearDown(() => temp.deleteSync(recursive: true));
      mock(t, 'plugins.flutter.io/path_provider', (_) async => temp.path);
      final shared = <String>[];
      mock(t, 'dev.fluttercommunity.plus/share', (c) async {
        shared.add(c.method);
        return ''; // 닫기만 함
      });
      await shoot(t);
      await t.tap(find.byKey(const ValueKey('studio-save')));
      for (var i = 0; i < 24; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await t.pump(const Duration(seconds: 1));
      }
      expect(shared, hasLength(1));
      expect(says(tr('studio.saved')), findsNothing);
      expect(says(tr('share.failed')), findsNothing);
      expect(find.byType(PhotoStudio), findsOneWidget);
      expect(find.byKey(const ValueKey('studio-shoot')), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 6));
    });
  }

  testWidgets('고르기 줄: 보이는 칸만 만들고, 고른 칸은 통째로 · 다음 칸은 조금', (t) async {
    for (final width in [360.0, 412.0]) {
      final g = garden();
      for (final f in Friends.all) {
        if (Art.friend(f).available) g.friends.add(f.id);
      }
      await open(t, g, size: Size(width, 800));
      await tap(t, 'studio-tab-friends');
      final tiles = find.byWidgetPredicate(
        (w) => '${w.key}'.contains('studio-friend-'),
      );
      expect(tiles.evaluate().length, lessThan(g.friends.length));
      Rect at(String id) =>
          t.getRect(find.byKey(ValueKey('studio-friend-$id')));
      final ids = [
        for (final f in Friends.all)
          if (g.friends.contains(f.id)) f.id,
      ];
      // 처음: 셋이 통째로 보이고 넷째가 살짝 보인다
      expect(at(ids[2]).right, lessThan(width));
      expect(at(ids[3]).left, lessThan(width - 10));
      expect(at(ids[3]).right, greaterThan(width));
      // 끝에 걸친 칸을 고르면 통째로 보이고 그다음 칸이 살짝 보인다
      await t.tapAt(at(ids[3]).centerLeft + const Offset(8, 0));
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(at(ids[3]).right, lessThan(width));
      expect(at(ids[4]).left, lessThan(width - 10));
      // 다른 탭에 갔다 와도 고른 친구부터 보인다
      await tap(t, 'studio-tab-bg');
      await tap(t, 'studio-tab-friends');
      expect(at(ids[3]).left, greaterThanOrEqualTo(0));
      expect(at(ids[3]).right, lessThan(width));
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('고른 칸에는 체크만, 안 가진 옷에는 옷장 표시만', (t) async {
    final g = garden();
    await open(t, g);
    await tap(t, 'studio-tab-outfit');
    List<String> marks(String id) => [
      for (final e
          in find
              .descendant(
                of: find.byKey(ValueKey('studio-outfit-$id')),
                matching: find.byType(ArtImage),
              )
              .evaluate())
        (e.widget as ArtImage).ref.path.split('/').last,
    ];
    await tap(t, 'studio-outfit-winter');
    expect(marks('winter'), ['check.webp']);
    await tap(t, 'studio-outfit-pajama');
    expect(marks('pajama'), ['check.webp']);
    await tap(t, 'studio-outfit-winter');
    await t.ensureVisible(find.byKey(const ValueKey('studio-outfit-pajama')));
    await t.pump();
    expect(marks('pajama'), ['outfit.webp']);
    expect(t.takeException(), isNull);
  });

  testWidgets('입구: 옷장 맨 위 사진에서 사진관으로', (t) async {
    await load(t);
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final g = garden();
    late BuildContext ctx;
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Builder(
          builder: (c) {
            ctx = c;
            return const Scaffold();
          },
        ),
      ),
    );
    showWardrobePicker(ctx, g);
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    await t.tap(find.byKey(const ValueKey('studio-entry')));
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.byType(PhotoStudio), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('작은 폰 · 큰 폰, 여섯 언어에서 넘치지 않는다', (t) async {
    for (final (size, lang) in [
      (const Size(360, 560), 'ko'),
      (const Size(412, 915), 'ko'),
      (const Size(600, 960), 'ko'),
      for (final l in L10n.supported.keys) (const Size(360, 640), l),
    ]) {
      final g = garden();
      await open(t, g, size: size, lang: lang);
      for (final s in StudioStep.values) {
        await tap(t, 'studio-tab-${s.name}');
        expect(t.takeException(), isNull, reason: '$size $lang ${s.name}');
      }
      await tap(t, 'studio-tab-outfit');
      await tap(t, 'studio-outfit-pajama');
      expect(find.byKey(const ValueKey('studio-own')), findsOneWidget);
      expect(t.takeException(), isNull, reason: '$size $lang 입어보기');
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('여섯 언어: 글자가 10px 아래로 작아지거나 잘리지 않는다', (t) async {
    await t.runAsync(() async {
      for (final (family, file) in [
        ('Jua', 'assets/fonts/Jua.ttf'),
        ('MochiyPop', 'assets/fonts/MochiyPopOne-ja.ttf'),
        ('NunitoVi', 'assets/fonts/Nunito-Vietnamese.ttf'),
      ]) {
        await (FontLoader(family)..addFont(rootBundle.load(file))).load();
      }
    });
    for (final lang in L10n.supported.keys) {
      final g = garden();
      await open(t, g, size: const Size(360, 640), lang: lang);
      void check(String where) {
        for (final e in t.allElements) {
          final ro = e.renderObject;
          if (ro is! RenderParagraph || !ro.hasSize || ro.size.isEmpty)
            continue;
          final text = ro.text.toPlainText(includePlaceholders: false).trim();
          if (text.isEmpty) continue;
          var px = ro.text.style?.fontSize ?? 99.0;
          ro.text.visitChildren((s) {
            px = min(px, s.style?.fontSize ?? px);
            return true;
          });
          final k = MatrixUtils.transformRect(
            ro.getTransformTo(null),
            Offset.zero & const Size(1, 1),
          ).height;
          final at = '$lang $where "$text"';
          expect(ro.didExceedMaxLines, isFalse, reason: '잘림: $at');
          expect(px * k, inInclusiveRange(9.99, 60), reason: '작음: $at');
        }
      }

      for (final s in StudioStep.values) {
        await tap(t, 'studio-tab-${s.name}');
        check(s.name);
      }
      // 옷 이름은 끝까지 밀어 모두 본다
      await tap(t, 'studio-tab-outfit');
      final p = row(t);
      for (var x = 0.0; x < p.maxScrollExtent + 200; x += 200) {
        p.jumpTo(min(x, p.maxScrollExtent));
        await t.pump();
        check('옷');
      }
      await tap(t, 'studio-outfit-pajama');
      check('입어보기');
      // 옷장 맨 위 입구 (시트 안쪽 폭)
      await t.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: Scaffold(
            body: Center(
              child: SizedBox(width: 322, child: PhotoStudioBanner(game: g)),
            ),
          ),
        ),
      );
      check('입구');
      await t.pumpWidget(const SizedBox());
    }
  });
}

Future<ui.Image> _decode(Uint8List png) async =>
    (await (await ui.instantiateImageCodec(png)).getNextFrame()).image;
