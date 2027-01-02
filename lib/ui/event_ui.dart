import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'widgets/pop_dialog.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/event_garden.dart';
import '../game/event_pass.dart';
import '../game/photo_cards.dart';
import '../game/format.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../services/analytics_service.dart';
import '../services/audio_service.dart';
import '../services/billing_service.dart';
import 'bundle_ui.dart';
import 'event_garden_ui.dart';
import 'cards_ui.dart';
import 'decor_ui.dart' show GardenShot;
import 'garden/garden_scene.dart' show GardenScene;
import 'pass_ui.dart';
import 'sheets.dart';
import 'social_ui.dart' show SheetTabs;
import 'story_ui.dart';
import 'theme.dart';
import 'widgets/frame_box.dart';
import 'widgets/fit_line.dart';
import 'widgets/icon_text.dart';
import 'widgets/offer_parts.dart';
import 'widgets/reward_popup.dart';
import 'widgets/rich_dialog.dart';
import 'widgets/round_frame.dart';
import 'widgets/why_tap.dart';

/// 월간 이벤트 화면 (D-112): 배너 · 오늘의 퀘스트 · 패스 · 20칸 사다리 (무료 | 칸 | 패스).
Future<void> showEventSheet(
  BuildContext context,
  BillingService billing,
  GameState game, {
  Future<bool> Function(AdKind kind)? watchAd,
  int? tab,
}) {
  final def = game.currentEvent;
  if (def == null) return Future.value();
  // 이벤트 첫 열기: 1막 이야기 먼저 (D-122)
  if (!game.eventStorySeen.contains('${def.id}:0')) {
    return showEventStory(context, game, def, '0').then((_) {
      if (context.mounted) {
        return showEventSheet(
          context,
          billing,
          game,
          watchAd: watchAd,
          tab: tab,
        );
      }
    });
  }
  game.markEventSheet(def.id);
  Analytics.instance.log('event_open', {
    'event': def.id,
    'step': game.eventStep,
    'quests': game.questsDone,
    'pass': game.hasEventPass ? 1 : 0,
  });
  final theme = EventTheme.of(def.id);
  // 한 창에 다 쌓지 않고 셋으로 나눈다 (D-448): 오늘 · 보상 · 패스. 받을 것이 있으면 보상부터.
  var at = tab ?? (game.eventClaimable > 0 ? 1 : 0);
  final turn = ValueNotifier(0);
  // 상품을 본 것은 패스 탭을 열었을 때
  void seen() {
    if (at != 2 || game.hasEventPass) return;
    Analytics.instance.offerView(
      billing.eventPassSku(withGarden: game.passActive),
      'event',
    );
  }

  seen();
  void go(int i) {
    if (i == at) return;
    sfx(Sfx.tap);
    at = i;
    turn.value++;
    seen();
  }

  var had = game.hasEventPass;
  return showGameSheet(context, Listenable.merge([billing, game, turn]), () {
    final sell = !game.hasEventPass;
    // 막 샀으면 금빛 칸이 열린 보상 탭으로 (다른 패스 할인이 먼저 보이던 것, D-465)
    if (!sell && !had) {
      had = true;
      at = 1;
    }
    final passTab = sell || game.passMonthOffer;
    // 패스를 사면 패스 탭이 없어지고, 열린 금빛 칸이 있는 보상으로
    if (at == 2 && !passTab) at = 1;
    return SheetFrame(
      // 탭을 옮기면 맨 위부터
      key: ValueKey('event-$at'),
      title: tr('event.name.${def.id}'),
      icon: 'event_calendar',
      fill: true,
      pinned: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: SheetTabs(
          index: at,
          labels: [
            tr('event.tabToday'),
            tr('event.tabGift'),
            if (passTab) tr('event.passTrack'),
          ],
          dots: [false, game.eventClaimable > 0, false],
          onTap: go,
        ),
      ),
      bottom: at == 2 && sell ? PassBuyBar(billing: billing, game: game) : null,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [theme.top, theme.bottom],
          ),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(2, 2, 2, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: switch (at) {
              0 => [
                _Banner(def: def, game: game),
                const SizedBox(height: 10),
                _Quests(
                  game: game,
                  def: def,
                  watchAd: watchAd,
                  onLocked: () => go(2),
                ),
                if (game.eventGardenOpen case final g?) ...[
                  const SizedBox(height: 10),
                  _GardenEntry(game: game, garden: g),
                ],
              ],
              1 => [
                if (game.eventClaimable > 0) ...[
                  FilledButton(
                    style: framedButton(
                      FilledButton.styleFrom(minimumSize: const Size(0, 54)),
                      'button_green',
                    ),
                    onPressed: () => claimAllEvent(context, game),
                    child: IconText(
                      tr('ach.claimAll', {'n': game.eventClaimable}),
                      style: const TextStyle(fontSize: 19),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                _Ladder(
                  game: game,
                  def: def,
                  theme: theme,
                  onLocked: () => go(2),
                ),
              ],
              _ => [
                if (sell)
                  PassShop(billing: billing, game: game, def: def)
                else
                  BundleCard(passMonthBundle(billing, game), billing: billing),
              ],
            },
          ),
        ),
      ),
    );
  });
}

/// 이벤트마다 화면 색 (D-197): 시트 바탕 · 사다리 바탕 · 머리 띠.
class EventTheme {
  const EventTheme(this.top, this.bottom, this.ladder, this.accent);
  final Color top, bottom, ladder, accent;

  static EventTheme of(String id) => switch (id) {
    'onsen' => const EventTheme(
      Color(0xFFE9DDF6),
      Color(0xFFFBE6EE),
      Color(0xFFF8F2FC),
      Color(0xFF8E6FC4),
    ),
    'cocoa' => const EventTheme(
      Color(0xFFF1DFCB),
      Color(0xFFFBEFE2),
      Color(0xFFFFF8F0),
      Color(0xFF9A6342),
    ),
    'bloom' => const EventTheme(
      Color(0xFFFBDDE7),
      Color(0xFFE9F6DD),
      Color(0xFFFFF7FA),
      Color(0xFFD9708F),
    ),
    'rain' => const EventTheme(
      Color(0xFFD5EBF6),
      Color(0xFFDFF3E4),
      Color(0xFFF3FAFC),
      Color(0xFF3F8FB0),
    ),
    'leafy' => const EventTheme(
      Color(0xFFDDEFCB),
      Color(0xFFFBF5DE),
      Color(0xFFF9FCF1),
      Color(0xFF5C9440),
    ),
    'beach' => const EventTheme(
      Color(0xFFCDEBF7),
      Color(0xFFFFF0CF),
      Color(0xFFF4FBFE),
      Color(0xFF2F92B8),
    ),
    'meteor' => const EventTheme(
      Color(0xFFD6D6F5),
      Color(0xFFE9E2FA),
      Color(0xFFF6F5FE),
      Color(0xFF5A5FB4),
    ),
    'moon' => const EventTheme(
      Color(0xFFF7E7B8),
      Color(0xFFE3EDD3),
      Color(0xFFFDFAEE),
      Color(0xFF8A7A35),
    ),
    'harvest' => const EventTheme(
      Color(0xFFFBDDB2),
      Color(0xFFFFF1C9),
      Color(0xFFFFFAEE),
      Color(0xFFC1702A),
    ),
    'camp' => const EventTheme(
      Color(0xFFF3D3B4),
      Color(0xFFE7E6C2),
      Color(0xFFFDF7EC),
      Color(0xFFB4592F),
    ),
    'snowfest' => const EventTheme(
      Color(0xFFD3E6F8),
      Color(0xFFFBDDE0),
      Color(0xFFF5FAFE),
      Color(0xFFC24A55),
    ),
    'rainbow' => const EventTheme(
      Color(0xFFFBD9E6),
      Color(0xFFE4DCFB),
      Color(0xFFFBF7FF),
      Color(0xFF9A6CC8),
    ),
    _ => const EventTheme(
      Color(0xFFE6F2DC),
      Color(0xFFFFF6E2),
      Color(0xFFFFFBF0),
      Color(0xFF6FA84B),
    ),
  };
}

/// 모두 받기: 재화는 합쳐서, 부스트 · 배지 · 의상 · 기념품은 그림으로 하나씩 (D-339).
void claimAllEvent(BuildContext context, GameState game) {
  final def = game.currentEvent;
  if (def == null) return;
  final b = (game.gems, game.energy, game.stars, game.coins);
  final items = <Goods>[];
  for (var i = 0; i < game.eventStep; i++) {
    for (final p in [false, true]) {
      // 받기 전 그림: 받은 뒤에는 이미 가진 것이라 다른 보상으로 보일 수 있다
      final r = (p ? EventPass.premium : EventPass.free)[i];
      final (art, label) = rewardShow(game, def, r, p);
      if (game.claimEventStep(i, premium: p) == null) continue;
      if (!const {
        RewardKind.energy,
        RewardKind.coins,
        RewardKind.stars,
        RewardKind.gems,
      }.contains(r.kind)) {
        // '60분'만으로는 무엇인지 모른다: 부스트 이름을 함께
        final boost = switch (r.kind) {
          RewardKind.boostCoins => BoostKind.coins,
          RewardKind.boostEnergy => BoostKind.energy,
          RewardKind.boostLucky => BoostKind.lucky,
          _ => null,
        };
        items.add(
          Goods(
            art,
            boost == null ? label : '${tr('boost.${boost.name}')} $label',
          ),
        );
      }
    }
  }
  final got = Reward(
    gems: game.gems - b.$1,
    energy: game.energy - b.$2,
    stars: game.stars - b.$3,
    coins: (game.coins - b.$4).round(),
  );
  RewardPopup.showGoods(
    context,
    goods: [...items, ...goodsOf(got)],
    title: tr('reward.got'),
    ok: tr('trip.take'),
  );
}

/// 배너 (D-401): 왼쪽에 이벤트 친구가 옷을 입고 서서 손을 흔들고, 옆에 남은 날 · 지금 몇 칸 · 막대.
/// 이름은 창 제목에 있으니 되풀이하지 않는다.
class _Banner extends StatelessWidget {
  const _Banner({required this.def, required this.game});
  final EventDef def;
  final GameState game;

  @override
  Widget build(BuildContext context) {
    final days = game.eventEnds.difference(game.now).inHours ~/ 24 + 1;
    final n = min(game.eventStep, EventPass.steps);
    final look = Art.eventStar(def);
    // 배너 그림은 왼쪽이 비어 있다: 친구가 거기에 온몸으로 서고, 글과 막대는 그 옆에
    const side = 112.0;
    return RoundFrame(
      radius: 18,
      width: 2.5,
      line: const Color(0xFF7A5230),
      child: AspectRatio(
        aspectRatio: 2.75,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (Art.has(def.banner))
              Image.asset(def.banner, fit: BoxFit.cover)
            else
              const ColoredBox(color: Color(0xFFE6F2DC)),
            if (look.available)
              Positioned(
                left: 4,
                top: 4,
                bottom: 4,
                width: side - 8,
                child: Stack(
                  alignment: Alignment.bottomCenter,
                  children: [
                    // 발밑 그림자
                    Container(
                      width: 58,
                      height: 10,
                      margin: const EdgeInsets.only(bottom: 3),
                      decoration: const BoxDecoration(
                        borderRadius: BorderRadius.all(
                          Radius.elliptical(29, 5),
                        ),
                        color: Color(0x33402A4A),
                      ),
                    ),
                    ArtImage(look, size: side - 8),
                  ],
                ),
              ),
            Positioned(
              left: side,
              top: 12,
              child: TagRibbon(tr('event.daysLeft', {'n': days}), size: 13),
            ),
            Positioned(
              left: side,
              right: 10,
              bottom: 12,
              child: Container(
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: const Color(0xF2FFFBF0),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Row(
                  children: [
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 130),
                      child: FitLine.oneLine(
                        tr('event.prog', {'n': n, 'max': EventPass.steps}),
                        style: const TextStyle(fontSize: 16, color: _ink),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _Bar(value: n / EventPass.steps, height: 10),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _ink = Color(0xFF4E3B29);
const _soft = Color(0xFF7A6650);
const _line = Color(0xFFE2D3B5);

class _Bar extends StatelessWidget {
  const _Bar({required this.value, this.height = 7, this.done = false});
  final double value, height;
  final bool done;
  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
    value: value.clamp(0.0, 1.0),
    minHeight: height,
    color: done ? Palette.primary : const Color(0xFFF0B429),
    backgroundColor: const Color(0xFFEDE3CC),
    borderRadius: BorderRadius.circular(height / 2),
  );
}

/// 오늘의 퀘스트 (D-401): 도장 세 개 · 퀘스트 네 줄 · 다 하면 받을 다음 보상.
class _Quests extends StatelessWidget {
  const _Quests({
    required this.game,
    required this.def,
    required this.onLocked,
    this.watchAd,
  });

  /// 잠긴 금빛 보상을 누르면 패스 탭으로.
  final VoidCallback onLocked;
  final GameState game;
  final EventDef def;

  /// 광고 퀘스트 옆 '보기' 버튼 (D-116).
  final Future<bool> Function(AdKind kind)? watchAd;

  static const icons = {
    QuestKind.visit: 'alarm',
    QuestKind.merge: 'event_sprout',
    QuestKind.spark: 'sparkle',
    QuestKind.ad: 'ad',
  };

  Widget _row(QuestKind k) {
    final max = EventPass.target[k]!;
    final done = game.questDone(k);
    final n = min(game.questCount(k), max);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          ArtImage(IconText.resolve(icons[k]!), size: 32),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FitLine(
                  tr('event.quest.${k.name}', {'n': max}),
                  maxLines: 2,
                  minScale: 0.9,
                  style: TextStyle(
                    fontSize: 14.5,
                    height: 1.15,
                    color: done ? _soft : _ink,
                  ),
                ),
                const SizedBox(height: 4),
                _Bar(value: n / max, done: done),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 76,
            height: 34,
            child: done
                ? Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: ArtImage(Art.icon('check'), size: 26),
                  )
                : k == QuestKind.ad && watchAd != null
                ? FilledButton(
                    style: framedButton(
                      FilledButton.styleFrom(
                        backgroundColor: Palette.ad,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      'button_purple',
                    ),
                    onPressed: () => watchAd!(AdKind.event),
                    child: FitLine.oneLine(
                      '[[ad]] ${tr('event.watch')}',
                      style: const TextStyle(fontSize: 14),
                    ),
                  )
                : Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Text(
                      '$n / $max',
                      style: const TextStyle(fontSize: 15, color: _soft),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  /// 다음 칸의 보상 둘: 무료 · 패스.
  Widget _next() {
    final i = game.eventStep;
    Widget tile(bool premium) {
      final r = (premium ? EventPass.premium : EventPass.free)[i];
      final (art, label) = rewardShow(game, def, r, premium);
      final locked = premium && !game.hasEventPass;
      return Expanded(
        child: GestureDetector(
          onTap: locked ? onLocked : null,
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: _cellBox(premium),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ArtImage(art, size: 30),
                const SizedBox(width: 5),
                Flexible(
                  child: FitLine(
                    label,
                    maxLines: 2,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.05,
                      color: _ink,
                    ),
                  ),
                ),
                if (locked) ...[
                  const SizedBox(width: 4),
                  ArtImage(Art.icon('event_gold_lock'), size: 18),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 6),
        const Divider(height: 1, color: Color(0xFFEFE3C8)),
        const SizedBox(height: 8),
        FitLine.oneLine(
          tr('event.next', {'n': i + 1}),
          style: const TextStyle(fontSize: 14, color: _soft),
        ),
        const SizedBox(height: 5),
        Row(children: [tile(false), const SizedBox(width: 8), tile(true)]),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final full = game.eventStep >= EventPass.steps;
    final up = full || game.eventSteppedToday;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _line, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FitLine.oneLine(
                      tr('event.today'),
                      style: const TextStyle(fontSize: 18, color: _ink),
                    ),
                    const SizedBox(height: 1),
                    FitLine(
                      full
                          ? tr('event.allDone')
                          : up
                          ? tr('event.todayDone')
                          : tr('event.todayHint', {
                              'need': EventPass.questsNeeded,
                            }),
                      maxLines: 2,
                      minScale: 0.9,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.2,
                        color: up ? Palette.primary : _soft,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              for (var i = 0; !full && i < EventPass.questsNeeded; i++)
                Padding(
                  padding: const EdgeInsets.only(left: 3),
                  child: Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFFFFF6E2),
                      border: Border.all(color: const Color(0xFFE6BD62)),
                    ),
                    child: up || i < game.questsDone
                        ? ArtImage(Art.icon('check'), size: 22)
                        : Text(
                            '${i + 1}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFFB59A6A),
                            ),
                          ),
                  ),
                ),
            ],
          ),
          // 20칸을 다 채우면 할 일이 없으니 퀘스트 줄도 두지 않는다
          if (!full) ...[
            const SizedBox(height: 6),
            // 한 칸을 올린 뒤에는 남은 퀘스트를 해도 얻는 것이 없다. '0 / 1' 만 남아 버튼이 사라진 것처럼 보이던 것 (D-476)
            for (final k in QuestKind.values)
              if (!up || game.questDone(k)) _row(k),
            _next(),
          ],
        ],
      ),
    );
  }
}

/// 보상 칸 바탕: 무료 = 흰색, 패스 = 금빛.
BoxDecoration _cellBox(bool premium, {bool can = false}) => BoxDecoration(
  gradient: premium
      ? const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFBEA), Color(0xFFFFEDB8)],
        )
      : null,
  color: premium ? null : Colors.white,
  borderRadius: BorderRadius.circular(14),
  border: Border.all(
    color: can
        ? Palette.primary
        : premium
        ? const Color(0xFFE6BD62)
        : _line,
    width: can ? 2.5 : 1.5,
  ),
);

/// 사다리 (D-115 → D-401): 세로로 이어지는 진행 막대 + 칸 메달, 왼쪽 = 무료 보상, 오른쪽 = 패스 보상.
/// 다음에 오를 칸은 밝은 띠로 짚고, 다 받은 지난 칸은 접어 둔다.
class _Ladder extends StatefulWidget {
  const _Ladder({
    required this.game,
    required this.def,
    required this.theme,
    required this.onLocked,
  });
  final GameState game;
  final EventDef def;
  final EventTheme theme;
  final VoidCallback onLocked;

  @override
  State<_Ladder> createState() => _LadderState();
}

class _LadderState extends State<_Ladder> {
  bool _all = false, _ahead = false;

  /// 앞으로 갈 칸은 이만큼만 펴 두고, 마지막 큰 선물은 늘 보인다 (D-448).
  static const _show = 3;

  /// 앞에서부터 받을 것이 남지 않은 칸 수 (바로 앞 한 칸은 남긴다).
  int get _past {
    final g = widget.game;
    var n = 0;
    while (n < g.eventStep - 1 &&
        g.eventClaimedFree.contains(n) &&
        (!g.hasEventPass || g.eventClaimedPrem.contains(n))) {
      n++;
    }
    return n >= 2 ? n : 0;
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    final from = _all ? 0 : _past;
    const last = EventPass.steps - 1;
    final to = max(from, g.eventStep) + _show;
    // 접어도 두 칸 이하면 그냥 다 편다
    final fold = !_ahead && last - to > 2;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
      decoration: BoxDecoration(
        color: widget.theme.ladder,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: widget.theme.accent.withValues(alpha: 0.45),
          width: 1.5,
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _pillar(false)),
                const SizedBox(width: 48),
                Expanded(child: _pillar(true)),
              ],
            ),
          ),
          Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _head('event_sprout', tr('event.freeTrack'), false),
                  ),
                  const SizedBox(width: 48),
                  Expanded(
                    child: _head('event_pass', tr('event.passTrack'), true),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (from > 0)
                _foldRow('[[check]] ${tr('event.past', {'n': from})}', () {
                  _all = true;
                }),
              for (var i = from; i < EventPass.steps; i++)
                if (fold && i == to)
                  _foldRow(tr('event.ahead', {'n': last - to}), () {
                    _ahead = true;
                  })
                else if (!fold || i < to || i == last)
                  Container(
                    height: i == last
                        ? 116
                        // '받기'가 있는 칸은 조금 높게
                        : i < g.eventStep && g.eventClaimable > 0
                        ? 76
                        : 68,
                    decoration: i == g.eventStep
                        ? BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(16),
                          )
                        : null,

                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _RewardCell(
                            game: g,
                            def: widget.def,
                            i: i,
                            premium: false,
                          ),
                        ),
                        _TrackNode(i: i, step: g.eventStep, first: i == from),
                        Expanded(
                          child: _RewardCell(
                            game: g,
                            def: widget.def,
                            i: i,
                            premium: true,
                            onLocked: widget.onLocked,
                          ),
                        ),
                      ],
                    ),
                  ),
              const SizedBox(height: 5),
            ],
          ),
        ],
      ),
    );
  }

  /// 접어 둔 칸들: 누르면 편다.
  Widget _foldRow(String label, VoidCallback open) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () {
      sfx(Sfx.tap);
      setState(open);
    },
    child: Container(
      height: 34,
      alignment: Alignment.center,
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(12),
      ),
      child: FitLine.oneLine(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 14, color: _soft),
      ),
    ),
  );

  /// 두 줄기둥의 바탕: 무료 = 연두, 패스 = 금빛. 머리부터 마지막 칸까지 한 장으로 이어진다 (D-471).
  static Widget _pillar(bool pass) => DecoratedBox(
    decoration: BoxDecoration(
      color: pass ? const Color(0xFFFFF0C4) : const Color(0xFFE6F3D3),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: _edge(pass), width: 2),
    ),
  );
  static Color _edge(bool pass) =>
      pass ? const Color(0xFFD39A2C) : const Color(0xFF7FB254);

  /// 기둥 머리 (D-471: 작은 리본이 칸과 따로 떠 있던 것). 패스가 없으면 누르면 패스 탭으로.
  Widget _head(String icon, String label, bool pass) {
    final sell = !widget.game.hasEventPass;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: pass && sell ? widget.onLocked : null,
      child: Container(
        height: 54,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: pass
                ? const [Color(0xFFFFE690), Color(0xFFFFC94A)]
                : const [Color(0xFFCDEDA6), Color(0xFF9FD86E)],
          ),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          border: Border.all(color: _edge(pass), width: 2),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ArtImage(Art.icon(icon), size: 36),
            const SizedBox(width: 5),
            Flexible(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FitLine.oneLine(
                    label,
                    style: const TextStyle(
                      fontSize: 18,
                      height: 1.15,
                      color: Color(0xFF4E3318),
                    ),
                  ),
                  if (sell)
                    FitLine.oneLine(
                      tr(pass ? 'event.passOutfit' : 'event.freeAll'),
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.2,
                        color: pass
                            ? const Color(0xFF7D5208)
                            : const Color(0xFF3F6B22),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 진행 막대 한 칸 (세로): 위아래로 이어지는 막대(지난 칸까지 초록) + 가운데 칸 메달.
class _TrackNode extends StatelessWidget {
  const _TrackNode({required this.i, required this.step, required this.first});

  /// 보이는 첫 칸.
  final bool first;
  final int i;
  final int step;

  @override
  Widget build(BuildContext context) {
    final reached = i < step;
    const line = BorderSide(color: Color(0xFFB99A6B), width: 1.5);
    Widget half(bool on, {required bool top}) => Expanded(
      child: Container(
        width: 14,
        decoration: BoxDecoration(
          color: on ? const Color(0xFF7CCB4E) : const Color(0xFFEDE2C8),
          border: Border(
            left: line,
            right: line,
            top: top && first ? line : BorderSide.none,
            bottom: !top && i == EventPass.steps - 1 ? line : BorderSide.none,
          ),
          borderRadius: BorderRadius.vertical(
            top: top && first ? const Radius.circular(7) : Radius.zero,
            bottom: !top && i == EventPass.steps - 1
                ? const Radius.circular(7)
                : Radius.zero,
          ),
        ),
      ),
    );
    final medal = reached
        ? 'event_step_on'
        : i == step
        ? 'event_step_gold'
        : 'event_step';
    return SizedBox(
      width: 48,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Column(
            children: [
              half(i < step, top: true),
              half(i + 1 < step, top: false),
            ],
          ),
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: Art.frame(medal).available
                ? BoxDecoration(
                    image: DecorationImage(
                      image: AssetImage(Art.frame(medal).path),
                      fit: BoxFit.contain,
                    ),
                  )
                : BoxDecoration(
                    shape: BoxShape.circle,
                    color: reached
                        ? const Color(0xFF7CCB4E)
                        : const Color(0xFFFFF6E2),
                    border: Border.all(
                      color: const Color(0xFF5A3A22),
                      width: 2,
                    ),
                  ),
            child: Text(
              '${i + 1}',
              style: TextStyle(
                fontSize: 15,
                color: reached ? Colors.white : const Color(0xFF8A7660),
                shadows: reached
                    ? const [Shadow(color: Color(0xFF3E7A38), blurRadius: 2)]
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 보상 칸 하나 (무료 = 흰 카드, 패스 = 금빛 카드): 그림 + 양을 가로로.
/// 받을 수 있으면 주황 테두리 + 빨간 점, 받았으면 흐리게 + 체크, 패스가 없으면 금 자물쇠.
class _RewardCell extends StatelessWidget {
  const _RewardCell({
    required this.game,
    required this.def,
    required this.i,
    required this.premium,
    this.onLocked,
  });
  final GameState game;
  final EventDef def;
  final int i;
  final bool premium;
  final VoidCallback? onLocked;

  @override
  Widget build(BuildContext context) {
    final r = (premium ? EventPass.premium : EventPass.free)[i];
    final reached = i < game.eventStep;
    final claimed = (premium ? game.eventClaimedPrem : game.eventClaimedFree)
        .contains(i);
    final locked = premium && !game.hasEventPass;
    final can = reached && !claimed && !locked;
    final (art, label) = rewardShow(game, def, r, premium);
    final big = r.kind == RewardKind.finale || r.kind == RewardKind.badge;
    return GestureDetector(
      onTap: can
          ? () {
              final b = (game.gems, game.energy, game.stars, game.coins);
              if (game.claimEventStep(i, premium: premium) == null) return;
              sfx(Sfx.unlock);
              final got = Reward(
                gems: game.gems - b.$1,
                energy: game.energy - b.$2,
                stars: game.stars - b.$3,
                coins: (game.coins - b.$4).round(),
              );
              if (big) {
                RewardPopup.showBig(
                  context,
                  got,
                  title: tr('reward.got'),
                  goods: [Goods(art, label)],
                );
                return;
              }
              RewardPopup.show(context, got, title: tr('reward.got'), art: art);
            }
          : locked
          ? onLocked
          : !reached
          // 아직 안 온 칸: 어떻게 오르는지 (눌러도 아무 일이 없었다)
          ? () => WhyTap.say(
              context,
              tr('event.todayHint', {'need': EventPass.questsNeeded}),
            )
          : null,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        // 마지막 칸은 이름이 길어(Bata termal esponjosa) 안쪽 여백을 줄인다 (D-200)
        padding: EdgeInsets.symmetric(
          horizontal: r.kind == RewardKind.finale ? 3 : 6,
        ),
        decoration: _cellBox(premium, can: can),
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Opacity(
              opacity: claimed ? 0.45 : 1,
              child: r.kind == RewardKind.finale
                  ? _Finale(art: art, label: label, can: can)
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // 이름이 길면(배지) 두 줄로
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            ArtImage(art, size: can ? 30 : 36),
                            const SizedBox(width: 6),
                            Flexible(
                              child: FitLine(
                                label,
                                maxLines: 2,
                                style: const TextStyle(
                                  fontSize: 16,
                                  height: 1.1,
                                  color: _ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (can) const _TakePill(),
                      ],
                    ),
            ),
            // 받은 칸: 숫자를 가리지 않게 모서리에 체크
            if (claimed)
              Positioned(
                right: -2,
                top: 4,
                child: ArtImage(Art.icon('check'), size: 22),
              ),
            if (locked)
              Positioned(
                right: -9,
                top: -7,
                child: ArtImage(Art.icon('event_gold_lock'), size: 22),
              ),
          ],
        ),
      ),
    );
  }
}

/// 받을 수 있는 칸의 '받기'.
class _TakePill extends StatelessWidget {
  const _TakePill();
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 3),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
    decoration: BoxDecoration(
      color: Palette.primary,
      borderRadius: BorderRadius.circular(10),
    ),
    child: FitLine.oneLine(
      tr('ach.claim'),
      style: const TextStyle(fontSize: 13, color: Colors.white),
    ),
  );
}

/// 마지막 칸 (기념품 · 한정 의상, D-198): 빛살 위에 크게, 이름은 아래.
class _Finale extends StatelessWidget {
  const _Finale({required this.art, required this.label, this.can = false});
  final bool can;
  final ArtRef art;
  final String label;

  @override
  Widget build(BuildContext context) {
    final rays = Art.frame('rays');
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          width: 62,
          height: can ? 50 : 62,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              if (rays.available)
                Opacity(
                  opacity: 0.45,
                  child: Image.asset(rays.path, width: 84, height: 84),
                ),
              ArtImage(art, size: can ? 48 : 58),
            ],
          ),
        ),
        const SizedBox(height: 2),
        FitLine(
          label,
          maxLines: can ? 2 : 3,
          minScale: 0.75,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13.5, height: 1.05, color: _ink),
        ),
        if (can) const _TakePill(),
      ],
    );
  }
}

/// 보상 그림 · 글자 (그때 진행도 기준 양).
(ArtRef, String) rewardShow(
  GameState game,
  EventDef def,
  StepReward r,
  bool premium,
) {
  final n = game.rewardAmount(r);
  return switch (r.kind) {
    RewardKind.energy => (Art.icon('energy'), '+$n'),
    RewardKind.coins => (Art.icon('coins_m'), '+${fmt(n.toDouble())}'),
    RewardKind.stars => (Art.star, '+$n'),
    RewardKind.gems => (Art.icon('diamond'), '+$n'),
    RewardKind.boostCoins => (
      Art.icon(boostIcon(BoostKind.coins)),
      tr('shop.boostTime', {'n': n}),
    ),
    RewardKind.boostEnergy => (
      Art.icon(boostIcon(BoostKind.energy)),
      tr('shop.boostTime', {'n': n}),
    ),
    RewardKind.boostLucky => (
      Art.icon(boostIcon(BoostKind.lucky)),
      tr('shop.boostTime', {'n': n}),
    ),
    RewardKind.badge => (
      Art.has(def.badge) ? ArtRef(def.badge, '') : Art.icon('trophy'),
      tr('event.badge'),
    ),
    RewardKind.finale =>
      premium
          ? (
              Art.outfitArt(Friends.byId(def.friend), def.outfit).available
                  ? Art.outfitArt(Friends.byId(def.friend), def.outfit)
                  : Art.icon('outfit'),
              tr('event.outfit.${def.id}'),
            )
          : (
              def.souvenir != null &&
                      Art.has('assets/art/souvenirs/${def.souvenir}.webp')
                  ? ArtRef('assets/art/souvenirs/${def.souvenir}.webp', '')
                  : switch (def.effect) {
                      'rain' => const ArtRef(
                        'assets/art/decor/ev_rain_umbrella.webp',
                        '',
                      ),
                      'meteor' => const ArtRef(
                        'assets/art/items/stardust_12.webp',
                        '',
                      ),
                      'camp' => const ArtRef(
                        'assets/art/fx/maple_leaf_badge.webp',
                        '',
                      ),
                      'rainbow' => const ArtRef(
                        'assets/art/decor/ev_rainbow_bubbles.webp',
                        '',
                      ),
                      _ => Art.icon('event_souvenir_shelf'),
                    },
              tr('event.free.${def.id}'),
            ),
  };
}

/// 이벤트 정원 들어가기 (D-240): 아이콘 · 이름 · 놓은 수 · 화살표.
class _GardenEntry extends StatelessWidget {
  const _GardenEntry({required this.game, required this.garden});
  final GameState game;
  final EventGardenDef garden;
  @override
  Widget build(BuildContext context) {
    final n = game.eventPlaced(garden.event).length;
    final max = garden.decor.length;
    final done = n >= max;
    final card = PhotoCards.eventGarden(EventPass.byId(garden.event)!);
    return GestureDetector(
      onTap: () => openEventGarden(context, game, garden.event),
      child: RoundFrame(
        radius: 18,
        width: 2.5,
        line: const Color(0xFF7A5230),
        child: ColoredBox(
          color: const Color(0xFFFFFBEF),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 다 꾸민 모습을 먼저 보여 준다 (D-465)
              LayoutBuilder(
                builder: (_, b) => Stack(
                  children: [
                    SizedBox(
                      height: b.maxWidth / GardenScene.aspect,
                      width: b.maxWidth,
                      child: GardenShot(
                        game: game,
                        area: garden.view,
                        width: b.maxWidth,
                        height: b.maxWidth / GardenScene.aspect,
                        zoom: 1,
                        full: true,
                      ),
                    ),
                    Positioned(
                      left: 10,
                      top: 10,
                      child: TagRibbon(
                        tr(done ? 'evg.mine' : 'evg.preview'),
                        tone: TagTone.gold,
                        size: 13,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 9, 12, 11),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FitLine.oneLine(
                            tr('evg.enter', {
                              'name': tr('event.${garden.event}.garden'),
                            }),
                            style: const TextStyle(fontSize: 18, color: _ink),
                          ),
                          const SizedBox(height: 3),
                          FitLine(
                            done ? tr('evg.doneGot') : tr('evg.done'),
                            maxLines: 2,
                            style: const TextStyle(
                              fontSize: 13,
                              height: 1.2,
                              color: _soft,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Row(
                            children: [
                              Expanded(
                                child: _Bar(
                                  value: n / max,
                                  height: 10,
                                  done: done,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '$n/$max',
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: _ink,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    PhotoCardView(card: card, width: 58),
                    const SizedBox(width: 6),
                    ArtImage(Art.icon('chevron'), size: 20),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 이벤트 정원에서 하는 일 세 가지 (D-465): 공개 창에서 한눈에.
class EventPerks extends StatelessWidget {
  const EventPerks(this.def, {super.key});
  final EventDef def;

  @override
  Widget build(BuildContext context) {
    Widget one(Widget art, String key) =>
        RewardTile(art: art, value: tr(key), size: 48, small: true);
    return RewardTiles([
      one(ArtImage(Art.icon('star'), size: 42), 'evg.perkStar'),
      one(
        PhotoCardView(card: PhotoCards.eventGarden(def), width: 38),
        'evg.perkCard',
      ),
      one(
        ArtImage(
          Art.icon('event_calendar').available
              ? Art.icon('event_calendar')
              : Art.icon('party'),
          size: 42,
        ),
        'evg.perkDay',
      ),
    ]);
  }
}

/// 하루 한 칸 올랐다 (D-465): 칸에 도장이 찍히고, 오늘 보상을 그 자리에서 받는다.
/// 이벤트 창을 찾아 들어가야 받을 수 있던 것. 하루에 한 번뿐이다.
Future<void> showEventDay(
  BuildContext context,
  GameState game,
  EventDef def, {
  VoidCallback? onPass,
}) {
  final step = game.eventStep, i = step - 1;
  final pass = game.hasEventPass;
  final from = (step - 3).clamp(0, EventPass.steps - 5);
  final left = EventPass.steps - step;
  sfx(Sfx.unlock);
  haptic(Haptic.big);
  Widget tile(BuildContext ctx, bool premium) {
    final r = (premium ? EventPass.premium : EventPass.free)[i];
    final (art, label) = rewardShow(game, def, r, premium);
    final locked = premium && !pass;
    return GestureDetector(
      onTap: locked
          ? () {
              Navigator.pop(ctx);
              onPass?.call();
            }
          : null,
      child: Container(
        height: 116,
        padding: const EdgeInsets.fromLTRB(8, 7, 8, 8),
        decoration: BoxDecoration(
          color: premium ? const Color(0xFFFFEFB8) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: premium ? const Color(0xFFE0A93A) : const Color(0xFF9CCB7A),
            width: 2,
          ),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ArtImage(
                  Art.icon(
                    locked
                        ? 'event_gold_lock'
                        : premium
                        ? 'event_crown'
                        : 'event_sprout',
                  ),
                  size: 20,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: FitLine.oneLine(
                    tr(
                      locked
                          ? 'event.passLocked'
                          : premium
                          ? 'event.passTrack'
                          : 'event.freeTrack',
                    ),
                    style: TextStyle(
                      fontSize: 14,
                      color: premium
                          ? const Color(0xFF9A6A12)
                          : const Color(0xFF3E7A38),
                    ),
                  ),
                ),
              ],
            ),
            Expanded(child: Center(child: ArtImage(art, size: 44))),
            FitLine.oneLine(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, color: _ink),
            ),
          ],
        ),
      ),
    );
  }

  return popDialog<bool>(
    context: context,
    barrierDismissible: false,
    barrierColor: const Color(0xAA1E1A14),
    builder: (ctx) => RichDialog(
      band: eventScene(def, tag: true),
      party: true,
      closable: false,
      tag: tr('event.name.${def.id}'),
      title: tr('event.dayTitle', {'n': step}),
      body: [
        const SizedBox(height: 8),
        _Road(from: from, step: step),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: tile(ctx, false)),
            const SizedBox(width: 10),
            Expanded(child: tile(ctx, true)),
          ],
        ),
        const SizedBox(height: 8),
        FitLine(
          left > 0
              ? tr('event.dayNext', {
                  'name': rewardShow(game, def, EventPass.free.last, false).$2,
                  'n': left,
                })
              : tr('event.allDone'),
          maxLines: 2,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, height: 1.2, color: _soft),
        ),
      ],
      cta: tr('trip.take'),
      onCta: () => Navigator.pop(ctx, true),
    ),
  ).then((take) {
    if (take == true && context.mounted) claimAllEvent(context, game);
  });
}

/// 가로로 이어진 다섯 칸: 지나온 칸은 초록, 오늘 칸에는 도장이 찍힌다.
class _Road extends StatelessWidget {
  const _Road({required this.from, required this.step});
  final int from, step;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 56,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned(
          left: 24,
          right: 24,
          child: Container(
            height: 12,
            decoration: BoxDecoration(
              color: const Color(0xFFEDE2C8),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFFB99A6B), width: 1.5),
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: ((step - 1 - from) / 4).clamp(0.0, 1.0),
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF7CCB4E),
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ),
            ),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var i = from; i < from + 5; i++)
              i == step - 1
                  ? TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: const Duration(milliseconds: 900),
                      curve: const Interval(0.45, 1, curve: Curves.easeOutBack),
                      builder: (_, v, child) => Transform.scale(
                        scale: 1.8 - 0.8 * v,
                        child: Opacity(opacity: v.clamp(0, 1), child: child),
                      ),
                      child: ArtImage(Art.icon('stamp'), size: 54),
                    )
                  : _medal(i),
          ],
        ),
      ],
    ),
  );

  Widget _medal(int i) {
    final on = i < step;
    return Container(
      width: 42,
      height: 42,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        image: DecorationImage(
          image: AssetImage(
            Art.frame(on ? 'event_step_on' : 'event_step').path,
          ),
        ),
      ),
      child: Text(
        '${i + 1}',
        style: TextStyle(
          fontSize: 15,
          color: on ? Colors.white : const Color(0xFF8A7660),
        ),
      ),
    );
  }
}
