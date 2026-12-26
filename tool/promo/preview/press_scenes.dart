import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'game/config.dart';
import 'game/event_garden.dart';
import 'game/event_pass.dart';
import 'game/game_state.dart';
import 'game/meta.dart';
import 'game/photo_cards.dart';
import 'game/sky.dart';
import 'game/trips.dart';
import 'game/tuning.dart';
import 'i18n/l10n.dart';
import 'services/billing_service.dart';
import 'ui/cards_ui.dart';
import 'ui/event_ui.dart';
import 'ui/explain_ui.dart';
import 'ui/field_ui.dart';
import 'ui/garden/garden_scene.dart';
import 'ui/garden/garden_screen.dart';
import 'ui/notice_ui.dart';
import 'ui/photo_studio.dart';
import 'ui/renew_ui.dart';
import 'ui/sheets.dart';
import 'ui/story_talk.dart';
import 'ui/story_ui.dart';
import 'ui/theme.dart';
import 'ui/trip_book_ui.dart';
import 'ui/trip_ui.dart';

/// 기사 · 프레스킷 원본 (docs/store/press/current-*): `s=press&p=<장면>`.
///
/// 지금 스토어에 공개된 것만 나온다: 정원 7곳(햇살 앞마당 ~ 사과 과수원)과 그 친구들.
/// 이야기 결말과 이어지는 캐모마일(양)은 정원에 세우지 않는다. 테스트 세이브라 실제 세이브 · 설정과 무관하다.
///
/// p = play 합치기 판 · decor 꾸미기 창 · done 랜드마크 완성 · garden 정원 크게 보기 · wear 옷장 · studio 사진관 ·
///     talk 첫 만남 · diary 일기 첫 장 · book 도감 · field 졸업 정원 · party 재단장 파티 · trip 여행 · postcards 엽서첩 ·
///     cards 사진 카드 · evnotice · evquest · evgarden 이달의 이벤트 · pano 정원 전경(글자 없음, 3:2)
/// a = 정원 번호(0부터) · st = 장식 모습(0 기본 1 고급 2 특별 3 겨울 4 봄 5 여름 6 가을) · sky = day evening night rain snow
/// cur = 지금 꾸미는 정원 (a 와 다르면 크게 보기에서 아래 장식 줄 없이 정원만 가득) · of = 의상 · fr = 정원에 세울 친구들(쉼표)
const publicAreas = 7;
const _spoiler = 'monggeul';

Map<String, String> get _q => Uri.base.queryParameters;
int _int(String k, int d) => int.tryParse(_q[k] ?? '') ?? d;

/// 공개된 정원 [upTo] 까지 왔을 때 만나는 친구들.
List<String> friendsUpTo(int upTo) => [
  'bori',
  for (var a = 0; a <= upTo; a++)
    for (final d in Garden.areaAt(a).decor)
      if (d.bringsFriend case final f? when f != _spoiler) f,
];

void _calm(GameState g) {
  g.markGardenPassPromo();
  g.markBigNotice('trip:notice');
  for (final t in [
    'offlineCap', 'autoMerge', 'autoSpawn', 'upgrades', 'spawnLevel', 'basket', //
    for (final e in Explain.values) e.tip,
  ]) {
    g.markTip(t);
  }
  g.markFieldIntroSeen();
  g.mail.clear();
  g.boosts.clear();
  g.effects.clear();
  g.effectOn = null;
  g.visitorUntil = null;
  g.boostTrialOffered = true;
}

/// 받을 업적 · 새 표시를 비워 빨간 점이 화면을 어지럽히지 않게. 재화는 그 뒤에 다시 맞춘다.
void _tidy(GameState g, {required double coins, required int stars, required int gems}) {
  for (final d in Achievements.all) {
    for (var n = 0; n < 300 && g.achievementClaimable(d); n++) {
      g.claimAchievement(d);
    }
  }
  for (final f in g.friends) {
    g.seeOutfits(f);
  }
  for (var i = 0; i < Garden.slotsPerArea; i++) {
    g.seeStyles(g.currentArea, i);
  }
  for (final c in Chain.values) {
    for (var r = 0; r < 12; r++) {
      g.claimBookRow(c, r);
    }
  }
  g.markBookSeen();
  while (g.gemAdAvailable) {
    g.recordAd(AdKind.gems);
  }
  for (final o in g.offers) {
    o.sold = true;
  }
  for (final d in g.tripDests) {
    while (g.tripBookReady(d.id)) {
      if (g.claimTripBook(d.id) == 0) break;
    }
  }
  g.newCards.clear();
  g.seeFieldTheme();
  g.mail.clear();
  g.coins = coins;
  g.stars = stars;
  g.gems = gems;
  g.upgrades[UpgradeType.basketTier] ??= 4;
  g.markUpgradesSeen();
}

void _style(GameState g, int area, int st) {
  for (var i = 0; i < Garden.slotsPerArea; i++) {
    if (st == 0) {
      g.decorStyle.remove('$area:$i');
      continue;
    }
    g.ownedStyles.add('$area:$i:$st');
    g.decorStyle['$area:$i'] = st;
  }
}

/// 친구들을 장식 · 랜드마크에 가리지 않는 자리에 모아 세운다 (정원 좌표 0~1, 말풍선 없이).
/// 언어마다 같은 구도로 찍으려고 걷지 않게 둔다. xr = 화면에 보이는 가로 범위.
void _stand(GameState g, List<(double, double)> decor, (double, double)? lm) {
  final xr = (_q['xr'] ?? '0.08,0.92').split(',').map(double.parse).toList();
  final cx = double.tryParse(_q['cx'] ?? '') ?? (xr[0] + xr[1]) / 2;
  final yr = (_q['yr'] ?? '0.62,0.965').split(',').map(double.parse).toList();
  final cy = double.tryParse(_q['cy'] ?? '') ?? 0.80;
  final put = <(double, double)>[];
  double gap(double x, double y) {
    var m = 9.0;
    for (final (dx, dy) in decor) {
      m = min(m, max((x - dx).abs() / 0.105, (y - dy).abs() / 0.13));
    }
    if (lm case (final lx, final ly)) m = min(m, max((x - lx).abs() / 0.17, (y - ly) / 0.06));
    for (final (px, py) in put) {
      m = min(m, max((x - px).abs() / 0.092, (y - py).abs() / 0.13));
    }
    return m;
  }

  final at = <String, (Offset, String)>{};
  for (final f in g.friends) {
    (double, double)? best;
    var score = -1e9;
    for (var x = xr[0]; x <= xr[1] + 1e-6; x += 0.01) {
      for (var y = yr[0]; y <= yr[1] + 1e-6; y += 0.015) {
        final m = min(gap(x, y), 1.0);
        var v = m * 10 - ((x - cx).abs() + (y - cy).abs() * 0.9);
        // 위아래로 줄을 서지 않게 반 칸씩 엇갈려 세운다
        for (final (px, py) in put) {
          if ((y - py).abs() < 0.22) v -= max(0.0, 1 - (x - px).abs() / 0.046) * 0.35;
        }
        if (v > score) {
          score = v;
          best = (x, y);
        }
      }
    }
    put.add(best!);
    final sk = 'evb.${_q['ev']}.$f.${_q['say']}', st = tr(sk);
    at[f] = (Offset(best.$1, best.$2), st == sk ? '' : st);
  }
  GardenScene.debugSpeech = at;
}

/// 앱을 띄우기 전에: 어느 정원까지 왔고 무엇을 가졌는지.
void pressState(GameState g) {
  final p = _q['p'] ?? 'play';
  final a = _int('a', 3), st = _int('st', 1), cur = _int('cur', a);
  Tuning.orchardOpen = true;
  Tuning.orchardInvite = false;
  Tuning.forestOpen = Tuning.cloudOpen = Tuning.bambooOpen = Tuning.candyOpen = Tuning.springOpen = false;
  _calm(g);
  g.storyIntroSeen = true;
  g.renewCount = 0;
  g.currentArea = cur;
  g.areaBest = cur;
  g.level = 12 + cur * 4;
  g.xp = (g.xpToNext * 0.62).round();
  g.placed = {0, 1, 2, 3, 4, 5, 6, 7};
  g.landmarks.clear();
  for (var i = 0; i <= max(a, cur); i++) {
    g.landmarks[i] = _int('lm', 50);
    _style(g, i, st);
    g.diaryFound.add(i);
  }
  g.friends
    ..clear()
    ..addAll(_q['fr']?.split(',') ?? friendsUpTo(a));
  final season = switch (st) { 3 => 'winter', 4 => 'spring', 5 => 'summer', 6 => 'autumn', _ => _q['season'] };
  if (season != null) Season.debug = season;
  if (_q['fx'] case final fx?) {
    g.effects.addAll({'seasons', 'rain', 'rainbow', 'meteor', 'camp'});
    g.effectOn = fx;
  }
  final k = _q['sky'];
  if (k != null) GardenScene.debugSky = Sky.values.firstWhere((x) => x.name == k);
  // of=autumn 모두 같은 옷, of=bori:picnic,dubu:pajama 처럼 친구마다
  final of = _q['of'];
  if (of != null) {
    g.outfits.clear();
    for (final f in g.friends) {
      final o = of.contains(':')
          ? of.split(',').map((x) => x.split(':')).where((x) => x[0] == f).map((x) => x[1]).firstOrNull
          : of;
      if (o == null) continue;
      g.ownedOutfits.add('$f:$o');
      g.outfits[f] = o;
    }
  }
  for (final (c, h) in [(Chain.flower, 14), (Chain.snack, 13), (Chain.tea, 9), (Chain.stardust, 7)]) {
    g.highest[c] = h;
  }
  g.upgrades[UpgradeType.basketTier] = 4;
  g.basketStep = 0;
  if (p == 'play') {
    _board(g);
    g.placed = {0, 1, 2, 3, 4, 5};
    g.landmarks.remove(a);
  }
  if (p == 'decor') g.placed = {for (final s in (_q['on'] ?? '0,2,6').split(',')) int.parse(s)};
  if (p == 'decor' || p == 'done') g.landmarks.remove(a);
  if (p == 'garden' || p == 'pano') {
    final d = Garden.areaAt(a);
    // on=0,1,2: 이 장식만 놓은 모습 (cur 와 a 가 같을 때)
    if (_q['on'] case final on?) g.placed = {for (final s in on.split(',')) int.parse(s)};
    if (_q['pos'] case final pos?) {
      // pos=0.5:0.7,0.6:0.7 : fr 순서대로 서는 자리를 직접 정한다
      final at = pos.split(',').map((x) => x.split(':').map(double.parse).toList()).toList();
      GardenScene.debugSpeech = {for (final (i, f) in g.friends.indexed) f: (Offset(at[i][0], at[i][1]), '')};
    } else {
      _stand(g, [for (final x in d.decor) (x.x, x.y)], (d.landmarkX, d.landmarkY));
    }
  }
  _tidy(g, coins: 384200, stars: _int('stars', switch (p) { 'play' => 24, 'done' => 9000, 'decor' => 326, _ => 96 }), gems: 145);
  if (p != 'play') {
    g.orders.clear();
    g.starOrdersUsed.clear();
  }
}

/// 합치기 판: 짝이 보이고, 만든 것을 기다리는 친구와 아직 만들어야 하는 친구가 함께 있다.
void _board(GameState g) {
  for (var i = 0; i < GameConfig.cellCount; i++) {
    if (!GameConfig.isVault(i) && i % 6 != 5) g.unlockedCells.add(i);
  }
  g.vaultOwned.clear();
  g.board.fillRange(0, g.board.length, null);
  final open = [for (var i = 0; i < g.board.length; i++) if (g.isCellOpen(i) && !GameConfig.isVault(i)) i];
  const f = Chain.flower, s = Chain.snack, t = Chain.tea;
  final its = <(Chain, int)?>[
    (f, 6), (s, 5), (t, 3), (f, 4), (s, 7), //
    (s, 5), (f, 8), (f, 4), (t, 5), (s, 3), //
    (t, 3), (s, 9), (f, 6), (s, 3), (f, 9), //
    (f, 5), (t, 4), (s, 6), (f, 7), (t, 4), //
    null, (s, 4), (f, 5), null, (s, 4), //
  ];
  for (var i = 0; i < its.length && i < open.length; i++) {
    if (its[i] case (final c, final l)) g.board[open[i]] = Item(3000 + i, c, l);
  }
  // 셋째 부탁(꽃 10)은 아직 없는 것: 말풍선에 아이템과 별이 보인다
  g.orders = [
    Order(1, 'bori', s, 9, 14),
    Order(2, 'kwak', f, 10, 28),
    Order(3, 'dubu', f, 8, 12),
  ];
  g.energy = g.energyCap - 14;
}

/// 정원 전경: 화면 전체가 정원 그림 (글자 · 버튼 없음). 3:2 로 띄우면 잘리지 않는다.
Widget pressPano(GameState g) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: buildTheme(),
  home: Scaffold(
    body: SizedBox.expand(
      child: GardenScene(game: g, area: _int('a', 3), radius: 0, onSlotTap: (_) {}, onVisitorTap: () {}),
    ),
  ),
);

/// 홈이 뜬 뒤 그 위에 여는 창.
void pressOpen(BuildContext ctx, GameState g, BillingService billing) {
  final a = g.currentArea;
  switch (_q['p'] ?? 'play') {
    case 'decor':
      showDecorSheet(ctx, g);
    case 'done':
      // __build(): 랜드마크를 세운다 (별은 세운 뒤 남는 만큼만 보이게)
      globalContext['__build'] = (() {
        g.stars = g.landmarkBuildStars(a) + 42;
        g.buildLandmark(a);
        g.mail.clear();
      }).toJS;
    case 'garden':
      _garden(ctx, g, _int('a', a));
    case 'wear':
      final f = _q['f'] ?? 'bori';
      for (final o in ['picnic', 'summer', 'autumn', 'winter', 'pajama', 'starlight']) {
        g.ownedOutfits.add('$f:$o');
      }
      g.outfits[f] = _q['wo'] ?? 'picnic';
      g.seeOutfits(f);
      showOutfitSheet(ctx, g, Friends.byId(f));
    case 'studio':
      showPhotoStudio(ctx, g, area: _int('at', a));
    case 'talk':
      // hold=1: window.__talk() 을 부를 때 연다 (녹화용)
      if (_q['hold'] == '1') {
        globalContext['__talk'] = (() {
          showTalkScene(ctx, TalkScene.byKey(_q['k']!)!);
        }).toJS;
        return;
      }
      final sc = TalkScene.byKey(_q['k'] ?? 'meet:2');
      if (sc != null) showTalkScene(ctx, sc);
    case 'diary':
      showDiaryPage(ctx, 0, found: true);
    case 'book':
      _cards(g);
      for (final (c, h) in [(Chain.flower, 22), (Chain.snack, 19), (Chain.tea, 12), (Chain.stardust, 9)]) {
        g.highest[c] = h;
        for (var r = 0; r < 12; r++) {
          g.claimBookRow(c, r);
        }
      }
      for (var i = 0; i < Garden.slotsPerArea; i++) {
        for (final (ar, st) in [(0, 4), (1, 5), (3, 6), (5, 3), (0, 6), (1, 4)]) {
          g.ownedStyles.add('$ar:$i:$st');
        }
      }
      _tidy(g, coins: 384200, stars: 96, gems: 145);
      showCollectionSheet(ctx, g);
    case 'field':
      _field(g);
      showFieldEditor(ctx, g);
    case 'party':
      g.renewCount = 2;
      g.keepsakes.addAll(['k1', 'k2']);
      g.upgrades[UpgradeType.basketTier] = 11;
      g.lifetimeCoins = 4.6e12;
      g.currentArea = g.renewNeedArea;
      g.areaBest = g.currentArea;
      g.renew();
      if (g.lastRenewGift case final r?) showRenewParty(ctx, g, r);
    case 'trip' || 'postcards':
      _trip(g);
      _q['p'] == 'trip' ? showTripSheet(ctx, g) : showTripBook(ctx, g);
    case 'cards':
      _cards(g);
      _tidy(g, coins: 384200, stars: 96, gems: 145);
      showCardAlbum(ctx, g);
    case 'evnotice':
      _event(g);
      showEventNotice(ctx, EventPass.debugEvent!, onGo: () {});
    case 'evquest':
      final q0 = _event(g);
      g.eventId = q0.id;
      g.eventStep = _int('step', 0);
      if (_q['pass'] == '1') g.eventPasses.add(q0.id);
      showEventSheet(ctx, billing, g);
    case 'evhome':
      final e = _event(g);
      g.eventGardens[e.id] = {for (final x in (_q['on'] ?? '0,1,2').split(',')) int.parse(x)};
      g.stars = 640;
      g.showEventGarden(e.id);
    case 'evdecor':
      final e = _event(g);
      g.eventGardens[e.id] = {for (final x in (_q['on'] ?? '0,1,2').split(',')) int.parse(x)};
      g.stars = 640;
      g.showEventGarden(e.id);
      showDecorSheet(ctx, g);
    case 'settings':
      showSettingsSheet(ctx, listen: g, accountSection: () => const SizedBox(), game: g);
    case 'evgarden':
      final e = _event(g);
      g.eventGardens[e.id] = {0, 1, 2, 3, 4, 5, 6, 7};
      final d = EventGardens.all.firstWhere((x) => x.event == e.id);
      _stand(g, [for (final (_, x, y) in d.decor) (x, y)], null);
      _garden(ctx, g, d.view);
  }
}

void _garden(BuildContext ctx, GameState g, int view) => Navigator.of(
  ctx,
).push(MaterialPageRoute<void>(builder: (_) => GardenScreen(game: g, area: view, onVisitorTap: () {})));

EventDef _event(GameState g) {
  final e = EventPass.byId(_q['ev'] ?? 'onsen')!;
  EventPass.debugEvent = e;
  g.eventStorySeen.addAll([for (final x in ['notice', '0', '1a', '1', '2']) '${e.id}:$x']);
  return e;
}

/// 사진 카드: 공개된 정원 배경과 친구로만.
void _cards(GameState g) {
  const list = [
    ('bori', 'picnic', 'orchard', 3, 4), ('kwak', 'summer', 'seaside', 3, 1), ('nabi', 'pajama', 'starry_hill', 2, 5), //
    ('dubu', 'autumn', 'yard', 2, 0), ('kongtteok', 'winter', 'snow_village', 2, 2), ('dotori', 'picnic', 'greenhouse', 1, 6), //
    ('mochi', 'summer', 'pond', 1, 0), ('danpung', 'autumn', 'starry_hill', 1, 3), ('bogeul', 'ocean', 'seaside', 1, 1), //
    ('pposong', 'winter', 'snow_village', 0, 2), ('bori', '', 'yard', 0, 0), ('dubu', '', 'pond', 0, 4),
  ];
  for (final (f, o, b, gr, e) in list) {
    g.addCard(PhotoCard(f, o, b, CardGrade.values[gr], CardEffect.values[e]), 'card.src.pack');
  }
}

/// 졸업 정원: 기념품 분수를 가운데 두고 여러 정원의 장식을 한자리에.
void _field(GameState g) {
  g.renewCount = 5;
  g.keepsakes.addAll(['k1', 'k2', 'k3', 'k5']);
  for (var i = 0; i < publicAreas; i++) {
    _style(g, i, 2);
  }
  g.setFieldLandmark(-3);
  g.setFieldBg(_q['bg'] ?? 'renew_studio');
  const want = {
    'big_tree': (0.14, 0.52), 'carousel': (0.80, 0.56), 'telescope': (0.30, 0.50), //
    'mailbox': (0.90, 0.80), 'tea_table': (0.24, 0.80), 'campfire': (0.70, 0.84), //
    'bench': (0.47, 0.90), 'parasol': (0.10, 0.78),
  };
  final all = {for (final o in g.fieldCatalog) o.def.id: o};
  for (final MapEntry(key: id, value: (x, y)) in want.entries) {
    final o = all[id];
    if (o != null && g.fieldAdd(o)) g.fieldMove(g.field.length - 1, x, y);
  }
  g.seeFieldTheme();
}

void _trip(GameState g) {
  g.renewCount = 4;
  final ds = g.tripDests;
  final pop = ds.firstWhere((x) => g.tripPopular(x.id), orElse: () => ds.first).id;
  final rest = [for (final x in ds) if (x.id != pop) x.id];
  Trip mk(String f, String d, Duration ago, TripReward r) => Trip(
    friend: f, look: g.outfitOf(f) ?? '', dest: d, start: g.now.subtract(ago), //
    cost: g.tripCost, reward: r, first: false, popular: g.tripPopular(d),
  );
  g.tripSlotsList;
  g.trips[0] = mk('bori', pop, const Duration(hours: 2, minutes: 40), TripReward(coins: g.tripCost * 3));
  g.trips[1] = mk('kwak', rest[0], const Duration(hours: 4, minutes: 25), const TripReward(gems: 5));
  g.postcards[pop] = [const Postcard('kwak', 'summer', true), const Postcard('nabi', 'pajama', true), const Postcard('dubu', '', true)];
  g.postcards[rest[0]] = [const Postcard('bori', 'picnic', true), const Postcard('dotori', '', false)];
  g.postcards[rest[1]] = [const Postcard('danpung', 'autumn', true)];
  g.tripBook.addAll({'dubu||${rest[0]}', 'kwak|summer|$pop', 'nabi|pajama|$pop', 'dubu||$pop', 'bori|picnic|${rest[0]}', 'dotori||${rest[0]}', 'danpung|autumn|${rest[1]}'});
  _tidy(g, coins: 3.2e11, stars: 96, gems: 145);
}
