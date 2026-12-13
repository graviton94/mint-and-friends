// 큰 알림 창 (이벤트 시작 · 큰 업데이트) + 이벤트 정원 화면 (D-240 시안).
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/event_garden.dart';
import '../game/event_pass.dart';
import '../game/game_state.dart';
import '../game/photo_cards.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import 'widgets/fit_line.dart';
import 'widgets/icon_text.dart';

/// 이벤트 · 큰 업데이트 알림: 위에 큰 배너 그림, 제목 · 기간, 보상 3칸, '참여하기'.
/// 업데이트 쪽지(우편)보다 큰 소식에만 쓴다 (한 달 이벤트 시작 · 새 장 열림).
Future<void> showBigNotice(
  BuildContext context, {
  required String banner,
  required String tag,
  required String title,
  required String period,
  required List<(ArtRef, String)> rewards,
  required String cta,
  VoidCallback? onGo,
}) => showDialog<void>(
  context: context,
  barrierColor: const Color(0xAA1E1A14),
  builder: (ctx) {
    final w = MediaQuery.sizeOf(ctx).width;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: w < 360 ? 12 : 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBF0),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFF0D9A0), width: 3),
            boxShadow: const [
              BoxShadow(color: Color(0x55000000), blurRadius: 24),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  AspectRatio(
                    aspectRatio: 2,
                    child: Image.asset(banner, fit: BoxFit.cover),
                  ),
                  // 아래로 갈수록 종이색으로 번지게 (제목이 그림 위에 겹쳐도 읽히게)
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            const Color(0x00FFFBF0),
                            const Color(0x00FFFBF0),
                            const Color(0xFFFFFBF0).withValues(alpha: 0.95),
                          ],
                          stops: const [0, 0.6, 1],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    top: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD8392A),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        tag,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 6,
                    top: 6,
                    child: IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Color(0xCCFFFFFF),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.close_rounded, size: 20),
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FitLine.oneLine(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 26,
                        color: Color(0xFF5A3B1E),
                      ),
                    ),
                    const SizedBox(height: 2),
                    IconText(
                      period,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF8A6A3A),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final (i, r) in rewards.indexed) ...[
                          if (i > 0) const SizedBox(width: 8),
                          Expanded(
                            child: _RewardTile(art: r.$1, label: r.$2),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 52,
                      child: FilledButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          onGo?.call();
                        },
                        child: Text(cta, style: const TextStyle(fontSize: 20)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  },
);

class _RewardTile extends StatelessWidget {
  const _RewardTile({required this.art, required this.label});
  final ArtRef art;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFF0D9A0)),
    ),
    child: Column(
      children: [
        ArtImage(art, size: 54),
        const SizedBox(height: 4),
        SizedBox(
          height: 34,
          child: Center(
            child: FitLine(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, height: 1.15),
            ),
          ),
        ),
      ],
    ),
  );
}

/// 이달 이벤트 알림 (1일 첫 접속).
Future<void> showEventNotice(
  BuildContext context,
  EventDef def, {
  VoidCallback? onGo,
}) {
  final f = Friends.byId(def.friend);
  final look = Art.outfitArt(f, def.outfit);
  return showBigNotice(
    context,
    banner: def.banner,
    tag: tr('notice.eventTag'),
    title: tr('event.name.${def.id}'),
    period: tr('notice.period', {
      'm': def.month,
      'd': DateTime(def.year, def.month + 1, 0).day,
    }),
    rewards: [
      // 이벤트 정원이 있는 달만 (D-240)
      if (EventGardens.of(def.id) case final g?)
        (Art.areaIcon(g.area), areaName(g.area)),
      (Art.icon('garden_album'), tr('notice.rwCard')),
      (
        look.available ? look : Art.icon('outfit'),
        tr('event.outfit.${def.id}'),
      ),
    ],
    cta: tr('notice.join'),
    onGo: onGo,
  );
}

String _endDay(EventDef def) => tr('notice.endsOn', {
  'm': def.month,
  'd': DateTime(def.year, def.month + 1, 0).day,
});

/// 이벤트 끝나기 하루 전 (D-243): 정원 · 이벤트 칸 · 패스 중 아직 남은 것을 보여 준다.
Future<void> showEventLastDay(
  BuildContext context,
  GameState game,
  EventDef def, {
  VoidCallback? onGo,
}) {
  final g = EventGardens.of(def.id);
  final f = Friends.byId(def.friend);
  final look = Art.outfitArt(f, def.outfit);
  return showBigNotice(
    context,
    banner: def.banner,
    tag: tr('notice.lastTag'),
    title: tr('event.name.${def.id}'),
    period: _endDay(def),
    rewards: [
      if (g != null)
        (
          Art.areaIcon(g.area),
          tr('notice.lastGarden', {
            'n': game.eventPlaced(g.event).length,
            'max': g.decor.length,
          }),
        ),
      (
        Art.icon('event_calendar').available
            ? Art.icon('event_calendar')
            : Art.icon('party'),
        tr('notice.lastSteps', {'n': game.eventStep, 'max': EventPass.steps}),
      ),
      if (!game.eventPasses.contains(def.id))
        (look.available ? look : Art.icon('outfit'), tr('notice.lastPass'))
      else
        (Art.icon('garden_album'), tr('notice.rwCard')),
    ],
    cta: tr('notice.finish'),
    onGo: onGo,
  );
}

/// 이달 패스 알림 (D-243): 패스 칸 보상이 쌓였을 때 한 번. 정해진 사진 카드도 보여 준다.
Future<void> showEventPassPromo(
  BuildContext context,
  GameState game,
  EventDef def, {
  VoidCallback? onGo,
}) {
  final f = Friends.byId(def.friend);
  final look = Art.outfitArt(f, def.outfit);
  final gems = EventPass.premium
      .where((r) => r.kind == RewardKind.gems)
      .fold<int>(0, (a, r) => a + r.amount);
  final card = PhotoCards.eventPass(def);
  return showBigNotice(
    context,
    banner: def.banner,
    tag: tr('event.passTitle'),
    title: tr('notice.passTitle'),
    period: tr('notice.passWaiting', {
      'n': min(game.eventStep, EventPass.steps),
    }),
    rewards: [
      (look.available ? look : Art.icon('outfit'), tr('event.passOutfit')),
      (Art.icon('diamond'), '[[diamond]]$gems'),
      (
        Art.icon('garden_album'),
        tr('notice.passCard', {'g': tr('card.grade.${card.grade.name}')}),
      ),
    ],
    cta: tr('notice.passGo'),
    onGo: onGo,
  );
}

/// 정원 패스 (구독) 배너 그림. 들어오기 전에는 알림을 띄우지 않는다.
const String gardenPassBanner = 'assets/art/events/garden_pass_banner.webp';
bool get gardenPassBannerReady => ArtRef(gardenPassBanner, '').available;

/// 정원 패스 알림 (D-243): Lv8 부터, 패스가 없을 때, 14일 간격으로 3번까지.
Future<void> showGardenPassPromo(
  BuildContext context, {
  required String price,
  VoidCallback? onGo,
}) => showBigNotice(
  context,
  banner: gardenPassBanner,
  tag: tr('notice.gpTag'),
  title: tr('pass.notice.title'),
  period: price.isEmpty
      ? tr('notice.gpSub')
      : tr('notice.gpPrice', {'price': price}),
  rewards: [
    (Art.icon('ad'), tr('notice.gpNoAds')),
    (Art.icon('diamond'), tr('pass.gems', {'n': OrderQuota.passDailyGems})),
    (Art.icon('energy'), tr('pass.energy', {'n': OrderQuota.passEnergyCap})),
  ],
  cta: tr('pass.open'),
  onGo: onGo,
);
