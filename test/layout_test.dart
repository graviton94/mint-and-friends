import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/game/event_pass.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/dress.dart';
import 'package:mint_and_friends/ui/dress_ui.dart';
import 'package:mint_and_friends/game/field_theme.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/photo_cards.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/services/ads_service.dart';
import 'package:mint_and_friends/services/billing_service.dart';
import 'package:mint_and_friends/ui/area_done_ui.dart';
import 'package:mint_and_friends/ui/welcome_back_ui.dart';
import 'package:mint_and_friends/ui/bundle_ui.dart';
import 'package:mint_and_friends/services/save_service.dart';
import 'package:mint_and_friends/ui/account_ui.dart';
import 'package:mint_and_friends/ui/garden/garden_screen.dart';
import 'package:mint_and_friends/ui/home_screen.dart';
import 'package:mint_and_friends/ui/meta_ui.dart';
import 'package:mint_and_friends/ui/notice_ui.dart';
import 'package:mint_and_friends/ui/photo_studio.dart';
import 'package:mint_and_friends/ui/share_card.dart';
import 'package:mint_and_friends/ui/share_flow.dart';
import 'package:mint_and_friends/ui/next_way_ui.dart';
import 'package:mint_and_friends/ui/decor_ui.dart';
import 'package:mint_and_friends/ui/sheets.dart';
import 'package:mint_and_friends/ui/field_ui.dart';
import 'package:mint_and_friends/ui/renew_ui.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mint_and_friends/game/trips.dart';
import 'package:mint_and_friends/ui/trip_ui.dart';
import 'package:mint_and_friends/ui/trip_book_ui.dart';
import 'package:mint_and_friends/ui/explain_ui.dart';
import 'package:mint_and_friends/ui/tomorrow_ui.dart';

import 'store_prices.dart';
import 'mail_samples.dart';

/// 첫 재단장을 한 유저가 이번 주 주제에 어울리는 장식을 [n]개 놓은 졸업 정원.
void _themed(GameState g, int n, {int week = 0}) {
  g
    ..renewCount = 2
    ..areaBest = 4
    ..debugFieldWeek = week;
  final t = g.fieldTheme!;
  for (final o in g.fieldCatalog.where((o) => t.fits(o.def.id)).take(n)) {
    g.fieldAdd(o);
  }
}

/// 출시 전 화면 점검: 지원 언어 × 작은 폰 · 큰 폰에서 주요 화면을 그려
/// 글자 넘침(RenderFlex overflow 등) 오류가 하나도 없어야 한다.
void main() {
  setUp(() => EventPass.debugEvent = null);
  TestWidgetsFlutterBinding.ensureInitialized();

  GameState richGame(DateTime now) {
    final g = GameState(random: Random(3), clock: () => now);
    g.level = 30;
    g.coins = 987654321;
    g.stars = 123456;
    g.gems = 98765;
    g.currentArea = 2;
    g.placed = {0, 1, 2, 3, 4};
    g.friends.addAll(['dubu', 'kwak', 'nabi', 'dotori', 'mochi']);
    g.unlockedCells.addAll(List.generate(GameConfig.cellCount, (i) => i));
    final cells = g.unlockedCells.toList()..sort();
    for (var i = 0; i < cells.length; i++) {
      g.board[cells[i]] = Item(
        i + 1,
        i.isEven ? Chain.flower : Chain.snack,
        1 + i % 15,
      );
    }
    g.grantBoost();
    // 새 기능이 모두 켜진 상태: 부스트 3종 · 보관 부스트 · 패키지 타이머 · 시즌 장식 · 의상
    g.grantBoostAd(BoostKind.energy);
    g.grantBoostAd(BoostKind.lucky);
    g.boostTokens[BoostKind.coins] = 60;
    g.showStarterOffer();
    g.decorStyle['2:0'] = 3;
    g.ownedStyles.add('2:0:3');
    g.ownedOutfits.add('dubu:winter');
    g.effects.add(Starter.effect);
    g.effectOn = Starter.effect;
    return g;
  }

  final screens =
      <String, void Function(BuildContext, GameState, BillingService)>{
        'shop': (c, g, b) => showShopSheet(c, b, g),
        'decor': (c, g, b) => showDecorSheet(c, g),
        'upgrade': (c, g, b) => showUpgradesSheet(c, g),
        'book': (c, g, b) => showCollectionSheet(c, g),
        'achievements': (c, g, b) => showAchievementsSheet(c, g),
        'mail': (c, g, b) => showMailSheet(c, g),
        'checkIn': (c, g, b) => showCheckInSheet(c, g),
        // 장식을 이틀 못 놓아 도장에 별이 같이 오는 날 (D-351): 받기 전 · 받은 뒤
        'checkInStars': (c, g, b) {
          g.stampDays.clear();
          g.debugDryDays(3);
          showCheckInSheet(c, g);
        },
        'checkInStarsGot': (c, g, b) {
          g.stampDays.clear();
          g.debugDryDays(3);
          g.debugStamp();
          showCheckInSheet(c, g, stampAt: 0);
        },
        // 다섯 번째 도장을 방금 받아 판이 열린 모습 (D-267)
        'checkInStamp': (c, g, b) {
          g.stampDays
            ..clear()
            ..addAll(['1', '2', '3', '4', '5']);
          showCheckInSheet(c, g, stampAt: 4);
        },
        'boost': (c, g, b) =>
            showBoostSheet(c, g, watchAd: (_) async => true, adFree: false),
        'style': (c, g, b) => showStyleSheet(c, g, 2, 0),
        'outfit': (c, g, b) => showOutfitSheet(c, g, Friends.byId('dubu')),
        'starter': (c, g, b) => showStarterOffer(c, b, g),
        // 두 패스 할인 창 (D-402)
        'dealDuo': (c, g, b) {
          EventPass.debugEvent = EventPass.byId('onsen');
          showBundle(
            c,
            b,
            g,
            (b, g) => eventDuoBundle(b, g, EventPass.byId('onsen')!),
          );
        },
        'dealMonth': (c, g, b) {
          EventPass.debugEvent = EventPass.byId('onsen');
          g
            ..currentArea = max(1, g.currentArea)
            ..adFree = false
            ..passUntil = null
            ..grantEventPass();
          showBundle(c, b, g, passMonthBundle);
        },
        // 묶음 상품 (D-350): 값이 긴 나라 · 저금통 덜 찬 것과 규칙 줄 · 상점 카드
        'starterRp': (c, g, b) {
          fakeStore(b);
          showStarterOffer(c, b, g, ending: true);
        },
        'milestoneRp': (c, g, b) {
          fakeStore(b);
          g.milestoneKey = 'lv:20';
          g.milestoneUntil = g.now.add(const Duration(hours: 17));
          showMilestoneOffer(c, b, g);
        },
        'piggyRp': (c, g, b) {
          fakeStore(b);
          g.piggyGems = 612;
          showPiggyOffer(c, b, g, rules: true);
        },
        'piggyLocked': (c, g, b) => showPiggyOffer(c, b, g),
        // 정원을 다 꾸민 뒤: 찾은 선물과 다음 정원 가는 길 (D-358) · 별이 모자랄 때
        'nextGarden': (c, g, b) {
          g.placed.addAll([for (var i = 0; i < Garden.slotsPerArea; i++) i]);
          g.stars = 9000;
          showNextGarden(c, g, GameState.diaryReward(GameState.part1Last));
        },
        'nextGardenShort': (c, g, b) {
          g.stars = 7;
          showNextGarden(c, g, GameState.diaryReward(1));
        },
        // 재단장 마지막 확인 (D-404)
        'renewSure': (c, g, b) => showRenewSure(c, g, ad: true, adFree: false),
        'renewSure0': (c, g, b) =>
            showRenewSure(c, g, ad: false, adFree: false),
        // 별이 모였을 때 · 완성한 정원에서 갈 길 고르기 (D-403)
        'askPlace': (c, g, b) => askPlaceDecor(c, g, (area: 2, slot: 5)),
        'askLandmark': (c, g, b) => askBuildLandmark(c, g, 2),
        'nextWay': (c, g, b) {
          g.stars = 7;
          g.lifetimeCoins = 4.6e12;
          showNextWay(c, g);
        },
        // 새 정원 공개 (D-359): 새 친구 둘 · 다시 찾은 정원
        'newAreaPair': (c, g, b) {
          g.friends.removeAll(['kwak', 'nabi']);
          showNewAreaDialog(c, g, 1);
        },
        'newAreaOne': (c, g, b) {
          g.friends.remove('bogeul');
          showNewAreaDialog(c, g, 4);
        },
        'newAreaAgain': (c, g, b) => showNewAreaDialog(c, g, 9, again: true),
        // 오래 쉬다 온 날 (D-360)
        for (final f in ['bori', 'kongtteok', 'bangul'])
          'welcomeBack $f': (c, g, b) => showWelcomeBack(
            c,
            game: g,
            friend: f,
            coins: 1.284e15,
            energy: 60,
            stars: 1296,
            adFree: false,
            onAd: (_) async {},
          ),
        // 정원 패스도 같은 창 (D-357) · 끝 알림
        'gardenPassRp': (c, g, b) {
          fakeStore(b);
          showGardenPassPromo(c, b, g);
        },
        'passEnd': (c, g, b) {
          g.passAdsSkipped = 47;
          g.passGemsGiven = 270;
          showPassEndNotice(c, g, stage: 1, days: 3, price: 'Rp 68.000');
        },
        'shopRp': (c, g, b) {
          fakeStore(b);
          g.milestoneKey = 'lv:20';
          g.milestoneUntil = g.now.add(const Duration(hours: 17));
          g.piggyGems = 612;
          g.energy = 0;
          showShopSheet(c, b, g);
        },
        // 재단장 안내 · 기념품 · 졸업 정원 (D-265)
        'renewGuide': (c, g, b) {
          g.renewCount = 3;
          g.keepsakes.addAll(['k1', 'k2']);
          g.areaBest = 4;
          showRenewGuide(c, g, onRenew: () {});
        },
        // 첫 재단장 앞: '졸업 정원이 열려요' 한 줄 (안내 시트 · 확인 창)
        'renewGuideFirst': (c, g, b) {
          g.renewCount = 1;
          g.gardens.clear();
          g.keepsakes.clear();
          showRenewGuide(c, g, onRenew: () {});
        },
        'renewConfirmFirst': (c, g, b) {
          g.renewCount = 1;
          showRenewConfirm(c, g, adFree: false);
        },
        // 조건을 다 채운 안내 창 · 기념품 모두 보기 · 두 번째부터의 확인 창 (D-367)
        'renewGuideReady': (c, g, b) {
          _renewReady(g);
          showRenewGuide(c, g, onRenew: () {});
        },
        // 화면 꾸미기 (D-446)
        'dressSet': (c, g, b) {
          g.dress.addAll(['set:flower', 'set:night']);
          g.wearDress(DressKind.set, 'night');
          showDressSheet(c, g);
        },
        'dressRing': (c, g, b) {
          g.dress.addAll(['ring:sprout', 'ring:vine']);
          showDressSheet(c, g, rings: true);
        },
        'dressGiftSet': (c, g, b) => showDressGift(c, g, Dress.all.first),
        'dressIntro': (c, g, b) =>
            showDressGift(c, g, Dress.welcome, intro: true),
        'dressGiftWear': (c, g, b) {
          g.friends.add('kongtteok');
          showDressGift(c, g, Dress.outfit('kongtteok', 'cheer')!);
        },
        'keepsakes': (c, g, b) {
          g.keepsakes.addAll(['k1', 'k2']);
          showKeepsakes(c, g);
        },
        'renewConfirmLater': (c, g, b) {
          _renewReady(g);
          showRenewConfirm(c, g, adFree: false);
        },
        'renewStart': (c, g, b) => showRenewStart(c, g),
        // 졸업 파티 (D-404): 기념품까지 한 창에
        for (final k in Renewal.keepsakes)
          'party${k.done}': (c, g, b) => showRenewParty(
            c,
            g..renewCount = k.done + 1,
            RenewGift(
              round: k.done,
              seeds: 1850,
              gems: 50,
              energy: 100,
              boost: BoostKind.lucky,
              card: PhotoCard(
                'bori',
                '',
                'yard',
                CardGrade.shiny,
                CardEffect.values.first,
              ),
              cardCount: 1,
              newBadge: k.done == 1 ? 1 : 0,
              keepsake: k,
            ),
          ),
        'field': (c, g, b) {
          g.renewCount = 3;
          g.landmarks[0] = 12;
          for (final o in g.fieldCatalog.take(6)) {
            g.fieldAdd(o);
          }
          g.setFieldLandmark(0);
          showFieldEditor(c, g);
        },
        // 이번 주 주제: 완성해 선물을 받을 수 있는 줄 · 카드 · 받은 뒤 · 꾸미기 창
        'fieldThemeReady': (c, g, b) {
          _themed(g, 5);
          showFieldEditor(c, g);
        },
        'fieldThemeWon': (c, g, b) {
          _themed(g, 5);
          g.claimFieldTheme();
          showFieldTheme(c, g, g.fieldTheme!);
        },
        for (final t in FieldThemes.all)
          'fieldTheme ${t.id}': (c, g, b) {
            _themed(g, 3, week: FieldThemes.all.indexOf(t));
            showFieldTheme(c, g, t);
          },
        // D-414: 화단 가꾸기(지나온 정원) · 등불 줄이 있는 패스 창 · 저장 선택
        'bedGarden': (c, g, b) {
          g
            ..currentArea = 9
            ..stars = 5000
            ..passUntil = g.now.add(const Duration(days: 9));
          for (var i = 0; i < Garden.slotsPerArea; i++) {
            if (i % 4 > 0) g.beds['8:$i'] = i % 4;
          }
          Navigator.of(c).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  GardenScreen(game: g, area: 8, onVisitorTap: () {}),
            ),
          );
        },
        'passLamp': (c, g, b) {
          g.passUntil = g.now.add(const Duration(days: 9));
          showPassSheet(c, g);
        },
        'saveConflict': (c, g, b) => showSaveConflict(
          c,
          SaveSummary(18, 9, 1, g.now.subtract(const Duration(minutes: 3))),
          SaveSummary(
            142,
            8,
            1,
            g.now.subtract(const Duration(days: 2)),
            renews: 12,
          ),
        ),
        'fieldBig': (c, g, b) {
          _themed(g, 3);
          Navigator.of(c).push(
            MaterialPageRoute<void>(
              builder: (_) => GardenScreen(
                game: g,
                area: FieldGarden.view,
                onVisitorTap: () {},
              ),
            ),
          );
        },
        'fieldSheet': (c, g, b) {
          _themed(g, 3);
          showDecorSheet(c, g, view: FieldGarden.view);
        },
        // 쪽지함 · 쪽지 창 (D-369)
        for (final e in mailScreens([
          'dubu',
          'danpung',
          'monggeul',
          'dalong',
        ]).entries)
          e.key: (c, g, b) => e.value(c, g),
        'keepMail': (c, g, b) => showMailDetail(
          c,
          g,
          Mail(
            id: 'keepsakes-1-2-3',
            kind: MailKind.notice,
            from: 'bori',
            titleKey: 'keep.mailTitle',
            bodyKey: 'keep.mailBody',
            args: const {
              'n': '3',
              'keeps': 'keep.sprout,keep.bee,keep.renew_fountain',
            },
            at: DateTime(2026, 1, 1),
          ),
        ),
        'outfitBori': (c, g, b) => showOutfitSheet(c, g, Friends.byId('bori')),
        // 친구 사진관 (1.3.0): 입구 · 고르기 · 입어보기 · 나온 사진
        'wardrobePick': (c, g, b) => showWardrobePicker(c, g),
        for (final s in StudioStep.values)
          'studio${s.name}': (c, g, b) => showPhotoStudio(c, g, step: s),
        'studioTry': (c, g, b) => showPhotoStudio(
          c,
          g,
          step: StudioStep.outfit,
          shot: firstShot(g)..friends.first.wear('pajama'),
        ),
        'studioDone': (c, g, b) => showShareDialog(
          c,
          g,
          ShareKind.photo,
          image: Completer<Uint8List>().future,
        ),
        // 친구 여행 (D-298)
        'trip': (c, g, b) {
          _tripSetup(g);
          showTripSheet(c, g);
        },
        'tripSend': (c, g, b) {
          _tripSetup(g);
          showTripSend(c, g, 1);
        },
        'tripGo': (c, g, b) {
          _tripSetup(g);
          confirmTripSend(c, g, 1, 'dubu', g.tripDests.first.id);
        },
        'tripRepeat': (c, g, b) {
          _tripSetup(g);
          final d = g.tripDests.first.id;
          g.tripRepeat('dubu', d);
          g.tripWeekCount['dubu|$d'] = 1;
          confirmTripSend(c, g, 1, 'dubu', d);
        },
        'tripRecall': (c, g, b) {
          _tripSetup(g);
          showTripRecall(c, g, 0);
        },
        'tripBack': (c, g, b) {
          _tripSetup(g);
          final t = g.trips[0]!;
          g.trips[0] = Trip(
            friend: t.friend,
            look: t.look,
            dest: t.dest,
            start: t.start.subtract(const Duration(hours: 7)),
            cost: t.cost,
            reward: t.reward,
            first: t.first,
            popular: t.popular,
          );
          final r = g.claimTrip(0);
          if (r != null) showTripResult(c, g, r);
        },
        // 설명 · 여행 수첩 · 내일 인사 (D-395 · D-396)
        for (final e in Explain.values)
          'explain_${e.name}': (c, g, b) => showExplain(c, e),
        'tripPage': (c, g, b) {
          g.tripBook.add('bori||yard');
          showTripPage(c, g, Garden.byId('yard'));
        },
        'seasonBook': (c, g, b) {
          showSeasonInfo(c, g, 0, g.seasonStyleNow);
        },
        'tripBook': (c, g, b) {
          _tripSetup(g);
          final d = g.tripDests.first.id;
          g.tripBook.addAll([for (final f in g.friends) '$f||$d']);
          showTripBook(c, g);
        },
        'tomorrow': (c, g, b) {
          _newbie(g);
          showTomorrow(c, g, 'back');
        },
        'tomorrowMail': (c, g, b) {
          _newbie(g);
          showMailSheet(c, g);
        },
        'tripNotice': (c, g, b) {
          _tripSetup(g);
          showTripNotice(c, g);
        },
      };

  for (final lang in L10n.supported.keys) {
    for (final (size, big) in [
      (const Size(720, 1280), false),
      (const Size(1080, 2400), false),
      // 폰 글자를 크게 해 둔 사람 (게임은 1.15배까지만 따라간다, D-392)
      (const Size(1080, 2400), true),
    ]) {
      testWidgets(
        '글자 넘침 없음: $lang ${size.width.toInt()}x${size.height.toInt()}${big ? ' 큰 글씨' : ''}',
        (tester) async {
          SharedPreferences.setMockInitialValues({
            'tutorial_v1': 99,
            'feature_tips_seen': [
              for (final f in Feature.values) f.name,
              'gems',
              'checkIn',
              'market',
              'basket',
              'design',
              'wardrobe',
              'friends',
            ],
          });
          await tester.runAsync(() async {
            await L10n.instance.init();
            await L10n.instance.setLanguage(lang);
            await Art.init();
          });
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = size.width / 360;
          addTearDown(tester.view.reset);
          if (big)
            tester.platformDispatcher.textScaleFactorTestValue = lang == 'ja'
                ? 1.06
                : 1.15; // 일본어는 게임이 8% 줄인다
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final now = DateTime(2026, 1, 1, 12);
          final g = richGame(now);
          final billing = BillingService();
          final ads = AdsService(isAdFree: () => false);
          late BuildContext ctx;
          await tester.pumpWidget(
            MaterialApp(
              theme: buildTheme(),
              home: Builder(
                builder: (c) {
                  ctx = c;
                  return HomeScreen(
                    game: g,
                    ads: ads,
                    billing: billing,
                    openSettings: (_) {},
                  );
                },
              ),
            ),
          );
          for (var i = 0; i < 5; i++) {
            await tester.pump(const Duration(milliseconds: 300));
          }
          expect(tester.takeException(), isNull, reason: '홈 화면 $lang');
          for (final e in screens.entries) {
            // 열려 있는 시트 닫기
            final nav = Navigator.of(ctx);
            while (nav.canPop()) {
              nav.pop();
              await tester.pump(const Duration(milliseconds: 400));
            }
            e.value(ctx, g, billing);
            for (var i = 0; i < _pumps(e.key); i++) {
              await tester.pump(const Duration(milliseconds: 300));
            }
            expect(tester.takeException(), isNull, reason: '${e.key} $lang');
          }
        },
      );
    }
  }
}

/// 움직이며 나타나는 장면은 다 나올 때까지 (300ms 씩).
int _pumps(String key) =>
    key.startsWith('newArea') || key.startsWith('welcomeBack') ? 18 : 4;

/// 여행 열린 상태 (재단장 3번, 앞마당 · 연못 · 텃밭, 한 자리 여행 중).
void _newbie(GameState g) {
  g.stats[Stat.daysPlayed] = 1;
  g.stats[Stat.spawns] = 40;
  g.friends.remove('kwak');
}

void _tripSetup(GameState g) {
  g.tipsSeen.add(Explain.trip.tip);
  g.renewCount = 4;
  g.areaBest = 2;
  g.coins = 1e15;
  g.tripSlotsList;
  g.sendTrip(0, g.friends.first, g.tripDests.last.id);
  g.postcards[g.tripDests.first.id] = [const Postcard('dubu', '', true)];
}

/// 재단장 조건을 모두 채운 3회차 (D-367).
void _renewReady(GameState g) {
  g.renewCount = 3;
  g.keepsakes.addAll(['k1', 'k2']);
  g.currentArea = g.areaBest = g.renewNeedArea;
  g.upgrades[UpgradeType.basketTier] = Renewal.needBasketTier;
  g.lifetimeCoins = Renewal.coinsForSeeds(g.seedsClaimed + 48) * 1.01;
}
