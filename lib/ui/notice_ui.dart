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
import '../services/analytics_service.dart';
import '../services/audio_service.dart';
import 'cards_ui.dart';
import '../services/billing_service.dart';
import 'bundle_ui.dart' show passBundle, passPerks, showBundle;
import 'widgets/deal_ui.dart' show PerkPaper;
import 'widgets/fit_line.dart';
import 'widgets/icon_text.dart';
import 'widgets/why_tap.dart';
import 'sheets.dart' show PassTotals;
import 'widgets/rich_dialog.dart';
import 'widgets/round_frame.dart';

/// 이벤트 · 큰 업데이트 알림: 위에 큰 배너 그림, 제목 · 기간, 보상 3칸, '참여하기'.
/// 업데이트 쪽지(우편)보다 큰 소식에만 쓴다 (한 달 이벤트 시작 · 새 장 열림).
Future<void> showBigNotice(
  BuildContext context, {
  required String banner,
  required String tag,
  required String title,
  required String period,
  required List<(Object, String)> rewards,
  required String cta,
  ArtRef? star,
  VoidCallback? onGo,
  Widget? bannerFallback,
  bool urgent = false,
  String track = '',
}) {
  // 측정 (D-245): 어떤 큰 알림을 봤고 · 눌렀는지
  if (track.isNotEmpty) Analytics.instance.log('notice_view', {'id': track});
  return showDialog<void>(
    context: context,
    barrierColor: const Color(0xAA1E1A14),
    builder: (ctx) {
      final w = MediaQuery.sizeOf(ctx).width;
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.symmetric(horizontal: w < 360 ? 12 : 20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: RoundFrame(
            radius: 24,
            line: const Color(0xFFF0D9A0),
            shadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 24)],
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    AspectRatio(
                      aspectRatio: 2,
                      // 배너 그림이 아직 없으면 대신 그림 (D-245: 판촉 배너 발주 중)
                      child:
                          bannerFallback != null &&
                              !ArtRef(banner, '').available
                          ? bannerFallback
                          : Image.asset(banner, fit: BoxFit.cover),
                    ),
                    // 아래로 갈수록 종이색으로 번지게 (제목이 그림 위에 겹쳐도 읽히게)
                    const PaperFade(from: 0.6),
                    // 이달의 친구가 옷을 입고 배너에 서 있다 (D-401)
                    if (star != null && star.available)
                      Positioned(
                        left: 26,
                        bottom: 2,
                        child: ArtImage(star, size: 122),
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
                      child: CloseX(onTap: () => Navigator.pop(ctx)),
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
                      // 마감 알림은 남은 시간을 빨갛게 크게 (D-245)
                      IconText(
                        period,
                        textAlign: TextAlign.center,
                        style: urgent
                            ? const TextStyle(
                                fontSize: 17,
                                color: Color(0xFFD8392A),
                              )
                            : const TextStyle(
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
                            if (track.isNotEmpty) {
                              Analytics.instance.log('notice_go', {
                                'id': track,
                              });
                            }
                            onGo?.call();
                          },
                          child: Text(
                            cta,
                            style: const TextStyle(fontSize: 20),
                          ),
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
}

class _RewardTile extends StatelessWidget {
  const _RewardTile({required this.art, required this.label});

  /// [ArtRef] 또는 사진 카드 같은 그림 위젯.
  final Object art;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(1, 8, 1, 4),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFFBEA), Color(0xFFFFEDB8)],
      ),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFE6BD62), width: 2),
    ),
    child: Column(
      children: [
        SizedBox(
          height: 56,
          child: Center(
            child: switch (art) {
              final ArtRef a => ArtImage(a, size: 54),
              final Widget w => w,
              _ => const SizedBox(),
            },
          ),
        ),
        const SizedBox(height: 4),
        SizedBox(height: 38, child: Center(child: _RewardName(label))),
      ],
    ),
  );
}

/// 보상 이름: 자르지 않는다 (D-423). 14 에서 10 까지 줄이며 한 줄 → 두 줄 → 세 줄 차례로 다 들어가는 크기를 고른다.
class _RewardName extends StatelessWidget {
  _RewardName(String label) : label = IconText.keepWords(label);
  final String label;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      const base = TextStyle(height: 1.15, color: Color(0xFF4E3B29));
      final font = DefaultTextStyle.of(context).style.merge(base);
      final scaler = MediaQuery.textScalerOf(context);
      TextPainter lay(String t, double size, int lines, [double? w]) =>
          TextPainter(
            text: TextSpan(
              text: t,
              style: font.copyWith(fontSize: size),
            ),
            textDirection: TextDirection.ltr,
            textAlign: TextAlign.center,
            textScaler: scaler,
            maxLines: lines,
          )..layout(maxWidth: lines == 1 ? double.infinity : w ?? c.maxWidth);
      // 붙임표 뒤에서는 줄을 바꿀 수 있다 (Frühlings-Kleid)
      final words = [
        for (final w in unbreakable(label)) ...w.split(RegExp('(?<=-)')),
      ];
      final widest = words.fold(
        0.0,
        (a, w) => max(a, lay(w, 10, 1).width / 10),
      );
      // 줄 길이를 고르게: 줄 수가 늘지 않는 가장 좁은 폭에서 나눈다
      Widget show(double size, int lines) {
        var room = c.maxWidth;
        if (lines > 1) {
          final height = lay(label, size, lines).height;
          for (var w = room - 2; w > widest * size; w -= 2) {
            final p = lay(label, size, lines, w);
            if (p.didExceedMaxLines || p.height > height) break;
            room = w;
          }
        }
        return SizedBox(
          width: room,
          child: Text(
            label,
            maxLines: lines,
            textAlign: TextAlign.center,
            style: base.copyWith(fontSize: size),
          ),
        );
      }

      bool fits(double size, int lines) {
        if (widest * size > c.maxWidth) return false;
        final p = lay(label, size, lines);
        return !p.didExceedMaxLines &&
            p.width <= c.maxWidth &&
            p.height <= c.maxHeight;
      }

      // 띄어쓰기 없는 이름(ピクニックの庭)은 조금 줄여서라도 한 줄에: 한 글자만 넘어가지 않게
      final oneLine = label.contains(RegExp(r'\s')) ? 12.0 : 11.0;
      for (final (lines, least) in [(1, oneLine), (2, 10.0), (3, 10.0)]) {
        for (var size = 14.0; size >= least; size -= 0.5) {
          if (fits(size, lines)) return show(size, lines);
        }
      }
      // 낱말 하나가 칸보다 길거나 글자를 아주 크게 쓰는 기기: 다 들어갈 때까지 줄인다
      var size = 10.0;
      while (size > 4 && !fits(size, 3)) {
        size -= 0.25;
      }
      return show(size, 3);
    },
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
    track: 'event:${def.id}',
    banner: def.banner,
    star: Art.eventStar(def),
    tag: tr('notice.eventTag'),
    title: tr('event.name.${def.id}'),
    period: tr('notice.period', {
      'm': def.month,
      'd': DateTime(def.year, def.month + 1, 0).day,
    }),
    rewards: [
      // 이벤트 정원이 있는 달만 (D-240)
      if (EventGardens.of(def.id) case final g? when EventGardens.ready(g))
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
  final open = EventGardens.of(def.id);
  final g = open != null && EventGardens.ready(open) ? open : null;
  final f = Friends.byId(def.friend);
  final look = Art.outfitArt(f, def.outfit);
  return showBigNotice(
    context,
    track: 'last:${def.id}',
    banner: def.banner,
    star: Art.eventStar(def),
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
  final gems = EventPass.premium
      .where((r) => r.kind == RewardKind.gems)
      .fold<int>(0, (a, r) => a + r.amount);
  final card = PhotoCards.eventPass(def);
  return showBigNotice(
    context,
    track: 'pass:${def.id}',
    banner: def.banner,
    star: Art.eventStar(def),
    tag: tr('event.passTitle'),
    title: tr('notice.passTitle'),
    period: tr('notice.passWaiting', {
      'n': min(game.eventStep, EventPass.steps),
    }),
    rewards: [
      (Art.icon('outfit'), tr('event.passOutfit')),
      (Art.icon('diamond'), '$gems'),
      (
        PhotoCardView(card: card, width: 44),
        PhotoCards.passCards(def).length > 1
            ? tr('event.passCards', {'n': PhotoCards.passCards(def).length})
            : tr('notice.passCard', {'g': tr('card.grade.${card.grade.name}')}),
      ),
    ],
    cta: tr('notice.passGo'),
    onGo: onGo,
  );
}

/// 정원 패스 (구독) 배너 그림. 들어오기 전에는 알림을 띄우지 않는다.
const String gardenPassBanner = 'assets/art/events/garden_pass_banner.webp';
bool get gardenPassBannerReady => ArtRef(gardenPassBanner, '').available;

/// 정원 패스 알림 (D-243 → D-357): Lv8 부터, 패스가 없을 때, 14일 간격으로 3번까지. 다른 상품 창과 같은 모습.
Future<void> showGardenPassPromo(
  BuildContext context,
  BillingService billing,
  GameState game,
) {
  Analytics.instance.log('notice_view', {'id': 'gpass'});
  return showBundle(context, billing, game, passBundle);
}

/// 배너가 없을 때: 상품 그림을 따뜻한 바탕 위에.
Widget _offerFallback(ArtRef art, List<Color> colors) => DecoratedBox(
  decoration: BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: colors,
    ),
  ),
  child: Align(
    alignment: const Alignment(0.55, -0.1),
    child: ArtImage(art, size: 150),
  ),
);

// ---- 정원 패스 끝 알림: 큰 알림과 같은 창, 그동안 받은 것 + 멈추는 혜택

/// 정원 패스 끝 알림 (stage 1 = n일 남음, 2 = 내일, 3 = 끝남).
Future<void> showPassEndNotice(
  BuildContext context,
  GameState game, {
  required int stage,
  required int days,
  required String price,
  VoidCallback? onKeep,
}) {
  Analytics.instance.log('notice_view', {'id': 'pass_end$stage'});
  final hasTotals = game.passAdsSkipped > 0 || game.passGemsGiven > 0;
  return showDialog<void>(
    context: context,
    barrierColor: const Color(0xAA1E1A14),
    builder: (ctx) => RichDialog(
      band: RichBand.image(
        gardenPassBanner,
        fallback: _offerFallback(Art.icon('garden_pass'), const [
          Color(0xFFE6F7D9),
          Color(0xFFFFF1B8),
        ]),
      ),
      tag: tr('pass.end.tag.$stage', {'d': days}),
      title: tr('pass.notice.$stage', {'d': days}),
      body: [
        if (hasTotals) ...[richLabel(tr('pass.total')), PassTotals(game: game)],
        richLabel(tr(stage == 3 ? 'pass.end.back' : 'pass.end.lose')),
        PerkPaper(passPerks),
      ],
      cta: price.isEmpty
          ? tr('shop.connecting')
          : tr(stage == 3 ? 'pass.end.again' : 'pass.end.keep'),
      ctaSub: price.isEmpty ? null : tr('pass.end.price', {'price': price}),
      onCta: price.isEmpty
          ? null
          : () {
              Navigator.pop(ctx);
              Analytics.instance.log('notice_go', {'id': 'pass_end$stage'});
              onKeep?.call();
            },
      later: tr('pass.notice.later'),
    ),
  );
}

/// 새해 인사 (D-466): 친구들 그림을 크게, 아래에 선물 두 가지. 받기를 눌러야 닫힌다.
Future<void> showNewYear(BuildContext context, GameState game) {
  Analytics.instance.log('notice_view', {'id': GameState.newYearKey});
  sfx(Sfx.area);
  const gift = GameState.newYearGift;
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: const Color(0xCC1E1A14),
    builder: (ctx) {
      final size = MediaQuery.sizeOf(ctx);
      final w = min(size.width - (size.width < 360 ? 24 : 40), 400.0);
      // 그림 비율 그대로, 화면이 짧으면 아래 눈밭부터 가린다
      final h = min(w * 1672 / 941, size.height * 0.92 - 176);
      Widget item(String icon, String text) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ArtImage(Art.icon(icon), size: 34),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(fontSize: 21, color: Color(0xFF4E3B29)),
          ),
        ],
      );
      return PopScope(
        canPop: false,
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.zero,
          child: SizedBox(
            width: w,
            child: RoundFrame(
              radius: 24,
              line: const Color(0xFFF0D9A0),
              shadow: const [
                BoxShadow(color: Color(0x55000000), blurRadius: 24),
              ],
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: h,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.asset(
                          'assets/art/events/newyear_2027.webp',
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                          filterQuality: FilterQuality.medium,
                        ),
                        const PaperFade(from: 0.88),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FitLine.oneLine(
                          tr('newYear.title'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 23,
                            color: Color(0xFF5A3B1E),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            item('diamond', '+${gift.gems}'),
                            const SizedBox(width: 28),
                            item('energy', '+${gift.energy}'),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 52,
                          child: FilledButton(
                            onPressed: () {
                              if (game.claimNewYear()) {
                                sfx(Sfx.unlock);
                                haptic(Haptic.big);
                              }
                              Navigator.pop(ctx);
                            },
                            child: FitLine.oneLine(
                              tr('newYear.take'),
                              style: const TextStyle(fontSize: 19),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
