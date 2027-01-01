import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'widgets/pop_dialog.dart';

import 'widgets/reward_popup.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/format.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../services/analytics_service.dart';
import '../services/audio_service.dart';
import 'sheets.dart';
import 'widgets/rich_dialog.dart';
import 'widgets/round_frame.dart';
import 'widgets/stage_band.dart';
import 'theme.dart';
import 'widgets/offer_parts.dart';
import 'widgets/frame_box.dart';
import 'widgets/fit_line.dart';
import 'widgets/icon_text.dart';
import 'widgets/why_tap.dart';

export 'mail_ui.dart';

/// 보상 한 칸을 아이콘 문구로: "[[coin]]50 [[energy]]10 [[star]]1".
String rewardText(Reward r) => [
  if (r.coins > 0) '[[coin]]${fmt(r.coins.toDouble())}',
  if (r.energy > 0) '[[energy]]${r.energy}',
  if (r.stars > 0) '[[star]]${fmt(r.stars.toDouble())}',
  if (r.gems > 0) '[[diamond]]${r.gems}',
].join(' ');

// ---------------------------------------------------------------- 업적

/// 갈래 탭 (D-408): (글자 키, 그림). 맨 앞 '지금' 은 받을 것과 거의 다 한 것만.
const _achTabs = <(AchGroup?, String)>[
  (null, 'trophy'),
  (AchGroup.merge, 'sparkle'),
  (AchGroup.friend, 'heart'),
  (AchGroup.garden, 'decorate'),
  (AchGroup.trip, 'trip'),
  (AchGroup.daily, 'calendar'),
];

Future<void> showAchievementsSheet(BuildContext context, GameState game) {
  var tab = 0;
  final pick = ValueNotifier(0);
  return showGameSheet(context, Listenable.merge([game, pick]), () {
    bool over(AchievementDef d) =>
        game.achievementClaimedTiers(d) >= d.tiers.length;
    double near(AchievementDef d) => over(d)
        ? 0
        : game.achievementValue(d) / d.tiers[game.achievementClaimedTiers(d)];
    int rank(AchievementDef d) => game.achievementClaimable(d)
        ? 0
        : over(d)
        ? 2
        : 1;
    // 받을 수 있는 것 → 하는 중 (거의 다 한 것부터) → 다 끝난 것
    final sorted = [...Achievements.all]
      ..sort((a, b) {
        final r = rank(a).compareTo(rank(b));
        return r != 0 ? r : near(b).compareTo(near(a));
      });
    final ready = game.claimableAchievements;
    final group = _achTabs[tab].$1;
    final defs = group == null
        ? sorted.take(max(8, ready)).toList()
        : [
            for (final d in sorted)
              if (d.group == group) d,
          ];
    final total = [
      for (final d in Achievements.all) game.achievementClaimedTiers(d),
    ].fold(0, (a, b) => a + b);
    return SheetFrame(
      title: tr('ach.title'),
      pinned: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: Row(
          children: [
            for (var i = 0; i < _achTabs.length; i++) ...[
              if (i > 0) const SizedBox(width: 5),
              Expanded(
                child: _AchTab(
                  icon: _achTabs[i].$2,
                  label: tr('ach.tab.${_achTabs[i].$1?.name ?? 'now'}'),
                  on: i == tab,
                  dot: Achievements.all.any(
                    (d) =>
                        (i == 0 || d.group == _achTabs[i].$1) &&
                        game.achievementClaimable(d),
                  ),
                  onTap: () {
                    if (i == tab) return;
                    sfx(Sfx.tap);
                    tab = i;
                    pick.value++;
                  },
                ),
              ),
            ],
          ],
        ),
      ),
      fill: true,
      child: Column(
        // 탭마다 새로: 앞 탭에서 내린 자리가 남지 않게
        key: ValueKey(tab),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (tab == 0)
            SheetHero(
              bg: 'orchard',
              big: ready > 0 ? tr('ach.ready', {'n': ready}) : tr('ach.cheer'),
              note: tr('ach.total', {'n': total}),
              art: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  ArtImage(
                    Art.friend(Friends.byId('bori'), happy: true),
                    size: 92,
                  ),
                  ArtImage(Art.icon('trophy'), size: 58),
                ],
              ),
            ),
          if (tab == 0 && ready > 0) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 54,
              child: FilledButton(
                style: framedButton(FilledButton.styleFrom(), 'button_green'),
                onPressed: () {
                  sfx(Sfx.coin);
                  final r = game.claimAllAchievements();
                  RewardPopup.show(context, r, title: tr('reward.achievement'));
                },
                child: FitLine.oneLine(
                  tr('ach.claimAll', {'n': ready}),
                  style: const TextStyle(fontSize: 19, color: Colors.white),
                ),
              ),
            ),
          ],
          if (tab == 0) const SizedBox(height: 10),
          for (final d in defs) _AchRow(game: game, def: d),
        ],
      ),
    );
  });
}

class _AchTab extends StatelessWidget {
  const _AchTab({
    required this.icon,
    required this.label,
    required this.on,
    required this.dot,
    required this.onTap,
  });
  final String icon, label;
  final bool on, dot;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: on,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            height: 58,
            padding: const EdgeInsets.fromLTRB(3, 5, 3, 4),
            decoration: BoxDecoration(
              color: on ? const Color(0xFF8CC63F) : Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: on ? const Color(0xFF5E8F22) : const Color(0xFFE2D3B5),
                width: 2,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ArtImage(Art.icon(icon), size: 25),
                const SizedBox(height: 1),
                SizedBox(
                  width: double.infinity,
                  child: FitLine.oneLine(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.15,
                      color: on ? Colors.white : Palette.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (dot)
            Positioned(
              top: -3,
              right: -3,
              child: Container(
                width: 13,
                height: 13,
                decoration: BoxDecoration(
                  color: const Color(0xFFE5483B),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// 업적 한 칸 (D-401 · D-408): 지금 몇 번 했고 몇 번이면 되는지, 받을 보상은 아래 한 줄에 크게.
class _AchRow extends StatelessWidget {
  const _AchRow({required this.game, required this.def});
  final GameState game;
  final AchievementDef def;

  static const _soft = Color(0xFF7A6650);

  @override
  Widget build(BuildContext context) {
    final claimed = game.achievementClaimedTiers(def);
    final done = claimed >= def.tiers.length;
    final claimable = game.achievementClaimable(def);
    final target = def.tiers[done ? def.tiers.length - 1 : claimed];
    final value = done ? target : min(game.achievementValue(def), target);
    final r = game.achievementReward(def, claimed);
    final gifts = [
      if (r.coins > 0) ('coin', fmt(r.coins.toDouble())),
      if (r.energy > 0) ('energy', '${r.energy}'),
      if (r.stars > 0) ('star', fmt(r.stars.toDouble())),
      if (r.gems > 0) ('diamond', '${r.gems}'),
    ];
    // 만 번 아래는 1.00K 대신 1,000 으로
    String num(double v) => target < 10000 ? fmtInt(v.floor()) : fmt(v);
    final count = '${num(value)} / ${num(target)}';
    final button = SizedBox(
      height: 42,
      width: 92,
      child: FilledButton(
        style: framedButton(
          FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 10),
          ),
          'button_green',
        ),
        onPressed: () {
          sfx(Sfx.coin);
          final r = game.claimAchievement(def);
          if (r != null && rewardText(r).isNotEmpty) {
            RewardPopup.show(context, r, title: tr('reward.achievement'));
          }
        },
        child: FitLine.oneLine(
          tr('ach.claim'),
          style: const TextStyle(fontSize: 16, color: Colors.white),
        ),
      ),
    );
    Widget gift((String, String) g) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ArtImage(Art.icon(g.$1), size: 21),
        const SizedBox(width: 2),
        Text(g.$2, style: const TextStyle(fontSize: 16, height: 1.1)),
      ],
    );
    final name = FitLine(
      tr('ach.${def.id}'),
      maxLines: 2,
      style: const TextStyle(fontSize: 17, height: 1.2),
    );
    final desc = FitLine(
      tr('ach.${def.id}.desc', {'n': num(target)}),
      style: const TextStyle(fontSize: 14, height: 1.25, color: _soft),
    );
    final bar = LinearProgressIndicator(
      value: done ? 1 : (value / target).clamp(0.0, 1.0),
      minHeight: 9,
      borderRadius: BorderRadius.circular(5),
      backgroundColor: const Color(0xFFEDE3CC),
      color: claimable ? const Color(0xFFF0B429) : Palette.primary,
    );
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (claimable)
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [name, desc],
                ),
              ),
              const SizedBox(width: 8),
              button,
            ],
          )
        else ...[
          // 숫자는 이름 줄에: 설명이 카드 폭을 다 써서 한 줄에 들어간다
          Row(
            children: [
              Expanded(child: name),
              if (!done) ...[
                const SizedBox(width: 8),
                Text(count, style: const TextStyle(fontSize: 14, color: _soft)),
              ],
            ],
          ),
          desc,
        ],
        const SizedBox(height: 6),
        bar,
        const SizedBox(height: 7),
        if (done)
          FitLine.oneLine(
            tr('ach.done'),
            style: const TextStyle(fontSize: 15, color: Palette.primary),
          )
        else
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Row(
              children: [
                for (final (i, g) in gifts.indexed) ...[
                  if (i > 0) const SizedBox(width: 11),
                  gift(g),
                ],
              ],
            ),
          ),
      ],
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(11, 10, 12, 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: claimable
              ? const [Color(0xFFFFFBEA), Color(0xFFFFEDB8)]
              : const [Colors.white, Colors.white],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: claimable ? const Color(0xFFE0A93A) : const Color(0xFFE2D3B5),
          width: claimable ? 2 : 1.5,
        ),
      ),
      child: Row(
        children: [
          Opacity(
            opacity: done ? 0.6 : 1,
            child: ArtImage(IconText.resolve(def.icon), size: 48),
          ),
          const SizedBox(width: 11),
          Expanded(child: body),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- 메뉴

class MenuEntry {
  final String icon;
  final IconData? fallback;
  final String label;
  final int badge; // 0 = 없음, -1 = 점만
  final VoidCallback onTap;
  const MenuEntry(
    this.icon,
    this.label,
    this.onTap, {
    this.badge = 0,
    this.fallback,
  });
}

/// 메뉴: 업적 · 친구 · 쪽지 · 광고 제거 · 설정 (큰 타일).
Future<void> showMenuSheet(
  BuildContext context,
  Listenable listen,
  List<MenuEntry> Function() entries, {
  String? title,
  String? icon,
}) => showGameSheet(context, listen, () {
  final list = entries();
  // 7칸 이상이면 4칸씩 2줄 (D-201: 3칸씩이면 설정 하나만 아래 줄에 혼자 남았다)
  // 9칸은 3칸씩 3줄로 딱 맞게 (D-371)
  // 4칸은 2칸씩 2줄 (D-470: 3칸씩이면 하나만 아래 줄에 혼자 남는다)
  final cols = list.length == 4
      ? 2
      : list.length > 6 && list.length != 9
      ? 4
      : 3;
  return SheetFrame(
    title: title ?? tr('menu.title'),
    icon: icon ?? 'menu',
    child: GridView.count(
      crossAxisCount: cols,
      childAspectRatio: cols == 2
          ? 1.6
          : cols == 4
          ? 0.86
          : list.length == 9
          ? 1.2
          : 1,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: cols == 4 ? 8 : 10,
      children: [
        for (final e in list)
          GestureDetector(
            onTap: () {
              sfx(Sfx.tap);
              Navigator.of(context).pop();
              Analytics.instance.menuTap(e.icon);
              e.onTap();
            },
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: const Color(0xFF7A5230),
                      width: 2,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Art.icon(e.icon).available || e.fallback == null
                          ? ArtImage(Art.icon(e.icon), size: 44)
                          : Icon(
                              e.fallback,
                              size: 40,
                              color: const Color(0xFF7A5230),
                            ),
                      const SizedBox(height: 4),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: FitLine.oneLine(
                          e.label,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: cols == 4 ? 14 : 15),
                        ),
                      ),
                    ],
                  ),
                ),
                if (e.badge != 0)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: RedDot(count: e.badge > 0 ? e.badge : null),
                  ),
              ],
            ),
          ),
      ],
    ),
  );
});

// ---------------------------------------------------------------- 출석

/// 7일 출석판: 받은 날 · 오늘 · 남은 날. 빠진 날이 있어도 이어서 받는다.
/// [stampAt]: 방금 받은 도장 칸 (D-267) — 판을 연 뒤 그 칸에 도장이 쾅 찍힌다.
Future<void> showCheckInSheet(
  BuildContext context,
  GameState game, {
  int? stampAt,
}) => popDialog<void>(
  context: context,
  barrierColor: const Color(0xAA1E1A14),
  builder: (c) => ListenableBuilder(
    listenable: game,
    builder: (c, _) => _CheckInWindow(game: game, stampAt: stampAt),
  ),
);

/// 출석 선물 창: 위는 오늘 받을 선물, 아래는 일주일 선물 길과 도장판.
class _CheckInWindow extends StatelessWidget {
  const _CheckInWindow({required this.game, this.stampAt});
  final GameState game;
  final int? stampAt;

  void _claim(BuildContext context) {
    sfx(Sfx.coin);
    final last = game.checkInToday == CheckIn.days - 1;
    final r = game.claimCheckIn();
    if (r == null || rewardText(r).isEmpty) return;
    if (last) {
      RewardPopup.showBig(
        context,
        r,
        title: tr('checkIn.week'),
        sub: tr('checkIn.weekSub'),
      );
    } else {
      RewardPopup.show(context, r, title: tr('reward.checkIn'));
    }
    // 받으면 할 일이 끝났으니 창도 닫힌다 (D-323)
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final ready = game.checkInReady;
    final mint = Friends.byId('bori');
    final look = game.outfitOf('bori');
    Widget tile(int d) => _CheckInTile(game: game, day: d);
    return RichDialog(
      bandRatio: 2.7,
      band: StageBand(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            ArtImage(
              Art.friendPose(mint, 'wave', outfit: look) ??
                  Art.friend(mint, happy: true, outfit: look),
              size: 104,
            ),
            const SizedBox(width: 6),
            ArtImage(
              Art.icon(ready ? 'renew_gift_closed' : 'renew_gift_open'),
              size: 74,
            ),
          ],
        ),
      ),
      title: tr('checkIn.title').replaceAll(RegExp(r'\[\[.*?\]\]\s*'), ''),
      subtitle: tr('checkIn.note'),
      titleSize: 23,
      body: [
        const SizedBox(height: 10),
        Row(
          children: [
            for (var d = 0; d < 4; d++) ...[
              if (d > 0) const SizedBox(width: 6),
              Expanded(child: tile(d)),
            ],
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(flex: 10, child: tile(4)),
            const SizedBox(width: 6),
            Expanded(flex: 10, child: tile(5)),
            const SizedBox(width: 6),
            Expanded(flex: 21, child: tile(6)),
          ],
        ),
        const SizedBox(height: 10),
        _StampCard(game: game, stampAt: stampAt),
        const SizedBox(height: 4),
      ],
      actions: [
        SizedBox(
          height: 54,
          child: FilledButton(
            style: framedButton(
              FilledButton.styleFrom(),
              ready ? 'button_green' : 'button_white',
            ),
            onPressed: ready
                ? () => _claim(context)
                : () => Navigator.of(context).pop(),
            child: FitLine.oneLine(
              ready ? tr('checkIn.claim') : tr('checkIn.done'),
              style: TextStyle(
                fontSize: 19,
                color: ready ? Colors.white : const Color(0xFF4E3B29),
              ),
            ),
          ),
        ),
      ],
      onClose: () => Navigator.of(context).pop(),
    );
  }
}

/// 출석 도장 (D-158): 하루 별 부탁 5번 = 도장, 5개 · 7개 보상.
class _StampCard extends StatelessWidget {
  const _StampCard({required this.game, this.stampAt});
  final GameState game;
  final int? stampAt;

  @override
  Widget build(BuildContext context) {
    final n = game.stamps;
    final left = game.stampOrdersLeft;
    final due = game.stampStarsDue;
    final done = CheckIn.stampOrders - left;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1EC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE9B7A6), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: HintLabel(
                  hint: tr('hint.stamp', {
                    'o': CheckIn.stampOrders,
                    'a': CheckIn.stampBonusAt,
                    'n': CheckIn.stampBonusSpecials,
                    'gems': CheckIn.stampBonusGems,
                    'b': CheckIn.stampAlbumAt,
                  }),
                  child: FitLine.oneLine(
                    tr('stamp.name'),
                    style: const TextStyle(
                      fontSize: 17,
                      color: Color(0xFF6B3A2C),
                    ),
                  ),
                ),
              ),
              if (n < CheckIn.stampAlbumAt) ...[
                const SizedBox(width: 8),
                Flexible(
                  child: FitLine.oneLine(
                    n < CheckIn.stampBonusAt
                        ? tr('stamp.toGift', {'n': CheckIn.stampBonusAt - n})
                        : tr('stamp.toCard', {'n': CheckIn.stampAlbumAt - n}),
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFFB2452F),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < CheckIn.days; i++)
                Expanded(
                  child: Center(
                    child: _StampDot(
                      on: i < n,
                      press: i == stampAt,
                      mark: i == CheckIn.stampBonusAt - 1
                          ? 'free_gift'
                          : i == CheckIn.stampAlbumAt - 1
                          ? (Art.icon('album').available ? 'album' : 'book')
                          : null,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          // 방금 5번째 도장: 받은 보상을 한 줄로
          if (stampAt != null && stampAt! + 1 == CheckIn.stampBonusAt) ...[
            IconText(
              tr('stamp.bonus', {
                'n': CheckIn.stampBonusSpecials,
                'gems': CheckIn.stampBonusGems,
              }),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, color: Color(0xFFB2452F)),
            ),
            const SizedBox(height: 4),
          ],
          if (left <= 0)
            // 오늘 도장은 받았다: 막대 대신 한 줄
            Center(
              child: FitLine(
                tr('stamp.got'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: Color(0xFF6B5638)),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, c) => Row(
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: c.maxWidth * 0.52),
                    child: FitLine.oneLine(
                      tr('stamp.today'),
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF6B5638),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 4,
                    child: Container(
                      height: 14,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3E3D6),
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(
                          color: const Color(0xFFD9A08C),
                          width: 1.5,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(5.5),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            heightFactor: 1,
                            widthFactor: (done / CheckIn.stampOrders).clamp(
                              0,
                              1,
                            ),
                            child: const ColoredBox(color: Color(0xFFE88A78)),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$done/${CheckIn.stampOrders}',
                    style: const TextStyle(
                      fontSize: 15,
                      color: Color(0xFF6B3A2C),
                    ),
                  ),
                ],
              ),
            ),
          // 장식을 이틀 못 놓았으면 도장에 별이 같이 온다 (D-351)
          if (left > 0 ? due > 0 : game.stampStars > 0) ...[
            const SizedBox(height: 8),
            IconText(
              left > 0
                  ? tr('stamp.leftStars', {'n': left, 's': fmt(due.toDouble())})
                  : tr('stamp.gotStars', {
                      's': fmt(game.stampStars.toDouble()),
                    }),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14),
            ),
          ],
        ],
      ),
    );
  }
}

class _StampDot extends StatefulWidget {
  const _StampDot({required this.on, this.mark, this.press = false});
  final bool on;
  final String? mark;

  /// 방금 받은 도장: 판이 열린 뒤 위에서 쾅 찍힌다 (D-267).
  final bool press;

  @override
  State<_StampDot> createState() => _StampDotState();
}

class _StampDotState extends State<_StampDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: widget.press ? 0 : 1,
  );

  @override
  void initState() {
    super.initState();
    if (widget.press) {
      Future.delayed(const Duration(milliseconds: 650), () async {
        if (!mounted) return;
        await _c.forward();
        if (!mounted) return;
        sfx(Sfx.place);
        haptic(Haptic.big);
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.on;
    final mark = widget.mark;
    const ink = Color(0xFFD8584A);
    final dot = Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on ? const Color(0xFFFFE9E4) : const Color(0xFFF6F0E3),
        border: Border.all(
          color: on ? ink : const Color(0xFFD9CBB0),
          width: on ? 2.5 : 1.5,
        ),
      ),
      child: on
          ? AnimatedBuilder(
              animation: _c,
              // 크게 떠 있다가 기울며 내려와 찍힌다
              builder: (_, child) {
                final t = Curves.easeIn.transform(_c.value);
                return Opacity(
                  opacity: t.clamp(0.0, 1.0),
                  child: Transform.rotate(
                    angle: -0.35 * (1 - t),
                    child: Transform.scale(
                      scale: 1 + 1.8 * (1 - t),
                      child: child,
                    ),
                  ),
                );
              },
              child: ArtImage(
                Art.icon('stamp').available
                    ? Art.icon('stamp')
                    : Art.icon('check'),
                size: Art.icon('stamp').available ? 30 : 20,
              ),
            )
          : mark != null
          ? Opacity(opacity: 0.55, child: ArtImage(Art.icon(mark), size: 20))
          : null,
    );
    if (mark == null || !on) return dot;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        dot,
        Positioned(
          right: -6,
          top: -6,
          child: ArtImage(Art.icon(mark), size: 18),
        ),
      ],
    );
  }
}

class _CheckInTile extends StatelessWidget {
  const _CheckInTile({required this.game, required this.day});
  final GameState game;
  final int day;

  @override
  Widget build(BuildContext context) {
    final next = game.checkInToday; // 다음에 받을 칸
    // 오늘 7일째를 받아 한 바퀴를 돌았으면(next 0) 오늘은 모두 받은 것으로 보인다
    final claimed = game.checkInReady ? day < next : (next == 0 || day < next);
    final isToday = game.checkInReady && day == next;
    final r = game.checkInReward(day);
    final last = day == CheckIn.days - 1;
    // 낮은 화면: 수량을 그림 옆에 적어 칸을 낮춘다. 그래야 아래 도장 보상 줄까지 한눈에 들어온다
    final short = MediaQuery.sizeOf(context).height < 740;
    // 큰 수(1.40K)는 그림을 조금 줄여 글자가 10 아래로 작아지지 않게
    double side(String n) => short ? (n.length > 4 ? 18 : 24) : 40;
    Widget art(String id, double size) => short && claimed
        ? Stack(
            alignment: Alignment.center,
            children: [
              Opacity(opacity: 0.45, child: ArtImage(Art.icon(id), size: size)),
              ArtImage(Art.icon('check'), size: size - 2),
            ],
          )
        : ArtImage(Art.icon(id), size: size);
    Widget amount(String n) => FitLine.oneLine(
      n,
      style: TextStyle(
        fontSize: short ? 15 : 16,
        color: Color(claimed && short ? 0x804E3B29 : 0xFF4E3B29),
      ),
    );
    final arts = [
      if (r.energy > 0) ('energy', '${r.energy}'),
      if (r.coins > 0)
        ('coins_${day == 4 ? 'm' : 's'}', fmt(r.coins.toDouble())),
      if (r.gems > 0)
        (
          'dia_${last
              ? 3
              : day == 5
              ? 2
              : 1}',
          '${r.gems}',
        ),
    ];
    final tile = Stack(
      clipBehavior: Clip.none,
      children: [
        SizedBox(
          height: short ? 56 : 100,
          child: RoundFrame(
            radius: 14,
            width: isToday ? 3 : 1.5,
            line: isToday
                ? const Color(0xFFE0A100)
                : last
                ? const Color(0xFFB79AE0)
                : const Color(0xFFE2D3B5),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isToday
                      ? const [Color(0xFFFFF7D6), Color(0xFFFFDF7E)]
                      : claimed
                      ? const [Color(0xFFEFF6E9), Color(0xFFDDEBD2)]
                      : last
                      ? const [Color(0xFFF7F0FF), Color(0xFFE4D4FA)]
                      : const [Color(0xFFFFFFFF), Color(0xFFFFF6E2)],
                ),
              ),
              child: Column(
                children: [
                  // 날짜 띠
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    color: isToday
                        ? const Color(0xFFE9A92B)
                        : claimed
                        ? const Color(0xFFA9C99A)
                        : last
                        ? const Color(0xFFA98AD6)
                        : const Color(0xFFF1E4C6),
                    child: FitLine.oneLine(
                      isToday
                          ? tr('checkIn.today')
                          : tr('checkIn.day', {'n': day + 1}),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: isToday || claimed || last
                            ? Colors.white
                            : const Color(0xFF6B5638),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Opacity(
                      opacity: claimed && !short ? 0.45 : 1,
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: short ? 1 : 0,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (final (i, a) in arts.indexed) ...[
                              if (i > 0) const SizedBox(width: 8),
                              Flexible(
                                child: short
                                    ? Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          art(a.$1, side(a.$2)),
                                          const SizedBox(width: 2),
                                          Flexible(child: amount(a.$2)),
                                        ],
                                      )
                                    : Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          art(a.$1, side(a.$2)),
                                          const SizedBox(height: 2),
                                          amount(a.$2),
                                        ],
                                      ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (claimed && !short)
          Positioned.fill(
            top: 16,
            child: Center(child: ArtImage(Art.icon('check'), size: 34)),
          ),
      ],
    );
    return isToday ? Shine(child: tile) : tile;
  }
}
