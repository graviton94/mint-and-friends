import 'dart:async';
import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/ui/pass_ui.dart';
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
import 'package:mint_and_friends/game/event_pass.dart';
import 'package:mint_and_friends/ui/event_ui.dart';
import 'package:mint_and_friends/ui/meta_ui.dart';
import 'package:mint_and_friends/ui/renew_ui.dart';
import 'package:mint_and_friends/ui/story_talk.dart';
import 'package:mint_and_friends/ui/story_ui.dart';
import 'package:mint_and_friends/game/event_garden.dart';
import 'package:mint_and_friends/ui/notice_ui.dart';
import 'package:mint_and_friends/ui/photo_studio.dart';
import 'package:mint_and_friends/ui/share_card.dart';
import 'package:mint_and_friends/ui/share_flow.dart';
import 'package:mint_and_friends/ui/next_way_ui.dart';
import 'package:mint_and_friends/ui/decor_ui.dart';
import 'package:mint_and_friends/ui/finale_ui.dart';
import 'package:mint_and_friends/ui/stage_fx_ui.dart';
import 'package:mint_and_friends/ui/sheets.dart';
import 'package:mint_and_friends/ui/field_ui.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mint_and_friends/ui/prompts_ui.dart';
import 'package:mint_and_friends/services/update_service.dart';
import 'package:mint_and_friends/game/trips.dart';
import 'package:mint_and_friends/ui/trip_ui.dart';
import 'package:mint_and_friends/ui/trip_book_ui.dart';
import 'package:mint_and_friends/ui/explain_ui.dart';
import 'package:mint_and_friends/ui/tomorrow_ui.dart';
import 'package:mint_and_friends/ui/widgets/design_width.dart';

import 'corners.dart';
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

/// 줄바꿈 점검 (D-106): 4개 언어 × 작은 폰에서 주요 화면의 모든 글자를 실제 글꼴로 그려
/// 낱말 중간 줄바꿈(영어 · 스페인어 · 한국어 낱말, 일본어 말 덩어리)과 한 글자만 넘어간 줄을 찾는다.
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
    // 정원 앨범 (D-178)
    g.gardens.add(
      const GardenSnap(
        run: 12,
        areas: 2,
        placed: [0, 1],
        day: '2026-12-01',
        styles: {'0:0': 1},
      ),
    );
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
        // D-427: 다 꾸민 정원의 꾸미기 창에서 꽃 심기 (처음 · 가꾸는 중 · 다 금빛)
        for (final st in const [0, 2, 3])
          'bedDecor $st': (c, g, b) {
            g
              ..currentArea = 9
              ..stars = 5000;
            for (var i = 0; i < Garden.slotsPerArea; i++) {
              if (st > 0) g.beds['8:$i'] = st;
            }
            showDecorSheet(c, g, view: 8);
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
        // 작은 이야기 장면 (D-329): 첫 컷과 마지막 컷
        for (final k in [
          'ev:onsen:0',
          'ep:kongtteok:0',
          'join:porong',
          'field',
          'ep2:monggeul:3',
          're:snow_village',
        ])
          'scene $k': (c, g, b) => showTalkScene(c, TalkScene.byKey(k)!),
        'showcase': (c, g, b) {
          g.renewCount = 3;
          g.currentArea = 3;
          g.eventGardens[EventGardens.all.first.event] = {0, 1};
          showShowcaseSheet(c, g, onPick: (_) {});
        },
        // 쪽지함 · 쪽지 창 (D-369)
        for (final e in mailScreens(allFriendIds).entries)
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
        'settings': (c, g, b) => showSettingsSheet(
          c,
          listen: g,
          game: g,
          version: '1.0.21 (1040)',
          accountSection: () => const SizedBox(),
        ),
        // 정원 효과를 여러 개 받은 뒤의 설정 (D-412)
        'settingsFx': (c, g, b) {
          g.effects.addAll([
            Starter.effect,
            for (final e in EventPass.events) ?e.effect,
          ]);
          g.effectOn = 'rain';
          showSettingsSheet(
            c,
            listen: g,
            game: g,
            version: '1.0.21 (1040)',
            accountSection: () => const SizedBox(),
          );
        },
        'notifyAsk': (c, g, b) => showNotifyAsk(c, reward: true),
        'settingsUpdate': (c, g, b) {
          UpdateService.instance.phase = UpdatePhase.available;
          showSettingsSheet(
            c,
            listen: g,
            game: g,
            version: '1.0.33 (1054)',
            accountSection: () => const SizedBox(),
          );
        },
        'pass': (c, g, b) => showPassSheet(c, g),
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
        'seeds': (c, g, b) => showSeedSheet(c, g),
        // D-433 ~ D-437
        'wait': (c, g, b) => showWaiting(c, g),
        'stageFx': (c, g, b) => showStageFxBuy(c, g, 0),
        'bloom': (c, g, b) {
          g.bloom = 5;
          showBloom(c, g);
        },
        'pour': (c, g, b) => showPour(c, 9),
        'bloomReady': (c, g, b) => showBloomReady(c),
        'finale': (c, g, b) => showDialog<void>(
          context: c,
          builder: (_) => FinaleDialog(game: g),
        ),
        'bloomLeft': (c, g, b) => showDialog<void>(
          context: c,
          builder: (_) => Center(
            child: Material(
              child: SizedBox(width: 280, child: SoonRow.bloom(left: 7)),
            ),
          ),
        ),
        'diary': (c, g, b) => showDiarySheet(c, g),
        for (final tab in [0, 1, 2])
          'event$tab': (c, g, b) {
            EventPass.debugEvent = EventPass.events.first;
            for (final a in ['0', '1a', '1', '2']) {
              g.eventStorySeen.add('${EventPass.events.first.id}:$a');
            }
            showEventSheet(c, b, g, tab: tab);
          },
        // D-464 · D-465: 정원 공개 · 하루 한 칸 · 패스를 산 직후
        for (final (k, run)
            in <(String, void Function(BuildContext, GameState, EventDef))>[
              (
                'eventReveal',
                (c, g, e) =>
                    showEventReveal(c, g, e, EventGardens.forEvent(e)!),
              ),
              ('eventDay', (c, g, e) => showEventDay(c, g, e)),
              ('passOpened', (c, g, e) => showEventPassOpened(c, g, e)),
            ])
          k: (c, g, b) {
            final e = EventPass.debugEvent = EventPass.events.first;
            g.currentEvent;
            g.eventStep = 12;
            run(c, g, e);
          },
        'newYear': (c, g, b) => showNewYear(c, g),
        'gardenPassOpened': (c, g, b) =>
            showGardenPassOpened(c, note: tr('passMonth.bought')),
      };

  Future<void> loadFonts() async {
    for (final (family, file) in [
      ('Jua', 'assets/fonts/Jua.ttf'),
      ('MochiyPop', 'assets/fonts/MochiyPopOne-ja.ttf'),
      ('NunitoVi', 'assets/fonts/Nunito-Vietnamese.ttf'),
    ]) {
      final l = FontLoader(family)..addFont(rootBundle.load(file));
      await l.load();
    }
  }

  bool latin(int c) =>
      (c >= 0x41 && c <= 0x5A) ||
      (c >= 0x61 && c <= 0x7A) ||
      (c >= 0xC0 && c <= 0x24F);
  bool hangul(int c) => c >= 0xAC00 && c <= 0xD7A3;
  const punct = '.,!?。、！？・…)）」』:%';

  /// 이 화면의 글자 중 이상한 줄바꿈 목록.
  List<String> badBreaks(WidgetTester tester) {
    final out = <String>[];
    for (final e in tester.allElements) {
      final ro = e.renderObject;
      if (ro is! RenderParagraph || !ro.hasSize || !ro.attached) continue;
      // 전체 화면 페이지 아래에 가려진 화면 (D-265 졸업 정원): 안 그려지니 건너뛴다
      var hidden = false;
      e.visitAncestorElements((a) {
        final w = a.widget;
        if (w is TickerMode && !w.enabled) hidden = true;
        return !hidden;
      });
      if (hidden) continue;
      final text = ro.text.toPlainText(includeSemanticsLabels: false);
      if (text.length < 2) continue;
      // (D-326) 어두운 글자에 어두운 테두리: 획이 뭉개져 다른 글씨처럼 보인다
      {
        final st = ro.text.style;
        final ring = [
          for (final x in st?.shadows ?? const <Shadow>[])
            if (x.blurRadius == 0) x,
        ];
        if (ring.length >= 4 &&
            (st!.color ?? const Color(0xFF000000)).computeLuminance() < 0.45 &&
            ring.first.color.computeLuminance() < 0.45) {
          out.add(
            '뭉갠 글자: «${text.length > 24 ? text.substring(0, 24) : text}»',
          );
        }
      }
      // (D-139) 글자가 잘려 '…'로 끝남: 한 줄 제한을 넘었다
      if (ro.didExceedMaxLines) {
        out.add('잘림: «${text.length > 24 ? text.substring(0, 24) : text}»');
      }
      // (D-139) 칸에 맞추려고(FittedBox) 너무 작게 줄어듦: 원래 크기 × 줄인 비율이 9 미만이면 못 읽는다
      {
        RenderObject? r = ro.parent;
        double? k;
        for (var d = 0; r != null && d < 8; d++, r = r.parent) {
          if (r is RenderFittedBox) {
            // 글자가 이 상자 안에서 실제로 몇 배로 줄어 그려지는지
            final child = r.child;
            if (child is RenderBox && child.hasSize && child.size.width > 0) {
              k = min(1.0, r.size.width / child.size.width);
            }
            break;
          }
        }
        final style =
            ro.text.style ??
            (ro.text is TextSpan
                ? (ro.text as TextSpan).children
                      ?.whereType<TextSpan>()
                      .map((t) => t.style)
                      .nonNulls
                      .firstOrNull
                : null);
        final fs = style?.fontSize ?? 14;
        if (k != null && fs * k < 9 && text.trim().length > 1) {
          out.add(
            '너무 작음(${(fs * k).toStringAsFixed(1)}px): «${text.length > 24 ? text.substring(0, 24) : text}»',
          );
        }
      }
      // (D-200) 글자가 화면 옆으로 나감 (가로로 넘기는 목록 안은 빼고)
      if (Scrollable.maybeOf(e, axis: Axis.horizontal) == null) {
        // 줄여 그린 글자(FittedBox)는 실제로 그려진 크기로 잰다
        final r = MatrixUtils.transformRect(
          ro.getTransformTo(null),
          Offset.zero & ro.size,
        );
        final w = tester.view.physicalSize.width / tester.view.devicePixelRatio;
        if (r.left < -2 || r.right > w + 2) {
          out.add('화면 밖: «${text.length > 24 ? text.substring(0, 24) : text}»');
        }
      }
      // 글자마다 상자의 위치로 줄이 바뀐 자리를 찾는다
      final starts = <int>[];
      double? lastTop;
      for (var i = 0; i < text.length; i++) {
        // 폭 없는 기호(줄 바꾸지 않음 · 줄 바꿔도 됨)는 위치가 들쭉날쭉해 건너뛴다
        final cu = text.codeUnitAt(i);
        // 아이콘 자리(U+FFFC)는 아이콘 크기로 가운데 맞춤이라 글자와 높이가 달라 건너뛴다
        if (cu == 0x2060 || cu == 0x200B || cu == 0xFFFC) continue;
        final boxes = ro.getBoxesForSelection(
          TextSelection(baseOffset: i, extentOffset: i + 1),
        );
        if (boxes.isEmpty) continue;
        // 다른 글꼴로 그려지는 기호(×, –)는 상자 위치가 조금 다르다: 줄 높이의 절반 넘게 내려가야 새 줄
        final box = boxes.first;
        final mid = (box.top + box.bottom) / 2;
        final h = box.bottom - box.top;
        if (lastTop != null && h > 0 && mid > lastTop + h * 0.6 && i > 0) {
          starts.add(i);
        }
        if (h > 0) lastTop = mid;
      }
      if (starts.isEmpty) continue;
      final clean = text.replaceAll('\u2060', '');
      // (D-200) 버튼 글자가 두 줄 ('Compr / ar', '通知を / オン')
      if (!text.contains('\n') &&
              e.findAncestorWidgetOfExactType<FilledButton>() != null ||
          !text.contains('\n') &&
              e.findAncestorWidgetOfExactType<OutlinedButton>() != null ||
          !text.contains('\n') &&
              e.findAncestorWidgetOfExactType<ElevatedButton>() != null) {
        out.add(
          '버튼 두 줄: «${clean.length > 24 ? clean.substring(0, 24) : clean}»',
        );
      }
      // (D-200) 칸이 좁아 한 낱말씩 세로로 쌓임 ('Paquete / Jardín / Brote')
      // 줄 맞춤이 넣은 \n 도 줄로 센다 (일본어는 한 줄 평균 5글자 이하만)
      {
        {
          final lines = starts.length + 1;
          final c = text.replaceAll('\u2060', '').replaceAll('\n', ' ');
          final words = c
              .split(RegExp(r'\s+'))
              .where((w) => w.runes.any((ch) => latin(ch) || hangul(ch)))
              .length;
          final letters = c.runes
              .where((ch) => latin(ch) || hangul(ch) || ch > 0x3000)
              .length;
          final cjk = c.runes.any((ch) => ch >= 0x3040 && ch <= 0x9FFF);
          if (lines >= 3 &&
              (cjk ? letters / lines <= 5 : words <= lines + 1) &&
              letters / lines <= 10) {
            out.add(
              '한 낱말씩 쌓임($lines줄): «${c.length > 30 ? c.substring(0, 30) : c}»',
            );
          }
        }
      }
      for (final i in starts) {
        final b = text.codeUnitAt(i);
        // 줄 앞 글자: 사이의 폭 없는 기호를 건너 실제 앞 글자, 사이에 '줄 바꾸지 않음'이 있었는지
        var k = i - 1;
        var glued = false;
        // 줄 바로 앞의 기호가 결정한다 (U+200B '여기서 바꿔도 됨'이 가장 가까우면 묶이지 않은 것)
        var seen = false;
        while (k > 0 &&
            (text.codeUnitAt(k) == 0x2060 || text.codeUnitAt(k) == 0x200B)) {
          if (!seen) glued = text.codeUnitAt(k) == 0x2060;
          seen = true;
          k--;
        }
        final a = glued ? 0x2060 : text.codeUnitAt(k);
        if (a == 0x0A ||
            a == 0x20 ||
            b == 0x20 ||
            a == 0x2D ||
            a == 0xFFFC ||
            b == 0xFFFC)
          continue;
        String why = '';
        // (D-139) 줄이 문장부호로 시작 ('…あずけます|。')
        if ('。、！？）」』.,!?)'.contains(String.fromCharCode(b))) {
          why = '문장부호로 시작';
        }
        if (latin(a) && latin(b)) why = '낱말 중간';
        if (hangul(a) && hangul(b)) why = '한글 낱말 중간';
        if (a == 0x2060 || b == 0x2060) why = '말 덩어리 중간';
        if (why.isNotEmpty) {
          final s = text.substring(
            (i - 12).clamp(0, text.length),
            (i + 12).clamp(0, text.length),
          );
          out.add(
            '$why: «${s.replaceAll('\u2060', '').replaceAll('\n', '⏎')}» (${clean.length}자)',
          );
        }
      }
      // (D-139) 띄어쓰기 있는 글의 마지막 줄이 짧은 낱말 하나뿐 ('남겨 / 주세요.')
      {
        final tail = text
            .substring(starts.last)
            .replaceAll('\u2060', '')
            .trim();
        final before = text.substring(0, starts.last);
        final word = tail.split('').where((ch) => !punct.contains(ch)).join();
        if (!before.endsWith('\n') &&
            before.trim().contains(' ') &&
            !tail.contains(' ') &&
            word.runes.length >= 2 &&
            word.runes.length <= 4 &&
            word.runes.any(hangul)) {
          out.add(
            '외톨이 낱말: «…${before.length > 16 ? before.substring(before.length - 16) : before}⏎$tail»'
                .replaceAll('\n', '⏎'),
          );
        }
      }
      // 마지막 줄에 글자 하나만 (문장부호 빼고)
      final lastLine = text
          .substring(starts.last)
          .replaceAll('\u2060', '')
          .trim();
      final core = lastLine.split('').where((ch) => !punct.contains(ch)).join();
      if (core.runes.length == 1 &&
          !text.substring(0, starts.last).endsWith('\n')) {
        out.add(
          '한 글자 줄: «${clean.length > 30 ? '…${clean.substring(clean.length - 30)}' : clean}»'
              .replaceAll('\n', '⏎'),
        );
      }
    }
    return out;
  }

  // 흔한 폰 크기 (D-108): 360×640dp(작은 안드로이드) · 360×800 · 393×852(요즘 폰)
  // (D-139) 320dp(아주 작은 폰)도 점검
  const sizes = {
    '320x640': Size(320, 640),
    '360x640': Size(360, 640),
    '393x852': Size(393, 852),
  };
  for (final lang in L10n.supported.keys) {
    for (final sz in sizes.entries) {
      testWidgets('줄바꿈 점검: $lang ${sz.key}', (tester) async {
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
          await loadFonts();
          await L10n.instance.init();
          await L10n.instance.setLanguage(lang);
          await Art.init();
        });
        tester.view.physicalSize = sz.value * 3;
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        final g = richGame(DateTime(2026, 1, 1, 12));
        final billing = BillingService();
        final ads = AdsService(isAdFree: () => false);
        late BuildContext ctx;
        await tester.pumpWidget(
          MaterialApp(
            theme: buildTheme(),
            // 실제 앱처럼 360dp보다 좁은 폰은 360으로 그려 줄인다 (D-311)
            builder: (c, child) => DesignWidth(child: child!),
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
        // 둥근 테두리와 그림의 모서리가 맞는지 (D-366)
        Iterable<String> corners(String at) =>
            cornerFaults(tester).map((s) => '$at: $s');
        final found = <String>{...badBreaks(tester).map((s) => 'home: $s')};
        if (lang == 'ko') found.addAll(corners('home'));
        final homeEx = tester.takeException();
        if (homeEx != null) found.add('home: 넘침/오류 $homeEx'.split('\n').first);
        for (final e in screens.entries) {
          final nav = Navigator.of(ctx);
          while (nav.canPop()) {
            nav.pop();
            await tester.pump(const Duration(milliseconds: 400));
          }
          e.value(ctx, g, billing);
          for (var i = 0; i < _pumps(e.key); i++) {
            await tester.pump(const Duration(milliseconds: 300));
          }
          // 창이 다 올라온 뒤에 붙은 줄(D-403)의 할인 도장이 다 찍히게
          for (var i = 0; e.key.startsWith('shop') && i < 8; i++) {
            await tester.pump(const Duration(milliseconds: 200));
          }
          found.addAll(badBreaks(tester).map((s) => '${e.key}: $s'));
          if (lang == 'ko') found.addAll(corners(e.key));
          final ex = tester.takeException();
          if (ex != null) found.add('${e.key}: 넘침/오류 $ex'.split('\n').first);
        }
        // 홈 화면의 창들 (레벨업 · 부탁 · 수입 · 새 구역 · 보상 …)
        final home = tester.state(find.byType(HomeScreen)) as HomeDebug;
        for (final e in home.debugDialogs().entries) {
          final nav = Navigator.of(ctx);
          while (nav.canPop()) {
            nav.pop();
            await tester.pump(const Duration(milliseconds: 400));
          }
          e.value();
          for (var i = 0; i < _pumps(e.key); i++) {
            await tester.pump(const Duration(milliseconds: 300));
          }
          // 창이 다 올라온 뒤에 붙은 줄(D-403)의 할인 도장이 다 찍히게
          for (var i = 0; e.key.startsWith('shop') && i < 8; i++) {
            await tester.pump(const Duration(milliseconds: 200));
          }
          found.addAll(badBreaks(tester).map((s) => '${e.key}: $s'));
          if (lang == 'ko') found.addAll(corners(e.key));
          final ex = tester.takeException();
          if (ex != null) found.add('${e.key}: 넘침/오류 $ex'.split('\n').first);
        }
        tester.takeException();
        // ignore: avoid_print
        print('== $lang ${sz.key}: ${found.length}\n${found.join('\n')}');
        expect(found, isEmpty, reason: '$lang 줄바꿈');
      });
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
