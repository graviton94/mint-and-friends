import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/trips.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/services/ads_service.dart';
import 'package:mint_and_friends/services/audio_service.dart';
import 'package:mint_and_friends/services/billing_service.dart';
import 'package:mint_and_friends/ui/home_screen.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// D-342: 진단의 작은 것들 (이름 하나로 · 자동은 조용히 · 없는 강화 소개 · 깰 수 없는 업적).
void main() {
  Map<String, String> lang(String l) =>
      (jsonDecode(File('assets/i18n/$l.json').readAsStringSync()) as Map).map(
        (k, v) => MapEntry('$k', '$v'),
      );

  test('같은 것은 한 이름으로 부른다', () {
    // 언어마다 쓰지 않기로 한 말 (패치 노트 · 이야기는 빼고)
    final banned = {
      'en': RegExp(r'\b[Oo]rders?\b|\bGems\b|\bgems?\b'),
      'es': RegExp(r'\b[Gg]emas\b|\bLv\.'),
      'ja': RegExp(r'おねがい|模様替え|金のタネ|周回|フォトカード|お手紙ボックス'),
      'vi': RegExp(
        r'\bLv\.|Vé Vườn|[KkVv]hu vườn còn hạn|Cơ hội lên cấp|đơn hàng|[Hh]òm thư',
      ),
      'id': RegExp(r'Pass Taman|Pass Kebun|[Mm]ulai [Uu]lang|[Pp]esanan'),
      'ko': RegExp(r'쪽지함|편지함'),
    };
    const allowed = {'item.stardust.18'}; // 별 보석
    for (final e in banned.entries) {
      final bad = [
        for (final kv in lang(e.key).entries)
          if (!kv.key.startsWith('patch.') &&
              !allowed.contains(kv.key) &&
              e.value.hasMatch(
                kv.value.replaceAll(RegExp(r'\{\w+\}|\[\[[^\]]*\]\]'), ''),
              ))
            '${kv.key}: ${kv.value}',
      ];
      expect(bad, isEmpty, reason: e.key);
    }
  });

  test('존댓말 친구 대사: 짝이 모두 있고 한국어 · 일본어는 존댓말', () {
    for (final l in ['ko', 'en', 'ja', 'es', 'vi', 'id', 'de', 'tr']) {
      final m = lang(l);
      for (final k in m.keys.where((k) => k.startsWith('line.')).toList()) {
        expect(m, contains(k.replaceFirst('line.', 'lineP.')), reason: '$l $k');
      }
    }
    final ko = lang('ko');
    for (final e in ko.entries.where((e) => e.key.startsWith('lineP.'))) {
      expect(e.value, matches(RegExp('요[.!?]|요\$|네, ')), reason: e.key);
    }
    for (final id in Friends.polite) {
      expect(Friends.all.any((d) => d.id == id), isTrue);
    }
  });

  test('자동 놓기 · 자동 합치기에는 자동 표시가 붙는다 (소리 작게, 진동 없이)', () async {
    GameState.debugAlwaysLucky = true;
    addTearDown(() => GameState.debugAlwaysLucky = false);
    final g = GameState(random: Random(2));
    g.setTutorial(99);
    g.energy = 100;
    final got = <GameEvent>[];
    final sub = g.events.listen(got.add);
    g.tapSpawner();
    expect(g.autoSpawnOnce(), isTrue);
    await pumpEventQueue();
    expect(
      [for (final e in got.whereType<LuckySpawnEvent>()) e.auto],
      [false, true],
    );
    await sub.cancel();
    expect(AudioService.softScale, lessThan(0.5));
  });

  test('업적은 모두 깰 수 있다: 여행을 다녀오면 센다', () {
    expect(Achievements.all.any((d) => d.stat == Stat.stored), isFalse);
    var now = DateTime(2026, 12, 25, 12);
    final g = GameState(random: Random(1), clock: () => now)
      ..renewCount = 1
      ..level = 30;
    g.friends.addAll(['bori', 'dubu']);
    final d = g.tripDests.first.id;
    Trip trip(Duration ago) => Trip(
      friend: 'bori',
      look: '',
      dest: d,
      start: now.subtract(ago),
      cost: 100,
      reward: const TripReward(gems: 1),
    );
    g.trips = [trip(const Duration(days: 2)), null, null];
    expect(g.claimTrip(0), isNotNull);
    expect(g.stat(Stat.trips), 1);
    // 도중에 부른 여행은 세지 않는다
    g.trips = [trip(const Duration(minutes: 5)), null, null];
    expect(g.recallTrip(0), isNotNull);
    expect(g.stat(Stat.trips), 1);
    final a = Achievements.all.firstWhere((d) => d.id == 'trips');
    expect(g.achievementClaimable(a), isTrue);
  });

  test('원화 값은 한국어에서만, 레벨 표기는 언어마다 하나', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await L10n.instance.init();
    for (final (l, lv) in [
      ('ko', 'Lv.7'),
      ('en', 'Lv.7'),
      ('es', 'Nv.7'),
      ('vi', 'Cấp 7'),
    ]) {
      await L10n.instance.setLanguage(l);
      expect(lvText(7), lv);
      expect(storePriceLabel(null, '₩1,900'), l == 'ko' ? '₩1,900' : '—');
      expect(storePriceLabel(r'$1.99', '₩1,900'), r'$1.99');
    }
  });

  testWidgets('레벨 9 → 10: 없는 강화가 아니라 다음 정원을 소개한다', (t) async {
    final g = GameState(random: Random(5));
    g.setTutorial(99);
    g.storyIntroSeen = true;
    g.currentArea = 1;
    g.areaBest = 1;
    g.level = 8;
    SharedPreferences.setMockInitialValues({'tutorial_v1': 99});
    await t.runAsync(() async {
      await L10n.instance.init();
      await L10n.instance.setLanguage('ko');
      await Art.init();
    });
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: HomeScreen(
          game: g,
          ads: AdsService(isAdFree: () => true),
          billing: BillingService(),
          openSettings: (_) {},
        ),
      ),
    );
    Finder says(String x) => find.byWidgetPredicate(
      (w) =>
          w is Text &&
          (w.data ?? w.textSpan?.toPlainText() ?? '')
              .replaceAll('\u2060', '')
              .replaceAll('\n', ' ')
              .contains(x),
    );
    await t.pump(const Duration(milliseconds: 300));
    g.debugEmit(LevelUpEvent(9, const [], 10, 0, 15, 0));
    await t.pump(const Duration(milliseconds: 200));
    await t.pump(const Duration(seconds: 1));
    expect(says('다음 Lv.10에는 햇살 텃밭'), findsOneWidget);
    Navigator.of(t.element(says('다음 Lv.10에는'))).pop();
    await t.pump(const Duration(seconds: 1));
    g.debugEmit(LevelUpEvent(10, Leveling.unlockedAt(10), 10, 0, 15, 0));
    await t.pump(const Duration(milliseconds: 200));
    await t.pump(const Duration(seconds: 1));
    expect(says('반짝 연못을 다 꾸미면 가는 길이 열려요'), findsOneWidget);
    expect(says('바구니 품질'), findsNothing);
    expect(says('강화 열기'), findsNothing); // 없는 강화로 보내던 버튼
    expect(says('다음 Lv.15에는 별빛 언덕'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 60));
  });
}
