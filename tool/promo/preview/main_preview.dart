import 'package:mint_and_friends/ui/next_way_ui.dart';
import 'package:mint_and_friends/ui/bundle_ui.dart';
import 'package:mint_and_friends/ui/widgets/design_width.dart';
import 'dart:async';
import 'game/dress.dart';
import 'ui/dress_ui.dart';
import 'game/event_garden.dart';
import 'ui/widgets/spend_float.dart';
import 'ui/board/board_view.dart';
import 'dart:math';
import 'ui/widgets/frame_box.dart';
import 'ui/widgets/prose_text.dart';
import 'ui/tutorial.dart';
import 'package:material_ui/material_ui.dart';
import 'art/art.dart';
import 'game/config.dart';
import 'game/tuning.dart';
import 'game/game_state.dart';
import 'i18n/l10n.dart';
import 'services/save_service.dart';
import 'services/ads_service.dart';
import 'services/auth_service.dart';
import 'package:in_app_purchase/in_app_purchase.dart' show ProductDetails;
import 'services/billing_service.dart';
import 'ui/account_ui.dart';
import 'ui/home_screen.dart';
import 'ui/garden/garden_screen.dart';
import 'ui/start_screens.dart';
import 'ui/meta_ui.dart';
import 'ui/social_ui.dart';
import 'services/social_service.dart';
import 'fake_social.dart';
import 'ui/outfit_shop_ui.dart';
import 'mock_sky.dart';
import 'press_scenes.dart';
import 'game/sky.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ui/sheets.dart';
import 'ui/renew_ui.dart';
import 'ui/field_ui.dart';
import 'ui/photo_studio.dart';
import 'ui/offers_ui.dart';
import 'ui/event_ui.dart';
import 'ui/pass_ui.dart';
import 'ui/story_ui.dart';
import 'ui/story_talk.dart';
import 'game/event_pass.dart';
import 'ui/widgets/reward_popup.dart';
import 'game/meta.dart' show Reward, Mail, MailKind, Beginner, Stat;
import 'ui/theme.dart';
import 'ui/widgets/top_toast.dart';
import 'i18n/names.dart';
import 'ui/widgets/icon_text.dart';
import 'ui/prompts_ui.dart';
import 'ui/widgets/settings_kit.dart';
import 'ui/garden/garden_scene.dart';
import 'ui/garden/field_gust.dart';
import 'ui/share_card.dart';
import 'ui/share_flow.dart';
import 'ui/cards_ui.dart';
import 'ui/widgets/fit_line.dart';
import 'ui/notice_ui.dart';
import 'ui/event_garden_ui.dart';
import 'game/photo_cards.dart';
import 'ui/update_ui.dart';
import 'ui/trip_book_ui.dart';
import 'ui/trip_ui.dart';
import 'ui/finale_ui.dart';
import 'ui/stage_fx_ui.dart';
import 'ui/renew_guide_ui.dart';
import 'ui/reveal_ui.dart';
import 'game/trips.dart';
import 'services/update_service.dart';
import 'dart:typed_data';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final scenario = Uri.base.queryParameters['s'] ?? 'main';
  // 홍보 캡처는 시계와 무관하게 같은 그림 (시간대 · 날씨는 sky 장면에서만)
  if (scenario == 'sky') { mockSkyInit(Uri.base.queryParameters['k'] ?? 'night'); } else { GardenScene.skyOn = false; }
  final lang = Uri.base.queryParameters['l'] ?? 'ko';
  await L10n.instance.init();
  await L10n.instance.setLanguage(lang);
  await Art.init();
  // now=2027-01-01 처럼 주면 그 날짜 정오로 시계를 둔다 (이벤트 · 달 바뀜 점검)
  var now = DateTime.tryParse(Uri.base.queryParameters['now'] ?? '')?.add(const Duration(hours: 12)) ?? DateTime(2026, 11, 1, 12);
  final game = GameState(random: Random(3), clock: () => now);
  game.level = 7; game.xp = 20;
  game.unlockedCells.addAll([1, 2, 3, 4]);
  final lv = [1,1,2,3,1,4,2,5,6,1,3,7,2,4,1,4];
  final cells = (game.unlockedCells.toList()..sort());
  for (var i = 0; i < lv.length && i < cells.length; i++) { game.board[cells[i]] = Item(i + 1, i.isEven ? Chain.flower : Chain.snack, lv[i]); }
  game.board[cells.last] = Item(99, Chain.flower, 6, special: 1, bubbleUntil: now.add(const Duration(seconds: 42)));
  game.coins = 48210; game.stars = 1240; game.gems = 85;
  if (Uri.base.queryParameters['orchard'] == '1') Tuning.orchardOpen = true;
  if (Uri.base.queryParameters['forest'] == '1') { Tuning.orchardOpen = true; Tuning.forestOpen = true; game.friends.addAll(['monggeul', 'bangul']); game.eventStorySeen.add('meet:8'); game.markGardenPassPromo(); for (final t in ['offlineCap','autoMerge','autoSpawn','upgrades','spawnLevel']) { game.markTip(t); } game.placed = {0,1,2,3,4,5,6,7}; }
  if (Uri.base.queryParameters['cloud'] == '1') { Tuning.orchardOpen = true; Tuning.forestOpen = true; Tuning.cloudOpen = true; game.friends.addAll(['monggeul', 'bangul', 'porong']); game.eventStorySeen..add('meet:8')..add('meet:9'); game.markGardenPassPromo(); for (final t in ['offlineCap','autoMerge','autoSpawn','upgrades','spawnLevel']) { game.markTip(t); } game.placed = {0,1,2,3,4,5,6,7}; }
  // ?ch=12: 12장까지 열고 그 정원을 다 꾸민 모습 (친구도 그때까지 모두, D-333)
  final chQ = int.tryParse(Uri.base.queryParameters['ch'] ?? '') ?? 0;
  if (chQ > 0) { Tuning.orchardOpen = Tuning.forestOpen = Tuning.cloudOpen = Tuning.bambooOpen = Tuning.candyOpen = Tuning.springOpen = true; }
  if (Uri.base.queryParameters['ev'] != null) { EventPass.debugEvent = EventPass.events.first; }
  final area = int.tryParse(Uri.base.queryParameters['area'] ?? '') ?? -1;
  if (area >= 0) { game.currentArea = area; game.placed = {0,1,2,3,4,5,6}; game.level = 30; game.friends.addAll(['dotori','mochi','danpung','kongtteok']); }
  else { game.currentArea = 1; game.placed = {0, 2, 5}; }
  if (chQ > 0) {
    game.currentArea = chQ - 1; game.level = 60; game.placed = {0, 1, 2, 3, 4, 5, 6, 7}; game.landmarks[chQ - 1] = int.tryParse(Uri.base.queryParameters['lv'] ?? '') ?? 30;
    for (var a = 0; a < chQ; a++) { for (final d in Garden.areaAt(a).decor) { if (d.bringsFriend != null) game.friends.add(d.bringsFriend!); } }
    game.eventStorySeen..addAll(GameState.chapterScenes.values)..addAll([for (final l in GameState.midScenes.values) for (final (_, k) in l) k])..addAll(GameState.endScenes.values)..addAll(GameState.epilogue);
    game.diaryFound.addAll([for (var i = 0; i < chQ; i++) i]);
    final dst = int.tryParse(Uri.base.queryParameters['ds'] ?? '') ?? 0;
    if (dst > 0) for (var i = 0; i < 8; i++) { game.decorStyle['${chQ - 1}:$i'] = dst; }
  }
  if (Uri.base.queryParameters['fx'] == '1') game.effectOn = Starter.effect;
  game.friends.addAll(['dubu', 'kwak', 'nabi']);
  game.deliveries.addAll({'bori': 7, 'dubu': 4, 'kwak': 2});
  game.orders = [Order(1, 'dubu', Chain.snack, 4, 1), Order(2, 'kwak', Chain.flower, 6, 2), Order(3, 'nabi', Chain.snack, 9, 3)];
  // od=1,5,7 : 바구니에서 몇 단계 위를 부탁하는지 셋. odn=무료를 쓴 수
  final od = Uri.base.queryParameters['od'];
  if (od != null) {
    game.level = 22;
    Order mk(int id, String f, Chain c, int up) { final l = game.spawnLevelOf(c) + up; return Order(id, f, c, l, game.orderStarsFor(c, l)); }
    final u = od.split(',').map(int.parse).toList();
    game.orders = [mk(1, 'dubu', Chain.snack, u[0]), mk(2, 'kwak', Chain.flower, u[1]), mk(3, 'nabi', Chain.snack, u[2])];
    for (final o in game.orders) { game.highest[o.chain] = Uri.base.queryParameters['odl'] == '1' ? 3 : 20; }
    final used = int.tryParse(Uri.base.queryParameters['odn'] ?? '') ?? 0;
    game.freeEasyLeft; game.rerollsToday = used; game.easyRerollsToday = used;
  }
  if (scenario == 'basket') { game.orders[1] = Order(2, 'kwak', Chain.tea, 3, 2); }
  game.grantBoost(); game.effects.add('seasons'); game.effectOn = 'seasons'; game.grantBoostAd(BoostKind.lucky);
  game.starOrdersUsed['kwak'] = 4; game.vaultOwned.add(32); game.board[32] = Item(321, Chain.flower, 5);
  if (Tuning.orchardOpen && area >= 0) { for (final (i, c) in [5, 6, 7, 10, 11, 12].indexed) { game.board[c] = Item(500 + i, Chain.fruit, [1, 2, 3, 4, 5, 6][i]); } game.unlockedCells.addAll([5, 6, 7, 10, 11, 12]); game.orders[0] = Order(1, 'dubu', Chain.fruit, 4, 1); game.upgrades[UpgradeType.fruitPower] = 4; game.upgrades[UpgradeType.fruitSpark] = 3; game.eventStorySeen.add('reunion:7'); }
  game.stats[Stat.merges] = 340; game.stats[Stat.orders] = 31; game.stats[Stat.spawns] = 820; game.stats[Stat.daysPlayed] = 4;
  game.achClaimed['merges'] = 2; game.achClaimed['orders'] = 2;
  game.addMail(Mail(id: 'g1', kind: MailKind.friendGift, from: 'dubu', titleKey: 'mail.friendGift.1', reward: const Reward(energy: 10), at: now.subtract(const Duration(hours: 2))));
  game.addMail(Mail(id: 'notice-1', kind: MailKind.notice, from: 'team', titleKey: '', text: '정원 오픈 기념 선물이에요!', reward: const Reward(coins: 500), at: now.subtract(const Duration(hours: 5))));
  // 선물 상자 (D-461) gb=1(첫날) · 2(둘째 날) · 에너지 없을 때 rh=1
  final gb = int.tryParse(Uri.base.queryParameters['gb'] ?? '') ?? 0;
  if (gb > 0) { final ga = int.tryParse(Uri.base.queryParameters['ga'] ?? '') ?? 0; final yard = ga == 0; game.currentArea = ga; game.placed = yard ? {0, 1, 2, 3} : {0, 2, 5}; game.friends.removeAll(['kwak', 'nabi']); if (!yard) game.friends.add('kwak'); game.level = 4; game.gems = 0; game.stars = 6; game.vaultOwned.clear(); game.board[32] = null; game.mail.clear(); game.orders = [Order(1, 'dubu', Chain.snack, 8, 1), Order(2, 'bori', Chain.flower, 7, 2)]; game.stars = 2; game.stats[Stat.daysPlayed] = gb; if (Uri.base.queryParameters['new'] == '1') { game.placed = {}; game.level = 3; game.stars = 9; } if (gb == 2) game.addMail(Mail(id: 'beginner-2', kind: MailKind.notice, from: 'bori', titleKey: 'mail.beginner2', bodyKey: 'mail.beginner2Body', reward: Beginner.day2, at: now)); }
  if (Uri.base.queryParameters['rh'] != null) { game.energy = 0; game.gems = 0; for (final i in cells.skip(9)) { game.board[i] = null; } final rh = Uri.base.queryParameters['rh']; if (rh != 'order') game.orders = [Order(1, 'dubu', Chain.snack, 9, 1), Order(2, 'kwak', Chain.flower, 9, 2)]; if (rh == 'trip') { game.markTripNotice(); game.stars = 0; game.currentArea = 3; game.placed = {0, 1, 2}; game.level = 24; game.coins = 5000000; for (var i = 0; i < game.board.length; i++) { game.board[i] = null; } final cs = game.unlockedCells.toList()..sort(); for (var i = 0; i < 8; i++) { game.board[cs[i]] = Item(700 + i, i.isEven ? Chain.flower : Chain.snack, i + 1); } } if (rh == 'merge') game.stars = 0; }
  final server = FakeBackend()..sender = 'u1';
  server.profiles['u2'] = {'name': {'en': 'Sky Garden', 'ja': 'そらの庭', 'es': 'Cielo Azul'}[lang] ?? (lang == 'ko' ? '하늘정원' : 'Sky Garden'), 'code': 'ABCDEFGH', 'level': 14, 'area': 1, 'placed': [0, 1, 2, 3, 5, 6], 'friends': ['bori', 'dubu', 'kwak', 'nabi'], 'avatar': Uri.base.queryParameters['ring'] == null ? 'kwak' : 'kwak:winter:b'};
  server.profiles['u3'] = {'name': {'en': 'Acorn Wood', 'ja': 'どんぐりの森', 'es': 'Bosque Bellota'}[lang] ?? (lang == 'ko' ? '도토리숲' : 'Acorn Wood'), 'code': 'HJKMNPQR', 'level': 6, 'area': 0, 'placed': [0, 2, 4], 'friends': ['bori', 'dubu'], 'avatar': 'dubu'};
  server.profiles['r1'] = {'name': '포근한 연못', 'code': 'RRRRRRRA', 'level': 28, 'area': 2, 'avatar': 'nabi'};
  server.profiles['r2'] = {'name': '별빛 정원사', 'code': 'RRRRRRRB', 'level': 33, 'area': 3, 'avatar': 'bori'};
  server.profiles['r3'] = {'name': '느긋한 토끼', 'code': 'RRRRRRRC', 'level': 25, 'area': 2, 'avatar': 'mint'};
  server.codes['ABCDEFGH'] = 'u2'; server.codes['HJKMNPQR'] = 'u3';
  server.links['u1'] = {'u2': null, 'u3': null};
  // 버벅임 재기 (D-453): fn = 친구 수, lag = 선물 서버 응답 ms
  server.lag = int.tryParse(Uri.base.queryParameters['lag'] ?? '') ?? 0;
  for (var i = 3; i <= (int.tryParse(Uri.base.queryParameters['fn'] ?? '') ?? 0); i++) {
    final f = Friends.all[i % Friends.all.length].id;
    server.profiles['x$i'] = {'name': 'Friend $i', 'code': 'X$i', 'level': 5 + i % 40, 'area': i % 6, 'placed': [for (var k = 0; k < 3 + i % 6; k++) k], 'friends': [f], 'avatar': f};
    server.links['u1']!['x$i'] = null;
  }
  SharedPreferences.setMockInitialValues({
    'tutorial_v1': 99,
    'feature_tips_seen': [for (final f in Feature.values) f.name, 'gems', 'checkIn', 'market', 'basket', 'design', 'wardrobe', 'dress', if (Uri.base.queryParameters['day'] == null) 'friends'],
    if (Uri.base.queryParameters['day'] != null) 'feature_tips_base_v2': true,
  });
  game.claimCheckIn();
  final prefs = await SharedPreferences.getInstance();
  final social = SocialService(backend: server, prefs: prefs, uid: () => 'u1', accountName: () => {'en': 'Mint', 'ja': 'ミント', 'es': 'Menta'}[lang] ?? (lang == 'ko' ? '민트' : 'Mint'), random: Random(2), clock: () => now);
  if (scenario == 'friends' || scenario == 'visit') { await social.ensureProfile(game); await social.refresh(game, force: true); }
  if (scenario == 'stuck' || scenario == 'tea') {
    game.level = 12; game.currentArea = 2; game.upgrades[UpgradeType.basketTier] = 3;
    game.friends.addAll(['bori']);
    var n = 0;
    final open = [for (var i = 0; i < game.board.length; i++) if (game.isCellOpen(i) && !GameConfig.isVault(i)) i];
    for (final i in open) {
      final k = n++;
      game.board[i] = k < 3 ? Item(500 + k, Chain.flower, k + 1)
          : k < 9 ? Item(500 + k, Chain.tea, k - 2)
          : Item(500 + k, k.isEven ? Chain.snack : Chain.flower, 4 + k);
    }
    game.orders = [Order(1, 'dubu', Chain.snack, 28, 3), Order(2, 'kwak', Chain.tea, 9, 3), Order(3, 'nabi', Chain.flower, 27, 3)];
  }
  if (Uri.base.queryParameters['full'] == '1') {
    game.upgrades[UpgradeType.basketTier] = 4;
    for (var i = 0; i < GameConfig.cellCount; i++) { game.unlockedCells.add(i); }
    final open = [for (var i = 0; i < game.board.length; i++) if (game.isCellOpen(i) && !GameConfig.isVault(i)) i];
    final rnd = Random(11);
    var n = 0;
    for (final i in open) {
      final k = n++;
      if (k % 9 == 4) { game.board[i] = null; continue; }
      final c = Chain.values[rnd.nextInt(4)];
      game.board[i] = Item(700 + k, c, 3 + rnd.nextInt(c == Chain.flower || c == Chain.snack ? 9 : 6));
    }
    game.coins = 2413000;
    game.orders = [Order(1, 'dubu', Chain.snack, 11, 1), Order(2, 'kwak', Chain.tea, 8, 2), Order(3, 'nabi', Chain.flower, 12, 3)];
  }
  // 시즌판 스크린샷: ?season=winter 등 → 그 달 · 시즌 장식 디자인 · 시즌 의상
  final starsQ = int.tryParse(Uri.base.queryParameters['stars'] ?? '');
  if (starsQ != null) game.stars = starsQ;
  if (scenario != 'intro') game.storyIntroSeen = true;
  for (final e in EventPass.events) { for (final a in ['0', '1a', '1', '2']) { game.eventStorySeen.add('${e.id}:$a'); } }
  if (Uri.base.queryParameters['ev'] == 'seen') { final d = game.now;  game.questDay = '${d.year}-${d.month}-${d.day}'; game.questCounts[QuestKind.merge] = 30; game.questCounts[QuestKind.spark] = 30; }
  if (Uri.base.queryParameters['ev'] == '1') game.eventStorySeen.remove('onsen:0');
  // 스토어 · 사이트 캡처 장면 (tool/promo/store)
  if (scenario != 'talk' && scenario != 'fresh') game.eventStorySeen.addAll(['meet:0','meet:1','meet:2','meet:3','meet:4','meet:5','meet:6','reunion:7','meet:8','meet:9']);
  // 1.2.1 중간 이야기도 본 것으로 (촬영 화면을 가리지 않게)
  if (scenario != 'talk' && scenario != 'fresh') game.eventStorySeen.addAll(['scrap', for (final a in Garden.areas) for (final n in [1, 2]) 'mid:${a.id}:$n']);
  final site = Uri.base.queryParameters['site'];
  if (site != null) { game.markGardenPassPromo(); for (final t in ['offlineCap','autoMerge','autoSpawn','upgrades','spawnLevel']) { game.markTip(t); } }
  // 손가락 안내와 첫 안내 창이 촬영 화면을 가리지 않게
  if (site != null || scenario == 'press') {
    game.tutorial = 99;
    game.markTip('upGuide');
  }
  if (site == 'yard' || site == 'board') {
    game.currentArea = 0; game.areaBest = 0; game.level = site == 'yard' ? 4 : 5; game.xp = 3;
    game.placed = site == 'yard' ? {0, 1, 2, 3} : {0, 1, 2, 3, 4};
    game.friends..clear()..addAll(['bori', 'dubu']);
    game.coins = 640; game.stars = 2; game.gems = 15;
    game.board.fillRange(0, game.board.length, null);
    game.vaultOwned.clear();
    final cs = (game.unlockedCells.toList()..sort());
    final its = [(Chain.flower, 1), (Chain.flower, 1), (Chain.snack, 1), (Chain.flower, 2), (Chain.snack, 2), (Chain.snack, 2), (Chain.flower, 3), (Chain.snack, 3), (Chain.flower, 4), (Chain.snack, 1), (Chain.flower, 2), (Chain.snack, 4)];
    for (var i = 0; i < its.length && i < cs.length; i++) { game.board[cs[i]] = Item(900 + i, its[i].$1, its[i].$2); }
    game.orders = [Order(1, 'bori', Chain.flower, 4, 1), Order(2, 'dubu', Chain.snack, 4, 1)];
    for (final c in [Chain.flower, Chain.snack]) { game.highest[c] = 5; game.seenHighest[c] = 5; }
  }
  if (site == 'g') {
    Tuning.orchardOpen = true; Tuning.forestOpen = true; Tuning.cloudOpen = true;
    game.currentArea = 8; game.areaBest = 8; game.level = 40; game.placed = {0, 1, 2, 3, 4, 5, 6, 7};
    for (var a = 0; a < 9; a++) { game.landmarks[a] = 50; }
    for (final f in Friends.all) { game.friends.add(f.id); }
    final sea = Uri.base.queryParameters['season'];
    if (sea != null) Season.debug = sea;
    final k = Uri.base.queryParameters['sky'];
    if (k != null) GardenScene.debugSky = Sky.values.firstWhere((x) => x.name == k);
  }
  if (site == 'hill') {
    game.currentArea = 5; game.areaBest = 5; game.level = 30; game.placed = {0, 2, 5};
    game.friends.addAll(['dotori','mochi','danpung','kongtteok']);
    for (var a = 0; a < 5; a++) { game.landmarks[a] = 50; }
    for (var i = 0; i < 8; i++) { game.ownedStyles.add('3:$i:6'); game.decorStyle['3:$i'] = 6; }
    game.showcaseArea = 3;
    Season.debug = 'autumn';
    final k = Uri.base.queryParameters['sky'];
    if (k != null) GardenScene.debugSky = Sky.values.firstWhere((x) => x.name == k);
  }
  game.boostTrialOffered = Uri.base.queryParameters['s'] != 'btrial';
  final sp = Uri.base.queryParameters['sp'];
  if (sp != null) {
    const line = '오늘도 정원이 참 예쁘다!';
    GardenScene.debugSpeech = switch (sp) {
      'left' => {'kwak': (const Offset(0.02, 0.62), line)},
      'right' => {'kwak': (const Offset(0.98, 0.62), line)},
      'top' => {'kwak': (const Offset(0.5, 0.08), line)},
      'corner' => {'kwak': (const Offset(0.03, 0.08), line)},
      _ => {'kwak': (const Offset(0.5, 0.6), line)},
    };
  }
  // 화면 꾸미기 (D-446): skin=flower 배경 세트 · ring=vine 테두리 · dress=all 모두 가진 상태 · wear=danpung:magic 옷 · open=1 칸을 거의 다 열고 차오르는 칸을 멈춰 둔다
  final dq = Uri.base.queryParameters;
  if (dq['dress'] == 'all') { game.dress.addAll([for (final d in Dress.all) d.key]); }
  for (final (k, q) in [(DressKind.set, dq['skin']), (DressKind.ring, dq['ring'])]) { if (q != null) { game.dress.add('${k.name}:$q'); game.wearDress(k, q); } }
  for (final w in (dq['wear'] ?? '').split(',').where((x) => x.contains(':'))) { final q = w.split(':'); game.friends.add(q[0]); game.ownedOutfits.add(w); game.outfits[q[0]] = q[1]; }
  // 둘째 날에 열리는 메뉴 (D-447): day=1 이면 설치한 날, day=2&intro=1 이면 첫 세트 소개 창부터
  if (int.tryParse(dq['day'] ?? '') case final n?) {
    game.dress.clear(); game.dressNew.clear(); game.tipsKnown = true;
    game.tipsSeen..clear()..addAll([for (final f in Feature.values) f.name, 'gems', 'checkIn', 'market', 'basket', 'design', 'wardrobe', 'beds', 'upGuide', if (dq['intro'] != '1') 'dress', if (dq['intro'] != '2') 'friends']);
    if (n == 1) game.tipsSeen.remove('friends');
    game.level = int.tryParse(dq['plv'] ?? '') ?? 9; game.areaBest = max(game.areaBest, 1);
    game.stats[Stat.daysPlayed] = n - 1; game.tick(.01);
  }
  if (dq['open'] == '1') { game.unlockedCells.addAll([for (var i = 0; i < GameConfig.cellCount - 6; i++) i]); for (final i in [8, 14, 21]) { game.board[i] = null; } game.highest[Chain.flower] = 10; game.upgrades[UpgradeType.autoMerge] = 5; game.upgrades[UpgradeType.autoSpawn] = 5; Timer.periodic(const Duration(milliseconds: 60), (_) { game.autoSpawnProgress = game.autoSpawnInterval! * .72; game.autoMergeProgress = game.autoMergeInterval! * .62; }); }
  final season = Uri.base.queryParameters['season'];
  if (season != null) {
    final (month, style, outfit) = switch (season) { 'spring' => (4, 4, 'picnic'), 'summer' => (7, 5, 'summer'), 'autumn' => (10, 6, 'autumn'), _ => (12, 3, 'winter') };
    now = DateTime(2026, month, 20, 12);
    for (var a = 0; a < Garden.areas.length; a++) {
      for (var i = 0; i < Garden.areaAt(a).decor.length; i++) {
        if (game.isPlaced(a, i)) { game.ownedStyles.add('$a:$i:$style'); game.decorStyle['$a:$i'] = style; }
      }
    }
    for (final f in Friends.all) { game.ownedOutfits.add('${f.id}:$outfit'); game.outfits[f.id] = outfit; }

    if (game.checkInReady) game.claimCheckIn();
  }
  if (scenario == 'p_new' || scenario == 'p_yard') { game.level = 1; game.xp = 0; game.board.fillRange(0, game.board.length, null); game.totalMerges = 0; game.currentArea = 0; game.placed = {}; game.friends.clear(); game.tutorial = scenario == 'p_new' && Uri.base.queryParameters['wait'] != '1' ? 0 : 99; game.coins = 0; game.stars = 0; game.gems = 0; game.orders = [Order(1, 'dubu', Chain.flower, 2, 1)]; }
  if (scenario == 'p_chain') {
    game.markTripNotice(); // 여행 소개 같은 큰 알림이 장면을 가리지 않게
    game.tutorial = 99; game.board.fillRange(0, game.board.length, null);
    game.board[14] = Item(8001, Chain.flower, 1); game.board[15] = Item(8002, Chain.flower, 1);
    for (final (c, ch, l) in [(7, Chain.snack, 2), (9, Chain.flower, 3), (20, Chain.snack, 1), (22, Chain.flower, 2), (27, Chain.snack, 4)]) { game.board[c] = Item(8100 + c, ch, l); }
    game.highest[Chain.flower] = 30; game.seenHighest[Chain.flower] = 30;
    var id = 8200;
    globalContext.setProperty('promo'.toJS, ((JSString cmd) {
      final c = cmd.toDart;
      if (c.startsWith('lv:')) { final l = int.parse(c.substring(3)); game.board[14] = Item(id++, Chain.flower, l); game.board[15] = Item(id++, Chain.flower, l); game.notifyListeners(); }
      if (c == 'm') { game.debugNextSpecial = 0; game.move(15, 14); }
      if (c == 'spawn') { game.tapSpawner(); }
    }).toJS);
  }
  if (scenario == 'tut') { game.level = 1; game.board.fillRange(0, game.board.length, null); game.totalMerges = 0; }
  if (scenario == 'big') {
    game.board.fillRange(0, game.board.length, null);
    final cs = [Chain.flower, Chain.snack, Chain.tea, Chain.stardust];
    for (var i = 0; i < 24; i++) { game.board[i] = Item(800 + i, cs[i % 4], 10 + (i % 8)); }
  }
  if (scenario == 'tut3' || scenario == 'tut4') {
    game.level = 2; game.board.fillRange(0, game.board.length, null); game.totalMerges = 1;
    game.placed = {}; game.stars = scenario == 'tut4' ? 18 : 0; game.tutorial = scenario == 'tut4' ? 4 : 3;
    final o = game.orders.first; game.board[14] = Item(990, o.chain, o.level);
  }
  if (scenario == 'press') pressState(game); // 기사 · 프레스킷 원본 (press_scenes.dart)
  if (scenario == 'press' && Uri.base.queryParameters['p'] == 'pano') { runApp(pressPano(game)); return; }
  final billing = BillingService();
  _storePrices(billing, Uri.base.queryParameters['cur']);
  final ads = AdsService(isAdFree: () => true);
  billing.adFree = scenario != 'main' && Uri.base.queryParameters['af'] != '0';
  final auth = AuthService()..ready = true;
  final authForLogin = _FakeAuth();
  if (scenario == 'align') {
    Widget box(Widget c) => Container(height: 60, color: Colors.white, alignment: Alignment.center, margin: const EdgeInsets.only(bottom: 4), child: c);
    runApp(MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Scaffold(backgroundColor: const Color(0xFFDDDDDD), body: Column(children: [
      box(Row(mainAxisSize: MainAxisSize.min, children: [Container(width: 30, height: 30, color: Colors.red), const Text('가나다라', style: TextStyle(fontSize: 30, color: Colors.black))])),
      box(const Text('가나다라', style: TextStyle(fontSize: 30, color: Colors.black))),
      box(const IconText('[[star]]가나다라', style: TextStyle(fontSize: 30, color: Colors.black))),
      box(const Text('1240', style: TextStyle(fontSize: 30, color: Colors.black))),
      box(const IconText('[[star]]1240', style: TextStyle(fontSize: 30, color: Colors.black))),
    ]))));
    return;
  }
  final lmLv = int.tryParse(Uri.base.queryParameters['lm'] ?? '');
  if (lmLv != null) { for (var a = 0; a < 12; a++) { game.landmarks[a] = lmLv; } }
  // 기사 · 홍보 원본 캡처: 이번 구역 장식을 모두 놓고(full=1) 한 디자인으로(dst=0 기본 · 1 고급 · 2 특별) 맞춘다
  final qp = Uri.base.queryParameters;
  if (qp['full'] == '1') game.placed = {0, 1, 2, 3, 4, 5, 6, 7};
  // 깜짝 손님 (D-455): g=yuja 는 선물만, gs=4 는 그 번째 이야기(0~11)와 함께 온다
  if (qp['g'] != null || qp['gs'] != null) {
    final n = int.tryParse(qp['gs'] ?? '');
    game.guestTale = n;
    game.guestStep = n ?? GameState.guestTales;
    game.guestId = n == null ? qp['g']! : Friends.guests[n ~/ 3].id;
    game.visitorUntil = game.now.add(const Duration(seconds: 300));
    final gc = int.tryParse(qp['gc'] ?? ''); // 카드도 들고 온 손님: gc=등급 0~3
    if (gc != null) game.guestCard = PhotoCards.guest(game.guestId)[gc];
    if (qp['thx'] == '1') game.guestThanks = true;
    game.markGardenPassPromo();
    for (final t in ['offlineCap', 'autoMerge', 'autoSpawn', 'upgrades', 'spawnLevel', 'vault']) { game.markTip(t); }
  }
  // D-414: beds=0~3 (모두 그 단계) · beds=mix (자리마다 다르게), lamp=1 (패스 쓰는 중: 이달의 등불)
  if (qp['beds'] != null) { for (var a = 0; a < 12; a++) { for (var i = 0; i < 8; i++) { final st = int.tryParse(qp['beds']!) ?? (i % 4); if (st > 0) game.beds['$a:$i'] = st; } } }
  if (qp['lamp'] == '1') game.passUntil = game.now.add(const Duration(days: 20));
  final dst = int.tryParse(qp['dst'] ?? '');
  if (dst != null) { for (var i = 0; i < 8; i++) { game.decorStyle['${game.currentArea}:$i'] = dst; game.ownedStyles.add('${game.currentArea}:$i:$dst'); } }
  if (qp['fr'] != null) game.friends.addAll(qp['fr']!.split(','));
  if (scenario == 'scene') {
    game.placed = {0,1,2,3,4,5,6,7};
    // sv= 다른 정원(이벤트는 1001~), solo=1 친구는 민트만
    final sv = int.tryParse(qp['sv'] ?? '') ?? game.currentArea;
    if (qp['solo'] == '1') game.friends.removeWhere((f) => f != 'bori');
    for (final e in EventPass.events) { game.eventGardens[e.id] = {0, 1, 2, 3, 4, 5, 6, 7}; }
    game.effects.clear(); game.effectOn = null; game.visitorUntil = null;
    final st = int.tryParse(Uri.base.queryParameters['st'] ?? '') ?? 0;
    if (st > 0) { for (var i = 0; i < 8; i++) { game.decorStyle['${game.currentArea}:$i'] = st; game.ownedStyles.add('${game.currentArea}:$i:$st'); } }
    runApp(MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: Scaffold(backgroundColor: Colors.white, body: Align(alignment: Alignment.topLeft, child: SizedBox(width: 600, height: 400, child: GardenScene(game: game, area: sv, radius: 0, onSlotTap: (_) {}, onVisitorTap: () {}))))));
    return;
  }
  if (scenario == 'share') {
    game.currentArea = 2; game.placed = {0,1,2,3,4,5,6,7}; game.level = 30; game.renewCount = 3;
    game.friends.addAll(['dotori','mochi','danpung','kongtteok']);
    for (var i = 0; i < 8; i++) { game.decorStyle['1:$i'] = i % 3; game.decorStyle['0:$i'] = 2; }
    Future<Uint8List> r(ShareKind k, {int? area, Chain? chain}) => ShareCard.render(kind: k, game: game, area: area, chain: chain, seeds: 4, code: 'K7MP24QX', name: '민트의 정원', seed: 3 + k.index);
    final imgs = await Future.wait([r(ShareKind.garden, area: 1), r(ShareKind.area, area: 0), r(ShareKind.renew), r(ShareKind.legendary, chain: Chain.flower)]);
    runApp(MaterialApp(debugShowCheckedModeBanner: false, home: Scaffold(backgroundColor: const Color(0xFFECF0E8), body: Row(children: [for (final b in imgs) Padding(padding: const EdgeInsets.all(8), child: SizedBox(width: 432, height: 540, child: Image.memory(b)))]))));
    return;
  }
  Art.debugTitleSeason = Uri.base.queryParameters['ts'];
  // D-223 길 · D-224 대표 정원 · D-225 랜드마크 축하
  if (scenario.startsWith('p_') && scenario != 'p_yard') {
    final cur = int.parse(Uri.base.queryParameters['a'] ?? '3');
    game.currentArea = cur; game.areaBest = cur;
    game.level = 22;
    const lvs = [50, 25, 12, 6, 3];
    for (var a = 0; a <= cur; a++) { game.landmarks[a] = lvs[a % lvs.length]; }
    game.friends.addAll(['dotori', 'mochi', 'danpung', 'kongtteok']);
    if (scenario == 'p_stay' || scenario == 'p_confirm' || scenario == 'p_ready') { game.placed = {0, 1, 2, 3, 4, 5, 6, 7}; game.stars = scenario == 'p_stay' ? (game.pathStars * 0.6).round() : game.pathStars + 20; }
    else { game.placed = {0, 2, 5}; }
    if (scenario == 'p_show') game.showcaseArea = 1;
    final qu = int.tryParse(Uri.base.queryParameters['qu'] ?? '');
    if (Uri.base.queryParameters['e0'] != null) game.energy = 0;
    if (qu != null) { game.stats[Stat.daysPlayed] = 2; game.starOrdersCapToday; game.starOrdersUsed['bori'] = qu; game.orders.clear(); }
  }
  // 홍보 영상: 실제 새 계정과 같은 빈 게임 (시계는 브라우저 시간)
  if (scenario == 'pgarden') {
    // 홍보 영상 끝: 첫 구역에 장식 넷 · 세이지까지
    final g2 = GameState(random: Random(11));
    g2.tutorial = 99; g2.level = 6; g2.coins = 2400; g2.stars = 2; g2.currentArea = 0;
    g2.placed = {0, 1, 2, 3}; g2.friends.add('dubu');
    g2.storyIntroSeen = true; if (g2.checkInReady) g2.claimCheckIn();
    runApp(MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: HomeScreen(game: g2, ads: ads, billing: billing, openSettings: (_) {})));
    return;
  }
  if (scenario == 'yard2' || scenario == 'yard3') {
    // 첫 5분 (D-315): yard2 = 두 번째 장식 직전, yard3 = 세 번째 장식 직전
    final g3 = GameState(random: Random(5));
    g3.tutorial = 99; g3.storyIntroSeen = true; g3.stars = 9; g3.coins = 140;
    g3.placed = {0, if (scenario == 'yard3') 1};
    if (scenario == 'yard3') { g3.friends.add('dubu'); g3.eventStorySeen.add('meet:1'); }
    runApp(MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: HomeScreen(game: g3, ads: ads, billing: billing, openSettings: (_) {})));
    return;
  }
  if (scenario.startsWith('pond') && scenario.length == 5 && !Uri.base.queryParameters.containsKey('st')) { // st 가 있으면 아래 홍보용 pond3
    // 연못 중간 이야기 (D-317): pond3 · pond5 · pond8 = 그 번째 장식 직전
    final n = int.parse(scenario[4]);
    final g4 = GameState(random: Random(5));
    g4.tutorial = 99; g4.storyIntroSeen = true; g4.stars = 400; g4.coins = 2140; g4.level = 7;
    g4.currentArea = 1; g4.areaBest = 1; g4.diaryFound.add(0);
    g4.placed = {for (var i = 0; i < n - 1; i++) i};
    g4.friends.addAll(['dubu', 'kwak', if (n > 6) 'nabi']);
    g4.eventStorySeen.addAll(['meet:1', 'scrap', 'meet:2', if (n > 3) 'mid:pond:1', if (n > 5) 'mid:pond:2']);
    runApp(MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: HomeScreen(game: g4, ads: ads, billing: billing, openSettings: (_) {})));
    return;
  }
  if (scenario == 'chap') {
    // 장 이야기 흐름 (D-318): a = 구역 번호(1 ~ 8), n = 그 번째 장식 직전, miss=1 이면 중간 이야기를 못 본 저장(업데이트한 사람),
    // rep=1 이면 재단장한 뒤 다시 온 정원 (D-365). go=1 이면 4초 뒤 그 장식을 저절로 놓는다
    final q = Uri.base.queryParameters; final a = int.parse(q['a'] ?? '2'), n = int.parse(q['n'] ?? '3');
    Tuning.orchardOpen = true; Tuning.forestOpen = true; Tuning.cloudOpen = true;
    final id = Garden.areaAt(a).id; final g5 = GameState(random: Random(5));
    g5.tutorial = 99; g5.storyIntroSeen = true; g5.stars = 90000; g5.coins = 2140; g5.level = 40;
    g5.currentArea = a; g5.areaBest = a; g5.diaryFound.addAll([for (var i = 0; i < a; i++) i]);
    g5.placed = {for (var i = 0; i < n - 1; i++) i};
    for (var i = 0; i <= a; i++) { for (final (k, d) in Garden.areaAt(i).decor.indexed) { if (d.bringsFriend != null && (i < a || k < n - 1)) g5.friends.add(d.bringsFriend!); } }
    g5.eventStorySeen.addAll(['scrap', ...GameState.chapterScenes.values, if (q['miss'] != '1') for (final (at, k) in GameState.midScenes[id]!) if (n > at) k]);
    if (q['rep'] == '1') { g5.renewCount = 1; g5.areaBest = Garden.live.length - 1; g5.diaryFound.addAll([for (var i = 0; i < Garden.live.length; i++) i]); for (final k in GameState.midScenes.values) { g5.eventStorySeen.addAll([for (final (_, x) in k) x]); } }
    if (q['go'] == '1') Future.delayed(const Duration(seconds: 4), () => g5.placeDecor(n - 1));
    runApp(MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: HomeScreen(game: g5, ads: ads, billing: billing, openSettings: (_) {})));
    return;
  }
  // 처음부터 진짜로 해 보기 (D-323): 저장 · 튜토리얼 · 안내가 모두 새것. 시계는 __skip(분) 으로 앞당긴다.
  // __st() 는 화면 밖에서 판 · 재화 · 부탁을 읽는 창구 (손으로 누르는 점검 도구용).
  if (scenario == 'play') {
    SharedPreferences.setMockInitialValues({});
    var skip = Duration.zero;
    final play = GameState(random: Random(int.tryParse(Uri.base.queryParameters['seed'] ?? '') ?? 11), clock: () => DateTime.now().add(skip));
    Timer.periodic(const Duration(milliseconds: 100), (_) => play.tick(0.1));
    globalContext['__skip'] = ((JSNumber m) { skip += Duration(minutes: m.toDartInt); play.tick(0.1); }).toJS;
    // __auto(n): 사람이 하는 순서대로 (전달 → 합치기 → 꺼내기) n 번. 별이 든 부탁부터
    globalContext['__auto'] = ((JSNumber n) {
      for (var k = 0; k < n.toDartInt; k++) {
        final d = play.orders.indexWhere((o) => play.canDeliverOrder(o));
        if (d >= 0) { play.deliver(d); continue; }
        var merged = false;
        for (var i = 0; i < play.board.length && !merged; i++) {
          final x = play.board[i]; if (x == null || x.isBubble) continue;
          for (var j = i + 1; j < play.board.length; j++) {
            final y = play.board[j];
            if (y != null && !y.isBubble && y.chain == x.chain && y.level == x.level) { play.move(j, i); merged = true; break; }
          }
        }
        if (merged) continue;
        play.tapSpawner();
      }
    }).toJS;
    globalContext['__st'] = (() => [
      'lv=${play.level} xp=${play.xp}/${play.xpToNext} en=${play.energy}/${play.energyCap} c=${play.coins.round()} s=${play.stars} g=${play.gems} area=${play.currentArea} placed=${play.placed.length} tut=${play.tutorial} orders=${play.starOrdersUsedToday}/${play.starOrdersCapToday} fds=${play.firstDayStarsGot}',
      'O:${[for (final (i, o) in play.orders.indexed) '${o.friendId},${o.chain.name[0]},${o.level},${play.canDeliver(i) ? 1 : 0}'].join(';')}',
      'B:${[for (var i = 0; i < play.board.length; i++) if (play.isCellOpen(i)) '$i=${play.board[i] == null ? '' : '${play.board[i]!.chain.name[0]}${play.board[i]!.level}${play.board[i]!.isBubble ? '*' : ''}'}'].join(' ')}',
    ].join('\n').toJS).toJS;
    // __find('글자'): 그 글자가 있는 버튼 · 글의 가운데 (맨 위 창 것). 점검 도구가 글자로 누를 수 있게.
    globalContext['__find'] = ((JSString q) {
      final want = q.toDart; String hit = '';
      final cost = want == '#cost'; // 살 수 있는 첫 값 버튼
      void walk(Element e) {
        if (e.widget is Offstage && (e.widget as Offstage).offstage) return;
        final r = e.renderObject;
        if (want == '#btn' && e.widget is FilledButton && (e.widget as FilledButton).onPressed != null && r is RenderBox && r.attached && r.hasSize) {
          final c = r.localToGlobal(r.size.center(Offset.zero)); hit = '${c.dx.round()},${c.dy.round()}';
        }
        if ((cost ? hit.isEmpty && e.widget is CostButton && (e.widget as CostButton).onPressed != null && (e.widget as CostButton).label.contains('star') : e.widget is RichText) && r is RenderBox && r.attached && r.hasSize && (cost || (e.widget as RichText).text.toPlainText().replaceAll(RegExp(r'[\s\u2060\u200b\u00a0]'), '').contains(want.replaceAll(' ', '')))) {
          final c = r.localToGlobal(r.size.center(Offset.zero)); final v = WidgetsBinding.instance.platformDispatcher.views.first; final z = v.physicalSize / v.devicePixelRatio;
          if (c.dx > 0 && c.dy > 0 && c.dx < z.width && c.dy < z.height) hit = '${c.dx.round()},${c.dy.round()}';
        }
        e.visitChildren(walk);
      }
      WidgetsBinding.instance.rootElement?.visitChildren(walk);
      return hit.toJS;
    }).toJS;
    billing.adFree = false; // 무과금 (광고는 바로 본 것으로)
    // __win(): 홈 위에 떠 있는 창 수, __pop(): 맨 위 창 닫기, __need(): 다음 장식 값
    final wins = _Wins();
    globalContext['__win'] = (() => wins.up.toJS).toJS;
    globalContext['__pop'] = (() { wins.navigator?.maybePop(); }).toJS;
    globalContext['__need'] = (() => (play.nextDecorCost ?? 999).toJS).toJS;
    globalContext['__give'] = ((JSNumber n) { play.energy += n.toDartInt; }).toJS;
    runApp(ListenableBuilder(listenable: L10n.instance, builder: (_, _) => StartApp(version: '1.2.2', boot: (report) async {
      for (var i = 1; i <= 10; i++) { await Future.delayed(const Duration(milliseconds: 60)); report(i / 10); }
      return MaterialApp(debugShowCheckedModeBanner: false, navigatorObservers: [wins], theme: buildTheme(), builder: (c, child) => DesignWidth(child: child!),
        home: Builder(builder: (ctx) => HomeScreen(game: play, ads: ads, billing: billing, openSettings: (c) => showSettingsSheet(c, listen: play, accountSection: () => const SizedBox.shrink(), version: '1.2.2', game: play), openFriends: (c) => showFriendsSheet(c, social, play))));
    })));
    return;
  }
  if (scenario == 'fresh') {
    CoachOverlay.promo = Uri.base.queryParameters['promo'] == '1';
    final fresh = GameState(random: Random(11));
    runApp(StartApp(version: '1.1.9', boot: (report) async {
      for (var i = 1; i <= 10; i++) { await Future.delayed(const Duration(milliseconds: 60)); report(i / 10); }
      return MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: HomeScreen(game: fresh, ads: ads, billing: billing, openSettings: (_) {}));
    }));
    return;
  }
  if (scenario == 'start') {
    runApp(StartApp(version: '1.0.0', boot: (report) async {
      for (var i = 1; i <= 10; i++) { await Future.delayed(const Duration(milliseconds: 150)); report(i / 10); }
      return MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(), home: HomeScreen(game: game, ads: ads, billing: billing, openSettings: (_) {}));
    }));
    return;
  }
  runApp(ListenableBuilder(listenable: L10n.instance, builder: (_, _) => MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(),
    builder: (c, child) => DesignWidth(child: Stack(children: [?child, UpdatePill(onReadyTap: () {})])),
    home: scenario == 'login' ? LoginScreen(auth: authForLogin, onError: (_) {}) : Builder(builder: (ctx) {
      Future.delayed(const Duration(milliseconds: 1500), () {
        if (!ctx.mounted) return;
        if (scenario == 'press') { pressOpen(ctx, game, billing); return; }
        if (scenario == 'unlock') { final ul = int.tryParse(Uri.base.queryParameters['lv'] ?? '') ?? 8; game.level = ul; game.xp = 0; game.debugGainXp(Leveling.xpToNext(ul)); }
        if (scenario == 'refund' || scenario == 'refundd') {
          if (scenario == 'refundd') { game.gems = 20; game.revokePurchase('GPA.x', 'gems_430', 170); } else { game.gems = 500; game.revokePurchase('GPA.y', 'gems_100', 100); }
          showDialog<void>(context: ctx, builder: (c) => GameDialog(
            title: IconText(tr('refund.title'), textAlign: TextAlign.center),
            content: Column(mainAxisSize: MainAxisSize.min, children: [ArtImage(Art.mint('sorry'), size: 110), const SizedBox(height: 8), ProseText(tr(game.gems < 0 ? 'refund.bodyDebt' : 'refund.body', {'n': -game.gems}), textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, height: 1.4))]),
            actionsAlignment: MainAxisAlignment.center,
            actions: [FilledButton(onPressed: () => Navigator.pop(c), child: IconText(tr('common.ok')))],
          ));
        }
        if (scenario == 'pass') { game.grantStarter(); game.recordAd(AdKind.energy); game.recordAd(AdKind.boost); game.recordAd(AdKind.boost); game.tick(1); showPassSheet(ctx, game); }
        if (scenario == 'gust') { Future.delayed(const Duration(milliseconds: 3000), () { debugPrint('gust start ${ctx.mounted}'); if (ctx.mounted) playFieldGust(ctx, onSwap: () {}, title: Uri.base.queryParameters['named'] == '1' ? '눈꽃 마을' : null, sub: '다시 찾아온 정원'); }); }
        if (scenario == 'passend') { final st = int.tryParse(Uri.base.queryParameters['st'] ?? '') ?? 1; game.passAdsSkipped = Uri.base.queryParameters['new'] == '1' ? 0 : 47; game.passGemsGiven = Uri.base.queryParameters['new'] == '1' ? 0 : 270; showPassEndNotice(ctx, game, stage: st, days: 3, price: '₩5,900'); }
        if (scenario == 'report') { showReportDialog(ctx, version: '1.0.10 (1028)', game: game); }
        if (scenario == 'loginfail') { showLoginFailed(ctx, auth, 'kakao', AuthException('failed', 'kakao token KOE101')); }
        if (scenario == 'shop') { if (Uri.base.queryParameters['b'] == '1') game.boughtPacks.add('gems_100'); for (var i = 0; i < 6; i++) { game.board[i] = null; } game.showStarterOffer(); showShopSheet(ctx, billing, game, watchAd: (_) async => true); }
        if (scenario == 'slot') { final a = Uri.base.queryParameters['a'] ?? '1'; if (a == '1') { game.currentArea = 2; game.milestoneKey = 'lv:20'; game.milestoneUntil = game.now.add(const Duration(hours: 17, minutes: 42)); } if (a == '2') { game.currentArea = 2; game.piggyGems = 612; } if (a == '3') { game.currentArea = 0; } if (a == '4') { game.currentArea = 2; game.piggyGems = 612; showPiggyOffer(ctx, billing, game); } game.tick(1); Timer.periodic(const Duration(milliseconds: 100), (_) => game.tick(0.1)); }
        if (scenario == 'confirm') { confirmPurchase(ctx, art: Art.icon('sparkle'), title: tr('boost.lucky'), price: '[[diamond]] 20', detail: tr('boost.lucky.note')); }
        if (scenario == 'notifask') { showNotifyAsk(ctx, reward: true); }
        if (scenario == 'offers') { game.currentArea = 2; game.piggyGems = 612; game.milestoneKey = 'lv:20'; game.milestoneUntil = game.now.add(const Duration(hours: 17, minutes: 42)); game.energy = 3; game.gems = 4321; showShopSheet(ctx, billing, game, watchAd: (_) async => true); }
        if (scenario == 'event') { EventPass.debugEvent = EventPass.events.firstWhere((e) => e.id == (Uri.base.queryParameters['ev'] ?? 'onsen')); game.currentEvent; game.eventStep = int.tryParse(Uri.base.queryParameters['step'] ?? '') ?? 6; if (Uri.base.queryParameters['got'] == '1') { for (var i = 0; i < game.eventStep; i++) { game.claimEventStep(i, premium: false); } } game.claimEventStep(0, premium: false); game.claimEventStep(1, premium: false); game.debugQuest(QuestKind.spark); game.debugQuest(QuestKind.visit); for (var i = 0; i < 30; i++) { game.debugQuest(QuestKind.merge); } showEventSheet(ctx, billing, game, watchAd: (_) async => true, tab: int.tryParse(Uri.base.queryParameters['tab'] ?? '')); }
        if (scenario == 'dress') { showDressSheet(ctx, game, rings: Uri.base.queryParameters['tab'] == '1'); }
        if (scenario == 'dressgift') { showDressGift(ctx, game, Dress.byKey(Uri.base.queryParameters['k'] ?? 'set:flower')!); }
        if (dq['dressev'] != null) { Future.delayed(const Duration(seconds: 16), () => game.debugEmit(DressEvent([for (final k in dq['dressev']!.split(',')) Dress.byKey(k)!]))); }
        if (scenario == 'avatar') { showDialog<void>(context: ctx, builder: (_) => AvatarPicker(options: avatarOptions(game), selected: 'bori', onRing: () {})); }
        if (scenario == 'starter') { showStarterOffer(ctx, billing, game); }
        if (scenario == 'piggyoffer') { game.piggyGems = 612; showPiggyOffer(ctx, billing, game); }
        if (scenario == 'intro') { game.storyIntroSeen = false; showStoryIntro(ctx, game); }
        if (scenario == 'ep0') { showEpisodeScene(ctx, Uri.base.queryParameters['f'] ?? 'kwak'); }
        // 이야기 토막 카드 (D-352): p = 이미 본 토막 수 (0 이면 첫 장면부터), p2 = 두 번째 이야기에서 이미 본 토막 수 (D-365)
        if (scenario == 'epn') { final f = Uri.base.queryParameters['f'] ?? 'kwak'; final n = int.tryParse(Uri.base.queryParameters['p'] ?? '') ?? 1; game.stats[Stat.orders] = 100; game.friends.add(f); game.friendLevels[f] = 40; if (n > 0) game.episodeParts[f] = n; final n2 = int.tryParse(Uri.base.queryParameters['p2'] ?? ''); if (n2 != null) { game.friendLevels[f] = 60; game.episodesDone.add(f); if (n2 > 0) game.episodeParts2[f] = n2; } if (n2 == null) { game.debugEpisode(f); } else { Future.delayed(const Duration(seconds: 6), () => game.debugEpisode(f)); } }
        if (scenario == 'ep3') { showEpisodeScene(ctx, Uri.base.queryParameters['f'] ?? 'pposong', done: true); }
        if (scenario == 'mails' || scenario == 'letter') {
          Mail lm(String f, int lv, Duration ago) => Mail(id: 'story-$f-$lv', kind: MailKind.notice, from: f, titleKey: 'story.letterTitle', bodyKey: 'story.$f.$lv', reward: const Reward(energy: 20), at: game.now.subtract(ago));
          final ms = [lm('kwak', 5, const Duration(minutes: 3)), lm('bori', 5, const Duration(hours: 5)), lm('mochi', 3, const Duration(days: 1, hours: 2)), lm('dubu', 10, const Duration(days: 3))];
          for (final m in ms.reversed) { game.addMail(m); }
          if (scenario == 'mails') showMailSheet(ctx, game);
          final who = Uri.base.queryParameters['w'];
          if (who != null) showMailDetail(ctx, game, game.mail.firstWhere((m) => m.id == 'story-$who'));
        }
        // 새 쪽지함 (D-369): mailbox = 섞인 목록 (st=done 모두 읽음 · empty 빈 상자 · one=1 새 쪽지 하나), mailg = 친구 선물 창 (f 친구 · n 말 0~3 · r 보상), mailo = 그 밖의 선물 (w=social|welcome|gardener)
        if (scenario == 'mailbox') {
          final st = Uri.base.queryParameters['st'] ?? '';
          game.mail.clear();
          if (st != 'empty') {
            Mail fg(String f, int n, Reward r, Duration ago, {bool done = false}) => Mail(id: 'fg-$f$n', kind: MailKind.friendGift, from: f, titleKey: 'mail.friendGift.$n', reward: r, at: game.now.subtract(ago), claimed: done);
            final ms = [
              fg('dubu', 2, const Reward(energy: 15), const Duration(hours: 1)),
              if (Uri.base.queryParameters['one'] != '1') ...[
                fg('danpung', 0, const Reward(coins: 128000), const Duration(hours: 4)),
                Mail(id: 'story-kwak-5', kind: MailKind.notice, from: 'kwak', titleKey: 'story.letterTitle', bodyKey: 'story.kwak.5', reward: const Reward(energy: 20), at: game.now.subtract(const Duration(hours: 7))),
                Mail(id: 'gift-1', kind: MailKind.social, from: '하늘', titleKey: 'social.mail.gift', reward: const Reward(energy: 5), at: game.now.subtract(const Duration(hours: 9))),
              ],
              fg('nabi', 3, const Reward(stars: 42), const Duration(days: 1), done: true),
              Mail(id: 'story-mochi-3', kind: MailKind.notice, from: 'mochi', titleKey: 'story.letterTitle', bodyKey: 'story.mochi.3', reward: const Reward(energy: 20), at: game.now.subtract(const Duration(days: 2)), claimed: true),
              Mail(id: 'update-1113', kind: MailKind.notice, from: 'team', titleKey: 'mail.updateTitle', args: const {'version': '1.3.0'}, bodyKey: 'patch.1.3.0', reward: const Reward(energy: 30), at: game.now.subtract(const Duration(days: 3)), claimed: true),
            ];
            for (final m in ms) { if (st == 'done') m.claimed = true; }
            game.mail.addAll(ms);
          }
          showMailSheet(ctx, game);
        }
        if (scenario == 'mailg') { final q = Uri.base.queryParameters; final f = q['f'] ?? 'dubu'; game.friends.add(f); final r = switch (q['r']) { 'c' => const Reward(coins: 1280000), 's' => const Reward(stars: 42), 'm' => const Reward(coins: 128000, energy: 30, gems: 20), _ => const Reward(energy: 15) }; final m = Mail(id: 'fg-1', kind: MailKind.friendGift, from: f, titleKey: 'mail.friendGift.${q['n'] ?? '2'}', reward: r, at: game.now.subtract(const Duration(hours: 1)), claimed: q['done'] == '1'); game.mail.add(m); showMailDetail(ctx, game, m); }
        if (scenario == 'mailo') { final w = Uri.base.queryParameters['w'] ?? 'social'; final m = switch (w) { 'welcome' => Mail(id: 'welcome', kind: MailKind.notice, from: 'team', titleKey: 'mail.welcome', reward: const Reward(energy: 30, gems: 20), at: game.now), 'gardener' => Mail(id: 'story-teaser', kind: MailKind.notice, from: 'gardener', titleKey: 'story.teaserTitle', bodyKey: 'story.teaser', at: game.now.subtract(const Duration(days: 1))), _ => Mail(id: 'gift-1', kind: MailKind.social, from: '하늘', titleKey: 'social.mail.gift', reward: const Reward(energy: 5), at: game.now.subtract(const Duration(hours: 9))) }; if (w == 'gardener' && Uri.base.queryParameters['met'] != '1') game.friends.remove('monggeul'); game.mail.add(m); showMailDetail(ctx, game, m); }
        if (scenario == 'stamp') { game.stampDays..clear()..addAll(['1','2','3','4','5']); showCheckInSheet(ctx, game, stampAt: 4); }
        if (scenario == 'conflict') askSaveConflict(ctx, SaveSummary(18, 4, 120, game.now.subtract(const Duration(minutes: 3))), SaveSummary(24, 5, 200, game.now.subtract(const Duration(days: 2)), renews: 2));
        if (scenario == 'stampday') { game.stampDays..clear()..addAll(['1','2','3']); showCheckInSheet(ctx, game); }
        if (scenario == 'fieldintro') { game.renewCount = 2; showFieldIntro(ctx, game); }
        if (scenario == 'meet9') { Tuning.orchardOpen = true; Tuning.forestOpen = true; Tuning.cloudOpen = true; game.currentArea = 8; game.eventStorySeen.remove('meet:9'); showReunionScene(ctx, game); }
        if (scenario == 'talk') { final ks = (Uri.base.queryParameters['k'] ?? 'meet:1').split(','); () async { for (final k in ks) { final sc = TalkScene.byKey(k); if (sc != null && ctx.mounted) await showTalkScene(ctx, sc); } }(); }
        if (scenario == 'replay') { showDiaryPage(ctx, int.tryParse(Uri.base.queryParameters['p'] ?? '') ?? 1, replay: true); }
        if (scenario == 'page9') { Tuning.orchardOpen = true; Tuning.forestOpen = true; Tuning.cloudOpen = true; showDiaryPage(ctx, 8, found: true); }
        if (scenario == 'diary9') { Tuning.orchardOpen = true; Tuning.forestOpen = true; Tuning.cloudOpen = true; game.diaryFound.addAll([0, 1, 2, 3, 4, 5, 6, 7, 8]); showDiarySheet(ctx, game); }
        if (scenario == 'newcloud') { Tuning.orchardOpen = true; Tuning.forestOpen = true; Tuning.cloudOpen = true; game.currentArea = 8; game.level = 30; showNewAreaDialog(ctx, game, 8); }
        if (scenario == 'meet8') { Tuning.orchardOpen = true; Tuning.forestOpen = true; game.currentArea = 7; showReunionScene(ctx, game); }
        if (scenario == 'page8') { Tuning.orchardOpen = true; Tuning.forestOpen = true; showDiaryPage(ctx, 7, found: true); }
        if (scenario == 'diary8') { Tuning.orchardOpen = true; Tuning.forestOpen = true; game.diaryFound.addAll([0, 1, 2, 3, 4, 5, 6, 7]); showDiarySheet(ctx, game); }
        // 홍보 3편 (빈 땅이 정원이 되기까지): 반짝 연못 큰 화면. 상태는 promo('empty' | 'full' | 'place:N' | 'set:0,1,2' | 'style:7:2' | 'lm:30' | 'stars:N') 로 바꾼다
        if (scenario == 'pond3') {
          void pond(String c) {
            final a = int.tryParse(Uri.base.queryParameters['a'] ?? '') ?? 1;
            final bs = int.tryParse(Uri.base.queryParameters['bs'] ?? '') ?? 7;
            if (c == 'empty') { game.placed.clear(); game.landmarks.remove(a); game.decorStyle.removeWhere((k, _) => k.startsWith('$a:')); game.friends..clear()..addAll(['dubu']); for (var j = 0; j < a; j++) { for (final d in Garden.areaAt(j).decor) { if (d.bringsFriend != null) game.friends.add(d.bringsFriend!); } } }
            if (c == 'full') { game.placed..clear()..addAll({0, 1, 2, 3, 4, 5, 6, 7}); game.landmarks[a] = 50; game.decorStyle['$a:$bs'] = int.tryParse(Uri.base.queryParameters['b'] ?? '') ?? 1; for (final d in Garden.areaAt(a).decor) { if (d.bringsFriend != null) game.friends.add(d.bringsFriend!); } }
            if (c.startsWith('place:')) game.placeDecor(int.parse(c.substring(6)));
            if (c.startsWith('set:')) { for (final i in c.substring(4).split(',')) { final n = int.parse(i); game.placed.add(n); final f = Garden.areaAt(a).decor[n].bringsFriend; if (f != null) game.friends.add(f); } }
            if (c.startsWith('style:')) { final q = c.substring(6).split(':'); final st = int.parse(q[1]); if (st == 0) { game.decorStyle.remove('$a:${q[0]}'); } else { game.decorStyle['$a:${q[0]}'] = st; } }
            if (c.startsWith('lm:')) { final l = int.parse(c.substring(3)); if (l == 0) { game.landmarks.remove(a); } else { game.landmarks[a] = l; } }
            if (c.startsWith('stars:')) game.stars = int.parse(c.substring(6));
            // 옷: wear:<친구>:<의상> (0 = 기본 옷), only:<친구,친구> 정원에 이 친구들만
            if (c.startsWith('wear:')) { final q = c.substring(5).split(':'); if (q[1] == '0') { game.outfits.remove(q[0]); } else { game.ownedOutfits.add('${q[0]}:${q[1]}'); game.outfits[q[0]] = q[1]; } }
            if (c.startsWith('only:')) { game.friends..clear()..addAll(c.substring(5).split(',')); }
            // 계절 세트 (봄 4 · 여름 5 · 가을 6 · 겨울 3 · 0 해제) / 시간대 · 날씨
            if (c.startsWith('season:')) { final st = int.parse(c.substring(7)); for (var i = 0; i < 8; i++) { if (st == 0) { game.decorStyle.remove('$a:$i'); } else { game.ownedStyles.add('$a:$i:$st'); game.decorStyle['$a:$i'] = st; } } }
            if (c.startsWith('sky:')) { final k = c.substring(4); GardenScene.debugSky = k == 'off' ? null : Sky.values.firstWhere((x) => x.name == k); }
            game.notifyListeners();
          }
          final pa = int.tryParse(Uri.base.queryParameters['a'] ?? '') ?? 1;
          Season.debug = 'summer'; // 기본 효과는 반딧불 (눈 대신)
          game.currentArea = pa; game.areaBest = pa; game.level = 30; game.renewCount = 0;
          for (var i = 0; i < 8; i++) { for (final st in [1, 2]) { game.ownedStyles.add('$pa:$i:$st'); } }
          for (final c in (Uri.base.queryParameters['st'] ?? 'empty').split(' ')) { pond(c); }
          final st0 = int.tryParse(Uri.base.queryParameters['stars'] ?? ''); if (st0 != null) game.stars = st0;
          globalContext.setProperty('promo'.toJS, ((JSString cmd) { for (final c in cmd.toDart.split(' ')) { pond(c); } }).toJS);
          Navigator.of(ctx).push(PageRouteBuilder<void>(transitionDuration: Duration.zero, pageBuilder: (_, _, _) => GardenScreen(game: game, area: pa, onVisitorTap: () {})));
        }
        if (scenario == 'newforest') { Tuning.orchardOpen = true; Tuning.forestOpen = true; game.currentArea = 7; game.level = 30; showNewAreaDialog(ctx, game, 7); }
        if (scenario == 'reunion') { Tuning.orchardOpen = true; showReunionScene(ctx, game); }
        if (scenario == 'diary7') { Tuning.orchardOpen = true; game.diaryFound.addAll([0, 1, 2, 3, 4, 5, 6]); showDiarySheet(ctx, game); }
        if (Uri.base.queryParameters['wait'] == '1') {
          globalContext.setProperty('promo'.toJS, ((JSString cmd) {
            if (cmd.toDart == 'go' && scenario == 'pagex') showDiaryPage(ctx, int.parse(Uri.base.queryParameters['p'] ?? '0'), found: true);
            if (cmd.toDart == 'go' && scenario == 'p_new') { game.tutorial = 0; game.notifyListeners(); }
          }).toJS);
        }
        if (scenario == 'pagex' && Uri.base.queryParameters['wait'] != '1') { showDiaryPage(ctx, int.parse(Uri.base.queryParameters['p'] ?? '0'), found: true); }
        if (scenario == 'page7') { Tuning.orchardOpen = true; showDiaryPage(ctx, 6, found: true); }
        if (scenario == 'invite') { game.addMail(Mail(id: 'story-invite7', kind: MailKind.notice, from: 'gardener', titleKey: 'story.invite7Title', bodyKey: 'story.invite7', reward: const Reward(energy: 30), at: game.now)); showMailDetail(ctx, game, game.mail.firstWhere((m) => m.id == 'story-invite7')); }
        if (scenario == 'diary') { showDiaryPage(ctx, int.tryParse(Uri.base.queryParameters['dp'] ?? '') ?? 5, found: true); }
        if (scenario == 'decpast') { game.areaBest = 2; game.currentArea = 2; game.level = 20; showDecorSheet(ctx, game, view: 0); }
        if (scenario == 'msend') { game.milestoneKey = 'area:3'; game.milestoneUntil = game.now.add(const Duration(hours: 3, minutes: 12)); showMilestoneOffer(ctx, billing, game, ending: true); }
        if (scenario == 'stend') { game.showStarterOffer(); game.starterOfferUntil = game.now.add(const Duration(hours: 20, minutes: 5)); showStarterOffer(ctx, billing, game, ending: true); }
        if (scenario == 'msoffer') { game.milestoneKey = 'area:3'; game.milestoneUntil = game.now.add(const Duration(hours: 23, minutes: 59)); showMilestoneOffer(ctx, billing, game); }
        if (scenario == 'm_far') Navigator.of(ctx).push(MaterialPageRoute<void>(builder: (_) => GardenScreen(game: game, area: game.currentArea, onVisitorTap: () {})));
        if (scenario == 'p_confirm') { HomeDebug? hd; void walk(Element e) { if (hd != null) return; if (e is StatefulElement && e.state is HomeDebug) { hd = e.state as HomeDebug; return; } e.visitChildElements(walk); } (ctx as Element).visitChildElements(walk); hd?.debugDialogs()['path']?.call(); }
        if (scenario == 'p_lms') showLandmarkSheet(ctx, game, 1);
        if (scenario == 'p_pick') showShowcaseSheet(ctx, game, onPick: (_) {});
        if (scenario == 'p_lm') { final lv = int.parse(Uri.base.queryParameters['lv'] ?? '10'); game.landmarks[0] = lv; showLandmarkGrowth(ctx, 0, lv); }
        if (scenario == 'garden') Navigator.of(ctx).push(MaterialPageRoute<void>(builder: (_) => GardenScreen(game: game, area: game.currentArea, onVisitorTap: () {})));
        if (scenario == 'decor') showDecorSheet(ctx, game);
        if (scenario == 'bulk') { game.markEventStorySeen('meet:2'); if (Uri.base.queryParameters['all'] == '1') { game.placed.clear(); game.stars = 99999; game.areaBest = 3; game.renewCount = 2; for (final d in Garden.areaAt(game.currentArea).decor) { final f = d.bringsFriend; if (f != null) game.friends.add(f); } } game.placeAllDecor(); }
        if (Uri.base.queryParameters['sheet'] == 'book') showCollectionSheet(ctx, game);
        if (scenario == 'carddet') { final q = Uri.base.queryParameters; showCardDetail(ctx, PhotoCard(q['f'] ?? 'bori', q['o'] ?? '', q['b'] ?? 'yard', CardGrade.values[int.parse(q['g'] ?? '0')], CardEffect.values[int.parse(q['e'] ?? '0')]), 1, {}); }
        if (scenario == 'party') { game.renewCount = 3; game.keepsakes.addAll(['k1', 'k2']); game.upgrades[UpgradeType.basketTier] = 11; game.lifetimeCoins = 4.6e12; game.currentArea = game.renewNeedArea; game.areaBest = game.currentArea; final n = game.renew(); debugPrint('renew n=$n'); if (game.lastRenewGift != null) showRenewParty(ctx, game, game.lastRenewGift!); }
        if (Uri.base.queryParameters['gv'] != null) Navigator.of(ctx).push(MaterialPageRoute<void>(builder: (_) => GardenScreen(game: game, area: int.parse(Uri.base.queryParameters['gv']!), onVisitorTap: () {})));
        if (scenario == 'settings') UpdateService.instance.phase = UpdatePhase.available;
        if (scenario == 'settings') showSettingsSheet(ctx, listen: game, game: game, version: '1.0.21 (1040)', accountSection: () => SetColumn(children: [Text(tr('account.guest'), style: const TextStyle(fontSize: 17)), if (L10n.instance.lang == 'ko') SetButton('[[kakao]] ${tr('account.linkKakao')}', onPressed: () {}), SetButton('[[google]] ${tr('account.linkGoogle')}', onPressed: () {}), SetButton(tr('account.logout'), onPressed: () {}), SetButton(tr('account.delete'), kind: SetKind.danger, onPressed: () => showDialog<bool>(context: ctx, builder: (c) => GameDialog(content: IconText(tr('account.deleteConfirm')), actions: [TextButton(onPressed: () => Navigator.pop(c), child: IconText(tr('common.cancel'))), FilledButton(style: dangerButton(), onPressed: () => Navigator.pop(c), child: IconText(tr('account.deleteYes')))])))]));
        if (scenario == 'autofx') {
          BoardView.debugAutoFx(Uri.base.queryParameters['fx'] ?? 'fill');
          game.upgrades[UpgradeType.autoMerge] = 60; game.highest[Chain.flower] = 10; game.highest[Chain.snack] = 10; game.upgrades[UpgradeType.autoSpawn] = 40; game.autoSpawnOn = true; game.energy = 100;
          game.board.fillRange(0, game.board.length, null);
          game.board[7] = Item(9101, Chain.flower, 2); game.board[8] = Item(9102, Chain.flower, 2);
          game.board[13] = Item(9103, Chain.snack, 3); game.board[14] = Item(9104, Chain.snack, 3);
          game.notifyListeners();
          Timer.periodic(const Duration(milliseconds: 100), (_) => game.tick(0.1));
        }
        if (scenario == 'newarea') { game.basketsSeen; game.currentArea = 2; game.level = 12; showNewAreaDialog(ctx, game, 2, again: Uri.base.queryParameters['again'] == '1'); }
        if (scenario == 'p_yard') { Navigator.of(ctx).push(MaterialPageRoute<void>(builder: (_) => GardenScreen(game: game, area: 0, onVisitorTap: () {}))); }
        if (scenario == 'enlow') { game.areaBest = 1; game.energyBundleDay = ''; HomeDebug? hd; void walk(Element e) { if (hd != null) return; if (e is StatefulElement && e.state is HomeDebug) { hd = e.state as HomeDebug; return; } e.visitChildElements(walk); } (ctx as Element).visitChildElements(walk); hd?.debugDialogs()['energyLow']?.call(); }
        if (scenario == 'dbg') { HomeDebug? hd; void walk(Element e) { if (hd != null) return; if (e is StatefulElement && e.state is HomeDebug) { hd = e.state as HomeDebug; return; } e.visitChildElements(walk); } (ctx as Element).visitChildElements(walk); hd?.debugDialogs()[Uri.base.queryParameters['d'] ?? '']?.call(); }
        if (scenario == 'joined') { showFriendJoined(ctx, Uri.base.queryParameters['f'] ?? 'kwak'); }
        if (scenario == 'gfirst') { game.currentArea = 0; Navigator.of(ctx).push(MaterialPageRoute<void>(builder: (_) => GardenScreen(game: game, area: 0, onVisitorTap: () {}))); }
        if (scenario == 'fx2') {
          game.board.fillRange(0, game.board.length, null);
          game.board[7] = Item(9011, Chain.flower, 4); for (var lv = 1; lv <= 4; lv++) { game.board[23 + lv] = Item(9020 + lv, Chain.snack, lv); } game.board[8] = Item(9012, Chain.flower, 4);
          game.notifyListeners();
          Future.delayed(const Duration(seconds: 3), () => game.move(8, 7));
          Future.delayed(const Duration(milliseconds: 5500), () { GameState.debugAlwaysLucky = true; game.tapSpawner(); GameState.debugAlwaysLucky = false; });
          Future.delayed(const Duration(seconds: 8), () { SpendFloat.lastTap = const Offset(206, 330); SpendFloat.show(Overlay.of(ctx), 'star', 5); });
          Future.delayed(const Duration(milliseconds: 9800), () { SpendFloat.lastTap = const Offset(206, 330); SpendFloat.show(Overlay.of(ctx), 'diamond', 30); });
        }
        if (scenario == 'bitem') showItemInfo(ctx, Chain.flower, 4, true);
        if (scenario == 'bunk') showItemInfo(ctx, Chain.tea, 9, false);
        if (scenario == 'bseason') { final a = game.currentArea; final st = int.tryParse(Uri.base.queryParameters['st'] ?? '') ?? game.seasonStyleNow; for (final i in [0, 2, 5].take(int.tryParse(Uri.base.queryParameters['own'] ?? '') ?? 3)) { game.ownedStyles.add('$a:$i:$st'); } showSeasonInfo(ctx, game, a, st); }
        if (scenario == 'pval') { game.recordAd(AdKind.energy); showPassSheet(ctx, game); }
        if (scenario == 'gv') { game.visitorUntil = game.now.add(const Duration(seconds: 60)); Navigator.of(ctx).push(MaterialPageRoute<void>(builder: (_) => GardenScreen(game: game, area: game.currentArea, onVisitorTap: () {}))); }
        if (scenario == 'spfx') {
          final a = Uri.base.queryParameters['a'] ?? '1';
          game.tutorial = 99;
          game.board.fillRange(0, game.board.length, null);
          final cells = (game.unlockedCells.toList()..sort());
          final fill = [Item(9101, Chain.snack, 3), Item(9102, Chain.flower, 4), null, Item(9103, Chain.snack, 5), null, Item(9104, Chain.flower, 2), null, null, Item(9105, Chain.snack, 6), null, null, Item(9106, Chain.flower, 3)];
          for (var i = 0; i < fill.length && i < cells.length; i++) { game.board[cells[i]] = fill[i]; }
          if (a == '7') game.specialSeen.addAll([1, 2]);
          final m1 = 14, m2 = 15; game.highest[Chain.flower] = 12; game.seenHighest[Chain.flower] = 12;
          if (a == '3' || a == '5' || a == '6') { game.board[m1] = Item(9201, Chain.flower, 7, special: 1); game.board[m2] = Item(9202, Chain.flower, 7); }
          if (a == '4') { game.board[m1] = Item(9201, Chain.flower, 6, special: 2); game.board[m2] = Item(9202, Chain.flower, 6); }
          if (a == '9') { game.highest[Chain.flower] = 7; game.board[m1] = Item(9201, Chain.flower, 7); game.board[m2] = Item(9202, Chain.flower, 7); game.board[cells[2]] = Item(9301, Chain.snack, 3); }
          game.notifyListeners();
          Future.delayed(const Duration(milliseconds: 1500), () {
            switch (a) {
              case '1' || '7': game.debugNextSpecial = 1; game.spawnForTest(); game.notifyListeners();
              case '2': game.debugNextSpecial = 2; game.spawnForTest(); game.notifyListeners();
              case '3': game.debugNextGift = Reward(coins: 12400); game.move(m1, m2);
              case '4': game.move(m1, m2);
              case '9': if (Uri.base.queryParameters['go'] == '1') game.move(m1, m2);
              case '5': game.debugNextGift = const Reward(gems: 1); game.move(m1, m2);
              case '6': game.debugNextGift = const Reward(energy: 6); game.move(m1, m2);
            }
          });
        }
        if (scenario == 'fx') {
          game.board.fillRange(0, game.board.length, null);
          game.board[0] = Item(9001, Chain.flower, 2); game.board[1] = Item(9002, Chain.flower, 2);
          game.board[3] = Item(9003, Chain.tea, 5); game.board[4] = Item(9004, Chain.tea, 5);
          game.board[12] = Item(9005, Chain.snack, 8); game.board[13] = Item(9006, Chain.snack, 8);
          game.board[20] = Item(9007, Chain.stardust, 3);
          game.notifyListeners();
          Future.delayed(const Duration(seconds: 3), () => game.move(1, 0));
          Future.delayed(const Duration(milliseconds: 4500), () => game.move(4, 3));
          Future.delayed(const Duration(seconds: 6), () => game.move(13, 12));
          Future.delayed(const Duration(milliseconds: 7500), () => game.debugEmit(LuckySpawnEvent(20)));
          Future.delayed(const Duration(seconds: 10), () { SpendFloat.lastTap = const Offset(206, 300); SpendFloat.show(Overlay.of(ctx), 'star', 5); });
          Future.delayed(const Duration(milliseconds: 11500), () { SpendFloat.lastTap = const Offset(300, 120); SpendFloat.show(Overlay.of(ctx), 'gem', 30); });
        }
        if (scenario == 'style') { final a = game.currentArea; for (final i in [0, 2]) { game.ownedStyles.add('$a:$i:2'); } for (final i in [1, 3, 5]) { game.ownedStyles.add('$a:$i:1'); } for (final i in [0, 1, 2]) { game.ownedStyles.add('$a:$i:${game.seasonStyleNow}'); } game.coins = 1e7; showStyleSheet(ctx, game, a, 4); }
        if (scenario == 'd158b' || scenario == 'd158c') {
          game.highest[Chain.flower] = 22; game.highest[Chain.snack] = 16; game.highest[Chain.tea] = 9;
          game.claimBookRow(Chain.flower, 0); game.claimBookRow(Chain.flower, 1); game.claimBookRow(Chain.flower, 3);
          game.album.addAll(['${game.friends.first}:winter:0', '${game.friends.last}:autumn:1', 'kwak:spring:2']); if (Uri.base.queryParameters['sv'] == '1') game.souvenirs.add('onsen');
          for (var i = 0; i < 5; i++) { game.stampDays.add('2026-12-0$i'); }
          if (scenario == 'd158b') showCollectionSheet(ctx, game); else showCheckInSheet(ctx, game);
        }
        if (scenario.startsWith('card') || scenario == 'bookrule' || scenario == 'evgarden') {
          final rng = Random(7);
          // gc=all: 깜짝 손님 카드 열여섯 장만 (사진첩에서 보기)
          if (Uri.base.queryParameters['gc'] == 'all') { for (final f in Friends.guests) { for (final c in PhotoCards.guest(f.id)) { game.addCard(c, 'card.src.guest'); } } if (scenario == 'cards') { showCardAlbum(ctx, game); return; } }
          for (var i = 0; i < 40; i++) { game.rollCard('card.src.stamp'); }
          game.addCard(const PhotoCard('dubu', '', 'starry_hill', CardGrade.rainbow, CardEffect.energyRegen), 'card.src.pack');
          game.addCard(const PhotoCard('dubu', '', 'starry_hill', CardGrade.rainbow, CardEffect.energyRegen), 'card.src.pack');
          rng.nextInt(2);
          game.eventGardens['onsen'] = {0, 2, 5};
          EventPass.debugEvent = EventPass.events.first;
          game.stars = 140;
          if (game.level < 5) game.level = 12;
          if (scenario == 'cardget') { final gq = int.tryParse(Uri.base.queryParameters['g'] ?? ''); final c = gq == null ? game.rollCard('card.src.stamp') : PhotoCard('nabi', 'winter', 'snow_village', CardGrade.values[gq], CardEffect.coins, pose: 'wave'); showCardOpening(ctx, c, owned: game.cards, source: tr('card.src.stamp'), onAlbum: () {}); }
          if (scenario == 'cards') showCardAlbum(ctx, game);
          if (scenario == 'bookrule') showCollectionSheet(ctx, game);
          if (scenario == 'evgarden') openEventGarden(ctx, game, 'onsen');
        }
        if (scenario == 'evsheet') { EventPass.debugEvent = EventPass.byId(Uri.base.queryParameters['ev'] ?? 'onsen')!; game.level = 12; game.stars = 90; game.eventStorySeen.add('${EventPass.debugEvent!.id}:0'); game.currentEvent; if (Uri.base.queryParameters['up'] != null) { final d = game.now; game.eventDay = '${d.year}-${d.month}-${d.day}'; game.questDay = game.eventDay; game.questCounts[QuestKind.visit] = 2; game.questCounts[QuestKind.merge] = 30; if (Uri.base.queryParameters['up'] == '3') game.questCounts[QuestKind.spark] = 5; } game.eventStep = int.tryParse(Uri.base.queryParameters['step'] ?? '') ?? game.eventStep; if (Uri.base.queryParameters['pass'] == '1') game.grantEventPass(); showEventSheet(ctx, billing, game, watchAd: (_) async => true, tab: int.tryParse(Uri.base.queryParameters['tab'] ?? '')); }
        // 패스를 산 직후 (D-465): step=지나온 칸, passgarden = 정원 패스
        if (scenario == 'passbuy') { EventPass.debugEvent = EventPass.byId(Uri.base.queryParameters['ev'] ?? 'onsen')!; game.level = 12; game.currentEvent; game.eventStep = int.tryParse(Uri.base.queryParameters['step'] ?? '') ?? 6; game.grantEventPass(); showEventPassOpened(ctx, game, EventPass.debugEvent!); }
        // 하루 한 칸 (D-465): step=오른 칸, pass=1
        if (scenario == 'evday') { EventPass.debugEvent = EventPass.byId(Uri.base.queryParameters['ev'] ?? 'onsen')!; game.level = 12; game.currentEvent; game.eventStep = int.tryParse(Uri.base.queryParameters['step'] ?? '') ?? 1; for (var i = 0; i < game.eventStep - 1; i++) { game.claimEventStep(i, premium: false); } if (Uri.base.queryParameters['pass'] == '1') game.grantEventPass(); showEventDay(ctx, game, EventPass.debugEvent!); }
        if (scenario == 'newyear') showNewYear(ctx, game);
        if (scenario == 'passgarden') showGardenPassOpened(ctx);
        if (scenario == 'starter') showStarterOffer(ctx, billing, game);
        if (scenario == 'evhome') { EventPass.debugEvent = EventPass.byId(Uri.base.queryParameters['ev'] ?? 'onsen')!; if (game.level < 5) game.level = 12; game.stars = int.tryParse(Uri.base.queryParameters['stars'] ?? '') ?? 140; if (Uri.base.queryParameters['stars'] != null) game.markEventNotice(EventPass.debugEvent!.id); game.eventGardens[EventPass.debugEvent!.id] = {0, 2, 5}; openEventGarden(ctx, game, EventPass.debugEvent!.id); }
        if (scenario == 'ccfull') { EventPass.debugEvent = EventPass.events.firstWhere((e) => e.id == 'cocoa'); if (game.level < 5) game.level = 12; game.stars = 140; game.eventGardens['cocoa'] = {0, 1, 2, 3, 4, 5, 6, 7}; openEventGarden(ctx, game, 'cocoa'); }
        if (scenario == 'evfull') { EventPass.debugEvent = EventPass.byId(Uri.base.queryParameters['ev'] ?? 'onsen')!; if (game.level < 5) game.level = 12; game.stars = 140; game.eventGardens[EventPass.debugEvent!.id] = {0, 1, 2, 3, 4, 5, 6, 7}; openEventGarden(ctx, game, EventPass.debugEvent!.id); }
        if (scenario == 'nlast') { EventPass.debugEvent = EventPass.events.first; showEventLastDay(ctx, game, EventPass.events.first, onGo: () {}); }
        // 정원 패스 구독 중의 이벤트 패스 할인: duo = 창, duocard = 상점 카드
        if (scenario == 'duo' || scenario == 'duocard') { game.passUntil = game.now.add(const Duration(days: 20)); final e = EventPass.debugEvent = EventPass.byId(Uri.base.queryParameters['ev'] ?? 'onsen')!; if (scenario == 'duo') { showBundle(ctx, billing, game, (b, g) => eventDuoBundle(b, g, e)); } else { showDialog<void>(context: ctx, builder: (_) => Center(child: SizedBox(width: 330, child: Material(type: MaterialType.transparency, child: BundleCard(eventDuoBundle(billing, game, e), billing: billing))))); } }
        if (scenario == 'npass') { EventPass.debugEvent = EventPass.byId(Uri.base.queryParameters['ev'] ?? 'onsen')!; showEventPassPromo(ctx, game, EventPass.debugEvent!, onGo: () {}); }
        if (scenario == 'ngp') { showGardenPassPromo(ctx, billing, game); }
        if (scenario == 'notice') { EventPass.debugEvent = EventPass.events.first; showEventNotice(ctx, EventPass.events.first, onGo: () {}); }
        
        if (scenario == 'book2') { game.highest[Chain.flower] = 12; game.seenHighest[Chain.flower] = 12; final before = Map<Chain, int>.of(game.seenHighest); before[Chain.flower] = 10; game.markBookSeen(); showCollectionSheet(ctx, game, seenBefore: before); }
        if (scenario == 'bookready') { game.highest[Chain.flower] = 20; game.seenHighest[Chain.flower] = 20; for (var r = 0; r < 3; r++) { game.claimBookRow(Chain.flower, r); } showCollectionSheet(ctx, game); }
        if (scenario == 'book') { final before = Map<Chain, int>.of(game.seenHighest); before[Chain.flower] = (game.highest[Chain.flower] ?? 3) - 2; before[Chain.snack] = (game.highest[Chain.snack] ?? 3) - 1; showCollectionSheet(ctx, game, seenBefore: before); }
        if (scenario == 'ach') showAchievementsSheet(ctx, game);
        if (scenario == 'mail' || scenario == 'mailn' || scenario == 'mailu') {
          game.addMail(Mail(id: 'notice-maint', kind: MailKind.notice, from: 'team', titleKey: '', text: {'en': 'Maintenance on Nov 30'}[lang] ?? '11월 30일 점검 안내', body: {'en': 'We will update the servers on Nov 30, 02:00-04:00.\nYour progress stays safe.\n\nAfter maintenance we will send everyone some energy!'}[lang] ?? '11월 30일 새벽 2시 ~ 4시에 서버 점검이 있어요.\n점검 중에도 진행은 안전하게 저장돼요.\n\n점검이 끝나면 모두에게 에너지를 보내 드릴게요!', reward: const Reward(energy: 30), at: now.subtract(const Duration(hours: 1))));
          game.addUpdateMail(1020, '1.3.0');
          game.mail.firstWhere((m) => m.id == 'g1').claimed = true;
          if (scenario == 'mail') showMailSheet(ctx, game);
          if (scenario == 'mailn') showMailDetail(ctx, game, game.mail.firstWhere((m) => m.id == 'notice-maint'));
          if (scenario == 'mailu') showMailDetail(ctx, game, game.mail.firstWhere((m) => m.id == 'update-1020'));
        }
        if (scenario == 'mailp') { game.addMail(Mail(id: 'pass-20261215', kind: MailKind.notice, from: 'team', titleKey: 'mail.passDaily', reward: const Reward(gems: 10), at: now)); if (Uri.base.queryParameters['list'] == '1') { showMailSheet(ctx, game); } else { showMailDetail(ctx, game, game.mail.firstWhere((m) => m.id == 'pass-20261215')); } }
        if (scenario == 'friends') showFriendsSheet(ctx, social, game);
        if (scenario == 'visit') showVisitSheet(ctx, social, game, social.friends.first);
        if (scenario == 'bend') { if (game.level < 5) game.level = 12; game.boosts[BoostKind.coins] = game.now.add(const Duration(seconds: 2)); game.boostGains[BoostKind.coins] = 3200; game.tick(0.1); Future.delayed(const Duration(seconds: 3), () { now = now.add(const Duration(seconds: 5)); game.tick(0.1); }); }
        if (scenario == 'bendE') { if (game.level < 5) game.level = 12; game.boosts[BoostKind.energy] = game.now.add(const Duration(seconds: 2)); game.boostGains[BoostKind.energy] = 14; game.tick(0.1); Future.delayed(const Duration(seconds: 3), () { now = now.add(const Duration(seconds: 5)); game.tick(0.1); }); }
        if (scenario == 'btrial') { if (game.level < 5) game.level = 12; }
        if (scenario == 'bhome') { if (game.level < 5) game.level = 12; game.boosts[BoostKind.coins] = game.now.add(const Duration(minutes: 23)); game.boosts[BoostKind.lucky] = game.now.add(const Duration(minutes: 8)); final c = game.board.indexWhere((x) => x == null); if (c >= 0) game.board[c] = Item(9999, Chain.values.first, 3, bubbleUntil: game.now.add(const Duration(minutes: 9)), boost: BoostKind.energy); }
        if (scenario == 'boost') showBoostSheet(ctx, game, watchAd: (_) async => true, adFree: false);
        if (scenario == 'outfitshop' || scenario == 'outfitset') { game.gems = 1240; game.friends.addAll(['bori', 'dubu', 'nabi', 'kwak']); game.ownedOutfits.add('dubu:pajama'); game.outfits['nabi'] = 'pajama'; game.ownedOutfits.add('nabi:pajama'); if (scenario == 'outfitshop') { showShopSheet(ctx, billing, game, watchAd: (_) async => true); } else { showOutfitSetSheet(ctx, game, Outfits.byId(Uri.base.queryParameters['o'] ?? 'pajama')!); } }
        if (scenario == 'sky' && Uri.base.queryParameters['toast'] == '1') Future.delayed(const Duration(seconds: 5), () => TopToast.show(ctx, skyRumors[Uri.base.queryParameters['k'] ?? 'night']!.replaceAll('\n', ' ')));
        if (scenario == 'wardrobe') { game.friends.add('bori'); game.ownedOutfits.add('bori:starlight'); showOutfitSheet(ctx, game, Friends.byId('bori')); }
        if (scenario == 'update') { final st = Uri.base.queryParameters['st'] ?? 'prompt'; final u = UpdateService.instance; if (st == 'prompt') { showUpdatePrompt(ctx); } else if (st == 'pill') { u.phase = UpdatePhase.downloading; u.bytes = 27; u.total = 60; u.notifyListeners(); } else { u.phase = UpdatePhase.downloaded; u.notifyListeners(); showUpdateReady(ctx); } }
        if (scenario == 'upgbulk') { game.coins = 5e9; game.level = 40; game.upgrades[UpgradeType.basketTier] = 3; game.basketStep = 2; showUpgradesSheet(ctx, game); }
        if (scenario == 'upgamount' || scenario == 'upgamountspark') { game.coins = 3e9; game.level = 30; game.upgrades[UpgradeType.basketTier] = 12; game.basketStep = 6; game.upgrades[UpgradeType.flowerPower] = 21; showUpgradesSheet(ctx, game); Future.delayed(const Duration(milliseconds: 600), () { if (ctx.mounted) showUpgradeAmount(ctx, game, scenario == 'upgamount' ? UpgradeType.flowerPower : UpgradeType.flowerSpark); }); }
        if (scenario == 'refill' || scenario == 'refill2') { game.stats[Stat.daysPlayed] = 1; game.energy = 0; game.firstDayRefills = scenario == 'refill2' ? 1 : 0; for (var i = 0; i < game.board.length; i += 2) { game.board[i] = null; } game.notifyListeners(); }
        if (scenario == 'beg2') { game.addMail(Mail(id: 'beginner-2', kind: MailKind.notice, from: 'bori', titleKey: 'mail.beginner2', bodyKey: 'mail.beginner2Body', reward: Beginner.day2, at: now)); showMailDetail(ctx, game, game.mail.firstWhere((m) => m.id == 'beginner-2')); }
        if (scenario == 'upgfriend') { game.coins = 3e9; game.level = 30; game.upgrades[UpgradeType.basketTier] = 12; for (final (i, f) in ['bori', 'dubu', 'kwak', 'nabi', 'dotori'].indexed) { if (!game.friends.contains(f)) game.friends.add(f); game.friendLevels[f] = [19, 45, 60, 8, 33][i]; game.deliveries[f] = [22, 50, 240, 9, 34][i] * Friends.deliveriesPerAffection; } showUpgradesSheet(ctx, game); }
        if (scenario == 'comp312' || scenario == 'mail121') { game.addMail(Mail(id: 'comp-312', kind: MailKind.notice, from: 'team', titleKey: 'mail.comp312Title', bodyKey: 'mail.comp312', reward: const Reward(gems: 100), at: now)); game.addUpdateMail(1121, '1.2.1'); showMailDetail(ctx, game, game.mail.firstWhere((m) => m.id == (scenario == 'comp312' ? 'comp-312' : 'update-1121'))); }
        // D-431 긴 경제: econ (강화 창, far=1 이면 늦은 회차) · econseed (씨앗 강화) · econrenew (재단장 조건)
        if (scenario.startsWith('econ')) { final far = Uri.base.queryParameters['far'] == '1'; Tuning.orchardOpen = true; game.renewCount = far ? 9 : 4; game.level = far ? 70 : 34; game.areaBest = 6; game.currentArea = 4; game.coins = far ? 4e13 : 6e8; game.upgrades[UpgradeType.basketTier] = far ? 24 : 12; game.basketStep = 3; for (final u in [UpgradeType.flowerPower, UpgradeType.snackPower, UpgradeType.teaPower, UpgradeType.stardustPower]) { game.upgrades[u] = far ? 60 : 21; } game.upgrades[UpgradeType.orderStars] = far ? 22 : 6; game.upgrades[UpgradeType.energyRegen] = 9; game.upgrades[UpgradeType.offlineCap] = 7; for (var a = 0; a < 5; a++) { game.landmarks[a] = (far ? 30 : 14) - 3 * a; } game.tripFastLv = far ? 12 : 3; game.tripGiftLv = far ? 21 : 5; for (final (i, f) in Friends.all.take(7).indexed) { game.friends.add(f.id); game.friendLevels[f.id] = max(0, (far ? 38 : 12) - 4 * i); game.deliveries[f.id] = Friends.deliveriesPerAffection * (i == 1 ? game.friendLevels[f.id]! : 50); } game.seedsTotal = far ? 1700 : 92; game.seeds = far ? 900 : 24; game.seedPerks[SeedPerk.incomeUp] = far ? 3 : 1; game.lifetimeCoins = 5e13; game.runStartCoins = 1e12; game.prevRunCoins = 4e12; if (scenario == 'econseed') { showSeedSheet(ctx, game); } else if (scenario == 'econrenew') { showRenewGuide(ctx, game, onRenew: () {}); } else { showUpgradesSheet(ctx, game); } }
        if (scenario == 'upgrade') { game.coins = 3e7; game.level = 30; game.upgrades[UpgradeType.basketTier] = 12; game.basketStep = 6; game.upgrades[UpgradeType.flowerPower] = 21; showUpgradesSheet(ctx, game); }
        if (scenario == 'g1') Future.delayed(const Duration(seconds: 2), () { final f = game.featuredItem; final n = itemName(Chains.item(f.$1, f.$2)); RewardPopup.showGoods(ctx, goods: [Goods(Art.item(f.$1, f.$2), n)], sub: tr('reward.toBoard', {'name': n})); });
        if (scenario == 'g2') Future.delayed(const Duration(seconds: 2), () { final o = Outfits.all.firstWhere((x) => !x.limited); final fs = ['bori','dubu','kwak','nabi','dotori']; RewardPopup.showGoods(ctx, goods: [for (final f in fs) Goods(Art.friend(Friends.byId(f), outfit: o.id), friendName(f))], sub: tr('shop.outfitBought', {'n': fs.length}), action: tr('shop.wearAll')); });
        if (scenario == 'g3') Future.delayed(const Duration(seconds: 2), () { final def = Garden.areaAt(1); RewardPopup.showGoods(ctx, goods: [for (var i = 0; i < def.decor.length; i++) Goods(Art.decorStyle(def.decor[i], 2), decorName(def.decor[i]))], sub: tr('shop.setAsk', {'n': def.decor.length}), action: tr('shop.applyAll')); });
        if (scenario == 'g4') Future.delayed(const Duration(seconds: 2), () { final f = Friends.byId(Starter.outfitFriend); final look = Art.outfitArt(f, Starter.outfit); RewardPopup.showGoods(ctx, title: tr('reward.purchase'), goods: [Goods(Art.icon('garden_pass'), tr('starter.passShort', {'d': 7})), Goods(Art.icon('diamond'), '×100'), Goods(Art.icon('energy_crate'), '×100'), Goods(Art.icon('boost_bundle'), tr('starter.boostShort', {'h': 7})), Goods(Art.icon('season_fx'), tr('starter.effectShort')), Goods(look.available ? look : Art.icon('outfit'), tr('starter.outfitShort'))], sub: tr('starter.outfitAsk', {'name': friendName(f.id)}), action: tr('shop.wearOne')); });
        if (scenario == 'g5') Future.delayed(const Duration(seconds: 2), () { final o = Outfits.all.firstWhere((x) => !x.limited); RewardPopup.showGoods(ctx, goods: [Goods(Art.friend(Friends.byId('dubu'), outfit: o.id), tr(o.key))], sub: tr('shop.wornNew', {'name': friendName('dubu')})); });
        if (scenario == 'g6') Future.delayed(const Duration(seconds: 2), () { final d = Garden.areaAt(0).decor[0]; RewardPopup.showGoods(ctx, goods: [Goods(Art.decorStyle(d, 2), tr('style.2'))], sub: tr('shop.styleNew', {'name': decorName(d)})); });
        if (scenario == 'm1b') Future.delayed(const Duration(seconds: 2), () => RewardPopup.showGoods(ctx, title: tr('reward.purchase'), goods: [Goods(Art.icon('dia_2'), '다이아 900개')], sub: '다이아가 들어왔어요!\n지금 [[diamond]] 985개'));
        if (scenario == 'm1c') Future.delayed(const Duration(seconds: 2), () => RewardPopup.showGoods(ctx, goods: [Goods(Art.icon('coins_m'), '[[coin]] 48.2K')], sub: '코인 꾸러미를 열었어요!'));
        if (scenario == 'm1d') Future.delayed(const Duration(seconds: 2), () => RewardPopup.showGoods(ctx, goods: [Goods(Art.icon('energy_crate'), '에너지 +100')], sub: '에너지를 가득 채웠어요!'));
        if (scenario == 'm1a') Future.delayed(const Duration(seconds: 2), () => RewardPopup.show(ctx, Reward(coins: 48200), title: tr('reward.bought')));
        if (scenario == 'm2b') Future.delayed(const Duration(seconds: 2), () { final def = Garden.areaAt(0); final st = Garden.seasonStyleNow; RewardPopup.showGoods(ctx, title: tr('season.title'), goods: [for (final d in def.decor) Goods(Art.decorStyle(d, st), decorName(d))], sub: tr('season.note', {'area': areaName(def), 'n': (Garden.seasonSetBonus * 100).round()})); });
        if (scenario == 'm3a' || scenario == 'm3b') { for (final f in ['dubu', 'kwak']) { final fd = Friends.byId(f); final os = Art.outfitsFor(fd); if (os.isNotEmpty) { game.ownedOutfits.add('$f:${os.first.id}'); if (!game.friends.contains(f)) game.friends.add(f); } } if (scenario == 'm3a') showWardrobePicker(ctx, game); else showOutfitSheet(ctx, game, Friends.byId('dubu')); }
        if (scenario == 'qres') Future.delayed(const Duration(seconds: 2), () => RewardPopup.showGoods(ctx, title: tr('reward.ad'), goods: [Goods(Art.icon('star'), '별 부탁 +2'), Goods(Art.icon('energy'), '에너지 +30')], sub: '부탁을 2번 더 들어줄 수 있어요!'));
        if (scenario == 'rewardp') Future.delayed(const Duration(seconds: 2), () => RewardPopup.show(ctx, const Reward(gems: 900), title: tr('reward.purchase')));
        if (scenario == 'reward') Future.delayed(const Duration(seconds: 5), () => RewardPopup.show(ctx, const Reward(energy: 20), title: '출석 선물!'));
        if (scenario == 'reward2') Future.delayed(const Duration(seconds: 5), () => RewardPopup.show(ctx, const Reward(coins: 500, energy: 50, gems: 20), title: '선물 도착!'));
        if (scenario == 'renewpre') { game.upgrades[UpgradeType.basketTier] = 9; game.lifetimeCoins = 4.4e9; showUpgradesSheet(ctx, game, onRenew: () {}); }
        if (scenario == 'renewpre10') { game.upgrades[UpgradeType.basketTier] = 10; game.lifetimeCoins = 2.67e9; showUpgradesSheet(ctx, game, onRenew: () {}); }
        // 열린 정원을 모두 가꿨을 때 (D-430): can=1 이면 재단장할 수 있을 때. home=1 이면 창 없이 홈만
        if (scenario == 'roadend') { final n = int.tryParse(Uri.base.queryParameters['ch'] ?? '') ?? 7; Garden.storyOpen = (x) => Garden.areas.indexOf(x) < n; Garden.visited = []; game.currentArea = game.areaBest = Garden.live.length - 1; game.placed = {for (var i = 0; i < Garden.slotsPerArea; i++) i}; for (var a = 0; a < Garden.live.length; a++) { game.landmarks[a] = 5; } game.renewCount = 5; game.upgrades[UpgradeType.basketTier] = 11; if (Uri.base.queryParameters['can'] == '1') game.lifetimeCoins = 4.6e12; game.notifyListeners(); if (Uri.base.queryParameters['home'] != '1') showRoadEnd(ctx, game); }
        // D-433 ~ D-438: s=fin&k=wait|soon|flower|pour|ready|credits|end|seeds|helper|fxbuy|home & ch= · n=(물) · own=1(배경 효과 가짐) · sea=1(계절 효과 켬)
        if (scenario == 'fin') {
          final q = Uri.base.queryParameters, n = int.tryParse(q['ch'] ?? '') ?? 7, k = q['k'];
          Garden.storyOpen = (x) => Garden.areas.indexOf(x) < n; Garden.visited = [];
          game.startedAt = DateTime(2026, 11, 1); game.effectOn = q['sea'] == '1' ? 'seasons' : null;
          game.currentArea = game.areaBest = n - 1; game.placed = {for (var i = 0; i < Garden.slotsPerArea; i++) i};
          for (var a = 0; a < n; a++) { game.landmarks[a] = 25; }
          game.renewCount = 9; game.level = 70; game.stars = int.tryParse(q['st'] ?? '') ?? 1500000; game.bloom = int.tryParse(q['n'] ?? '') ?? 0;
          game.coins = 4e13; game.lifetimeCoins = 4.6e20; game.seeds = 60000; game.seedsTotal = 90000; game.upgrades[UpgradeType.basketTier] = 25;
          game.upgradeBest.addAll({UpgradeType.flowerPower: 200, UpgradeType.snackPower: 190, UpgradeType.basketTier: 24});
          if (q['own'] == '1') { for (var a = 0; a < n; a++) { game.stageFx.add(Garden.areaAt(a).id); } }
          game.notifyListeners();
          if (k == 'wait') showWaiting(ctx, game);
          if (k == 'soon') showRenewGuide(ctx, game, onRenew: () {});
          if (k == 'flower') showBloom(ctx, game);
          if (k == 'pour') showPour(ctx, game.bloom);
          if (k == 'ready') showBloomReady(ctx);
          if (k == 'credits') Navigator.of(ctx).push(MaterialPageRoute<void>(builder: (_) => CreditsScreen(at: double.tryParse(q['at'] ?? ''))));
          if (k == 'end') { game.bloom = 12; game.eventStorySeen.addAll(GameState.bloomScenes); showDialog<void>(context: ctx, builder: (_) => FinaleDialog(game: game)); }
          if (k == 'seeds') showSeedSheet(ctx, game);
          if (k == 'helper') { game.seedPerks[SeedPerk.autoBuy] = 1; showUpgradesSheet(ctx, game, onRenew: () {}); }
          if (k == 'fxbuy') showStageFxBuy(ctx, game, n - 1);
          // 떡 (D-440): ch=10 이상. mochi = 바구니를 고른 정원 화면, basket = 새 바구니 창, mbook = 도감, mup = 강화 창
          if (const ['mochi', 'basket', 'mbook', 'mup'].contains(k)) {
            for (var i = 0; i < 12; i++) { game.board[i + 6] = Item(7000 + i, i.isEven ? Chain.mochi : Chain.fruit, 1 + i); }
            game.highest[Chain.mochi] = 21; game.highest[Chain.fruit] = 20; game.selectBasket(6);
            if (k == 'basket') showNewBasketDialog(ctx, [6]);
            if (k == 'mbook') showCollectionSheet(ctx, game);
            if (k == 'mup') showUpgradesSheet(ctx, game, onRenew: () {});
          }
        }
        if (scenario == 'renew') { game.currentArea = game.renewNeedArea; game.upgrades[UpgradeType.basketTier] = 11; game.lifetimeCoins = 4.6e12; showUpgradesSheet(ctx, game, onRenew: () {}); }
        if (scenario == 'd178merge') { showNewBasketDialog(ctx, [4]); }
        if (scenario == 'decormix') { for (var i = 0; i < 8; i++) { if (game.isPlaced(0, i)) { final st = const [1, 0, 2, 3, 2, 1, 0, 2][i]; if (st > 0) { game.ownedStyles.add('0:$i:$st'); game.decorStyle['0:$i'] = st; } } } showDecorSheet(ctx, game, view: 0); }
        if (scenario == 'd178album') { game.renewCount = 3; game.level = 30; game.areaBest = 3; game.gardens.add(const GardenSnap(run: 1, areas: 2, placed: [0, 1, 2], day: '2026-12-01', styles: {})); game.gardens.add(const GardenSnap(run: 2, areas: 3, placed: [], day: '2026-12-05', styles: {})); showGardenAlbum(ctx, game); }
        if (scenario == 'd178card') { game.renewCount = 3; game.upgrades[UpgradeType.basketTier] = 17; game.lifetimeCoins = 4.6e12; game.gardens.add(const GardenSnap(run: 2, areas: 3, placed: [], day: '2026-12-05', styles: {})); showUpgradesSheet(ctx, game, onRenew: () {}); }
        if (scenario == 'renews') { game.upgrades[UpgradeType.basketTier] = 11; game.lifetimeCoins = 4.6e12; game.currentArea = game.renewNeedArea; game.renew(); showRenewStart(ctx, game); }
        if (scenario == 'seedguide') { game.upgrades[UpgradeType.basketTier] = 11; game.lifetimeCoins = 4.6e12; game.currentArea = game.renewNeedArea; game.renew(); showSeedSheet(ctx, game, guide: true); }
        if (scenario == 'renewc') { game.upgrades[UpgradeType.basketTier] = 11; game.lifetimeCoins = 4.6e12; if (Uri.base.queryParameters['save'] == '1') game.coins = 2.3e12; game.currentArea = game.renewNeedArea; showRenewConfirm(ctx, game, adFree: false); }
        if (scenario == 'renewd') { game.upgrades[UpgradeType.basketTier] = 11; game.lifetimeCoins = 4.6e12; final n = game.renew(); if (n > 0) showRenewParty(ctx, game, game.lastRenewGift!); }
        if (scenario == 'seeds') { game.seeds = 240; game.seedsTotal = 400; game.renewCount = 5; game.seedPerks[SeedPerk.startBasket] = 4; game.seedPerks[SeedPerk.autoBuy] = 0; game.seedPerks[SeedPerk.mastery] = 2; showSeedSheet(ctx, game); }
        if (scenario == 'upglock') { game.upgrades[UpgradeType.basketTier] = 11; game.lifetimeCoins = 4.6e12; game.currentArea = game.renewNeedArea; game.renew(); game.coins = 1e6; showUpgradesSheet(ctx, game); }
        if (scenario == 'rguide') { game.renewCount = int.tryParse(Uri.base.queryParameters['run'] ?? '') ?? 3; game.seedsTotal = game.renewCount * 120; game.keepsakes.addAll(['k1', 'k2']); game.ownedOutfits.addAll(['bori:sprout','dubu:bee']); game.areaBest = 4; game.currentArea = 3; game.upgrades[UpgradeType.basketTier] = 11; game.lifetimeCoins = 9e11; game.seeds = 12; game.gardens.add(const GardenSnap(run: 2, areas: 4, placed: [], day: '2026-12-05', styles: {})); showUpgradesSheet(ctx, game, onRenew: () {}); Future.delayed(const Duration(milliseconds: 900), () => showRenewGuide(ctx, game, onRenew: () {})); }
        if (scenario == 'rguideok') { game.renewCount = 2; game.keepsakes.add('k1'); game.areaBest = 4; game.currentArea = game.renewNeedArea; game.upgrades[UpgradeType.basketTier] = 11; game.lifetimeCoins = 4.6e12; game.seeds = 4; showRenewGuide(ctx, game, onRenew: () {}); }
        if (scenario == 'rguide1') { game.upgrades[UpgradeType.basketTier] = 8; game.lifetimeCoins = 1e9; game.currentArea = 2; showRenewGuide(ctx, game, onRenew: () {}); }
        if (scenario == 'renewrow') { game.renewCount = int.tryParse(Uri.base.queryParameters['run'] ?? '') ?? 3; game.seedsTotal = game.renewCount * 120; game.keepsakes.addAll(['k1', 'k2']); game.areaBest = 4; game.currentArea = 3; game.upgrades[UpgradeType.basketTier] = 11; game.lifetimeCoins = 9e11; showUpgradesSheet(ctx, game, onRenew: () {}); }
        if (scenario == 'renewc3') { game.renewCount = 3; game.keepsakes.addAll(['k1', 'k2']); game.upgrades[UpgradeType.basketTier] = 11; game.lifetimeCoins = 4.6e12; game.currentArea = game.renewNeedArea; showRenewConfirm(ctx, game, adFree: false); }
        if (scenario == 'showcase') { game.renewCount = 4; game.areaBest = 4; game.currentArea = 3; game.keepsakes.addAll(['k1','k2','k3']); game.landmarks[0] = 12; game.eventGardens[EventGardens.all.first.event] = {0, 1, 2}; game.setFieldLandmark(-3); game.setShowcase(FieldGarden.view); showShowcaseSheet(ctx, game, onPick: (_) {}); }
        if (scenario == 'keepmail') { game.renewCount = 4; game.loadJson(game.toJson()); final m = game.mail.firstWhere((m) => m.id.startsWith('keepsakes')); showMailDetail(ctx, game, m); }
        if (scenario == 'wardrobe') { game.keepsakes.add('k1'); game.ownedOutfits.add('bori:sprout'); if (Uri.base.queryParameters['all'] == '1') { game.friends.add('bori'); for (final o in Art.outfitsFor(Friends.byId('bori'))) { game.ownedOutfits.add('bori:${o.id}'); } } showOutfitSheet(ctx, game, Friends.byId('bori')); }
        if (scenario == 'field' || scenario == 'fieldhome' || scenario == 'fieldempty') {
          game.renewCount = 4; game.areaBest = 4; game.currentArea = 1; game.level = 14; game.markGardenPassPromo(); for (final t in ['offlineCap','autoMerge','autoSpawn','upgrades','spawnLevel']) { game.markTip(t); }
          game.keepsakes.addAll(['k1', 'k2', 'k3']); game.landmarks[0] = 12; game.landmarks[1] = 3;
          game.souvenirs.add('onsen');
          final late = Uri.base.queryParameters['late'] == '1';
          if (late) { game.renewCount = 31; game.keepsakes.addAll(['k5', 'k7', 'k13', 'k16', 'k20', 'k25', 'k30']); }
          if (scenario != 'fieldempty') {
            final o = game.fieldCatalog;
            for (final x in o.take(7)) { game.fieldAdd(x); }
            game.setFieldLandmark(late ? -16 : Uri.base.queryParameters['lm'] == 'f' ? -3 : 0);
            game.setFieldBg(late ? 'renew_meadow' : 'renew_studio');
            if (late) { for (final x in game.fieldCatalog.where((x) => x.key.contains('renew_lantern'))) { game.fieldAdd(x); } }
          }
          if (scenario == 'fieldhome') { HomeDebug? hd; void walk(Element e) { if (hd != null) return; if (e is StatefulElement && e.state is HomeDebug) { hd = e.state as HomeDebug; return; } e.visitChildElements(walk); } (ctx as Element).visitChildElements(walk); hd?.debugDialogs()['fieldView']?.call(); }
          else { showFieldEditor(ctx, game); }
        }
        // 졸업 정원 이번 주 주제 (1.3.0): 첫 재단장을 막 한 유저. fieldnew 처음 · fieldweek 3개 놓음 · fieldready 완성 · fieldwon 받은 뒤 · fieldpill 홈 · fieldsheet 꾸미기 창 (&w=주제 순서)
        if (const {'fieldnew', 'fieldweek', 'fieldready', 'fieldwon', 'fieldpill', 'fieldsheet'}.contains(scenario)) {
          game.renewCount = 2; game.keepsakes.add('k1'); game.areaBest = 4; game.currentArea = 0; game.level = 21; game.markFieldIntroSeen(); game.markGardenPassPromo(); for (final t in ['offlineCap','autoMerge','autoSpawn','upgrades','spawnLevel']) { game.markTip(t); }
          game.landmarks[0] = 12; game.landmarks[1] = 3;
          game.debugFieldWeek = int.tryParse(Uri.base.queryParameters['w'] ?? '');
          final th = game.fieldTheme!;
          void put(int n) { for (final o in game.fieldCatalog.where((o) => th.fits(o.def.id) && !game.fieldHas(o.key)).toList()) { if (game.fieldThemePieces(th).length >= n) break; game.fieldAdd(o); } }
          if (scenario == 'fieldweek' || scenario == 'fieldpill') { game.setFieldBg(th.bg); put(3); }
          if (scenario == 'fieldready' || scenario == 'fieldwon') { game.setFieldBg(th.bg); put(5); }
          if (scenario == 'fieldwon') game.claimFieldTheme();
          if (scenario == 'fieldpill') { HomeDebug? hd; void walk(Element e) { if (hd != null) return; if (e is StatefulElement && e.state is HomeDebug) { hd = e.state as HomeDebug; return; } e.visitChildElements(walk); } (ctx as Element).visitChildElements(walk); hd?.debugDialogs()['fieldView']?.call(); }
          else if (scenario == 'fieldsheet') { showDecorSheet(ctx, game, view: FieldGarden.view); }
          else { showFieldEditor(ctx, game); }
        }
        // 친구 사진관 (1.3.0): photo = 사진관, photoin = 옷장 위 입구
        if (scenario == 'photo' || scenario == 'photoin') {
          ShareInfo.code = () => 'K7MP24QX';
          Tuning.orchardOpen = true; game.level = 30; game.currentArea = 4; game.areaBest = 4; game.placed = {0, 1, 2, 3, 4, 5}; game.gems = 340;
          game.friends.addAll(['bori', 'dubu', 'kwak', 'nabi', 'dotori', 'mochi', 'danpung', 'kongtteok']);
          game.ownedOutfits.addAll({'bori:winter', 'bori:picnic', 'dubu:pajama', 'kwak:summer', 'nabi:pajama'}); final po = Uri.base.queryParameters['po'] ?? 'winter'; game.ownedOutfits.add('bori:$po'); game.outfits.addAll({'bori': po, 'dubu': 'pajama'});
          game.eventGardens['onsen'] = {0, 1, 2, 3, 4, 5, 6, 7};
          if (scenario == 'photo') { showPhotoStudio(ctx, game, area: int.tryParse(Uri.base.queryParameters['at'] ?? '')); } else { showWardrobePicker(ctx, game); }
        }
        // 친구 여행 (D-298): trip 여행 창 · tripsend 보내기 · triprepeat 이번 주 또 · tripback 돌아옴 · tripcard 엽서 4장 카드 · triprecall 지금 부르기 · tripnotice 1.2.0 알림 · tripnotice0 (아직 잠김)
        if (scenario.startsWith('trip')) {
          final open = scenario != 'tripnotice0';
          game.renewCount = open ? 4 : 1; game.level = 24; game.areaBest = 5; game.currentArea = 2; game.coins = 3.2e11;
          game.friends.addAll(['bori', 'dubu', 'kwak', 'nabi', 'dotori', 'mochi']);
          game.ownedOutfits.addAll({'bori:winter', 'kwak:summer', 'nabi:pajama'});
          final ds = game.tripDests; final pop = ds.firstWhere((a) => game.tripPopular(a.id), orElse: () => ds.first).id; final other = ds.firstWhere((a) => a.id != pop).id;
          Trip mk(String f, String d, Duration ago, TripReward r, {bool first = false}) => Trip(friend: f, look: game.outfitOf(f) ?? '', dest: d, start: game.now.subtract(ago), cost: game.tripCost, reward: r, first: first, popular: game.tripPopular(d));
          game.tripSlotsList;
          game.postcards[pop] = [const Postcard('kwak', 'summer', true), const Postcard('nabi', '', true)];
          game.postcards[other] = [const Postcard('dubu', '', false)];
          game.tripBook.addAll({'dubu||$other', 'kwak|summer|$pop'});
          game.tripRest['dotori'] = game.now.add(const Duration(hours: 2, minutes: 10)); if (scenario == 'tripcap') game.tripRest['dubu'] = game.now.add(const Duration(hours: 1, minutes: 25));
          if (scenario == 'trip') { game.trips[0] = mk('bori', pop, const Duration(hours: 2, minutes: 40), TripReward(coins: game.tripCost * 1.5)); game.trips[1] = mk('kwak', other, const Duration(hours: 7), const TripReward(gems: 5)); showTripSheet(ctx, game); }
          if (scenario == 'tripsend') { game.trips[0] = mk('kwak', other, const Duration(hours: 1), const TripReward(gems: 5)); showTripSend(ctx, game, 1); }
          if (scenario == 'tripbook') { final n = int.tryParse(Uri.base.queryParameters['n'] ?? '') ?? 10; game.friends..clear()..addAll([for (final f in Friends.all.take(n)) f.id]); game.tripBook.clear(); game.tripTales.clear(); game.tripBookTaken.clear(); for (final (k, a) in game.tripDests.indexed) { final went = [n - 1, 6, 4, 2, 1, 0, n][k % 7]; for (final f in Friends.all.take(min(went, n))) { game.tripBook.add("${f.id}||${a.id}"); game.tripTales["${f.id}|${a.id}"] = 1 + f.id.length % 2; } for (final m in Trips.bookMarks) { if (m.$1 <= went && !(k == 1 && m.$1 == 6)) game.tripBookTaken.add('${a.id}|${m.$1}'); } } showTripBook(ctx, game); }
          if (scenario == 'tripgo') confirmTripSend(ctx, game, 0, 'bori', other);
          if (scenario == 'tripgocard') { game.tripGiftIx[pop] = 0; confirmTripSend(ctx, game, 0, 'bori', pop); }
          if (scenario == 'tripgopc') { game.tripGiftIx[other] = 0; confirmTripSend(ctx, game, 0, 'bori', other); }
          if (scenario == 'tripcap') { game.tripCardsThisWeek; game.tripWeekCount['*card'] = 1; game.trips[0] = mk('kwak', other, const Duration(hours: 1), const TripReward(gems: 5)); showTripSend(ctx, game, 1); }
          if (scenario == 'triprepeat') { game.tripRepeat('bori', pop); game.tripWeekCount['bori|$pop'] = 1; confirmTripSend(ctx, game, 0, 'bori', pop); }
          if (scenario == 'tripback') { game.trips[0] = mk('nabi', other, const Duration(hours: 6, minutes: 1), const TripReward(energy: 40), first: true); final r = game.claimTrip(0); if (r != null) showTripResult(ctx, game, r); }
          if (scenario == 'tripcard') { game.postcards[pop] = [const Postcard('kwak', 'summer', true), const Postcard('nabi', 'pajama', true), const Postcard('dubu', '', true)]; game.trips[0] = mk('bori', pop, const Duration(hours: 6, minutes: 1), const TripReward(postcards: 2)); final r = game.claimTrip(0); if (r != null) showTripResult(ctx, game, r); }
          if (scenario == 'triprecall') { game.trips[0] = mk('bori', pop, const Duration(hours: 2, minutes: 40), TripReward(coins: game.tripCost * 3)); showTripRecall(ctx, game, 0); }
          // D-309 메인 정원: 여행 간 친구 둘(표지판) · 돌아온 친구 하나(머리 위 선물)
          if (scenario == 'tripfield') { game.markBigNotice('trip:notice'); game.markGardenPassPromo(); for (final t in ['offlineCap','autoMerge','autoSpawn','upgrades','spawnLevel','basket']) { game.markTip(t); } game.trips[0] = mk('bori', pop, const Duration(hours: 2, minutes: 40), TripReward(coins: game.tripCost * 1.5)); game.trips[1] = mk('kwak', other, const Duration(hours: 1), const TripReward(gems: 5)); game.trips[2] = mk('nabi', other, const Duration(hours: 6, minutes: 1), const TripReward(energy: 40)); }
          if (scenario == 'tripslot') { game.markBigNotice('trip:notice'); game.markGardenPassPromo(); for (final t in ['offlineCap','autoMerge','autoSpawn','upgrades','spawnLevel','basket']) { game.markTip(t); } game.trips[0] = mk('bori', pop, const Duration(hours: 2, minutes: 40), TripReward(coins: game.tripCost * 1.5)); game.trips[1] = mk('kwak', other, const Duration(hours: 1), const TripReward(gems: 5)); }
          if (scenario == 'tripnotice' || scenario == 'tripnotice0') showTripNotice(ctx, game, onGo: open ? () => showTripSheet(ctx, game) : null);
        }
        if (scenario == 'levelup') { game.friends.addAll(['bori', 'kwak', 'nabi', 'dubu']); game.ownedOutfits.addAll({'bori:winter', 'kwak:summer', 'nabi:pajama'}); game.xp = game.xpToNext - 1; game.orders[0] = Order(77, 'dubu', Chain.flower, 2, 1); game.board[8] = Item(500, Chain.flower, 2); game.deliver(0); }
      });
      return HomeScreen(game: game, ads: ads, billing: billing, openSettings: (_) {}, openFriends: (c) => showFriendsSheet(c, social, game));
    }))));
  if (Uri.base.queryParameters['ev'] != null && scenario == 'main') { EventPass.debugEvent = EventPass.events.firstWhere((e) => e.id == Uri.base.queryParameters['ev']); }
  if (scenario == 'main') {
    Future.delayed(const Duration(milliseconds: 800), () {});
  }
}

class _FakeAuth extends AuthService {
  @override bool get kakaoEnabled => true;
  @override bool get kakaoOffered => L10n.instance.lang == 'ko';
  @override bool get googleEnabled => true;
}



class _Wins extends NavigatorObserver {
  int up = -1;
  @override
  void didPush(Route route, Route? previousRoute) => up++;
  @override
  void didPop(Route route, Route? previousRoute) => up--;
  @override
  void didRemove(Route route, Route? previousRoute) => up--;
}

/// `cur=ID` : 그 나라의 스토어 값으로 상점 · 묶음 창을 본다 (할인율 · 값 모양 확인, D-458).
void _storePrices(BillingService b, String? cur) {
  const ids = ['gems_100', 'gems_430', 'gems_900', 'gems_2000', 'gems_6000', 'gems_14000', 'garden_pass_1m', 'starter_2900', 'energy_3900', 'milestone_4900', 'piggy_5900', 'event_pass_5900', 'event_pass_2900', 'garden_pass_30d_3900'];
  const table = {
    'KR': ('KRW', '₩', ',', [2200, 6900, 12000, 22000, 45000, 99000, 5900, 2900, 1900, 4900, 5900, 4900, 2900, 3900]),
    'ID': ('IDR', 'Rp', '.', [13000, 41000, 69000, 129000, 259000, 590000, 41000, 20000, 13000, 34000, 41000, 34000, 20000, 27000]),
    'VN': ('VND', '₫', '.', [18000, 57000, 96000, 185000, 370000, 768000, 57000, 28000, 18000, 48000, 57000, 48000, 28000, 38000]),
  };
  final t = table[cur];
  if (t == null) return;
  for (final (i, id) in ids.indexed) {
    final n = '${t.$4[i]}'.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}${t.$3}');
    final d = ProductDetails(id: id, title: id, description: '', price: cur == 'VN' ? '$n ${t.$2}' : '${t.$2}${cur == 'KR' ? '' : ' '}$n', rawPrice: t.$4[i].toDouble(), currencyCode: t.$1);
    if (id.startsWith('gems_')) { b.gemProducts[id] = d; } else if (id == 'garden_pass_1m') { b.product = d; } else if (id == 'starter_2900') { b.starter = d; } else { b.offerProducts[id] = d; }
  }
}
