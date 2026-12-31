// 정원을 완성한 뒤 갈 길 고르기 (D-403): 정원 재단장 또는 다음 정원. 같은 크기의 카드 둘을 나란히.
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'widgets/pop_dialog.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/format.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../services/audio_service.dart';
import '../i18n/names.dart' show areaName;
import 'decor_ui.dart' show GardenShot;
import 'renew_ui.dart' show renewConds;
import 'stage_fx_ui.dart' show GardenPreview;
import 'widgets/fit_line.dart';
import 'widgets/frame_box.dart';
import 'widgets/icon_text.dart';
import 'widgets/prose_text.dart';
import 'widgets/rich_dialog.dart';
import 'widgets/round_frame.dart' show StageShade;

const _ink = Color(0xFF4A2F1B);
const _soft = Color(0xFF7A5A33);

enum NextWay { renew, path }

/// 닫으면 null: 이 정원에 더 머문다.
Future<NextWay?> showNextWay(BuildContext context, GameState game) {
  sfx(Sfx.open);
  return popDialog<NextWay>(
    context: context,
    barrierColor: const Color(0xAA1E1A14),
    builder: (_) => NextWayDialog(game: game),
  );
}

/// 열린 정원을 모두 가꿨다 (D-430): 여기까지라고 알리고 재단장으로 이끈다. 재단장 쪽으로 가면 true.
Future<bool> showRoadEnd(BuildContext context, GameState game) async {
  sfx(Sfx.open);
  final can = game.canRenew, fin = game.endingSeen;
  final conds = renewConds(game);
  return await popDialog<bool>(
        context: context,
        barrierColor: const Color(0xAA1E1A14),
        builder: (ctx) => RichDialog(
          bandRatio: MediaQuery.sizeOf(context).height < 700 ? 2.1 : 1.5,
          fadeFrom: 0.8,
          band: LayoutBuilder(
            builder: (_, c) => Stack(
              fit: StackFit.expand,
              children: [
                GardenShot(
                  game: game,
                  area: game.currentArea,
                  width: c.maxWidth,
                  height: c.maxHeight,
                  zoom: 1.05,
                  landmark: true,
                ),
                const StageShade(),
              ],
            ),
          ),
          title: tr(fin ? 'way.finTitle' : 'way.endTitle'),
          titleSize: 24,
          subtitle: tr(fin ? 'way.finSub' : 'way.endSub'),
          body: [
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE8D3A0), width: 2),
              ),
              child: Row(
                children: [
                  ArtImage(Art.frame('renew_hero'), size: 76),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FitLine.oneLine(
                          tr('renew.title'),
                          style: const TextStyle(fontSize: 18, color: _ink),
                        ),
                        const SizedBox(height: 4),
                        ProseText(
                          tr('way.renew').replaceAll('\n', ' '),
                          style: const TextStyle(
                            fontSize: 15,
                            height: 1.25,
                            color: _soft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          cta: tr(can ? 'way.renewGo' : 'renew.condTitle'),
          ctaFrame: 'button_gold',
          ctaSub: can
              ? '[[golden_seed]] +${game.renewSeedsPreview + game.renewSavingsSeeds}'
              : tr('renew.condCount', {
                  'k': conds.where((c) => c.value >= 1).length,
                  'n': conds.length,
                }),
          onCta: () => Navigator.pop(ctx, true),
          later: tr('way.stay'),
        ),
      ) ??
      false;
}

enum WaitPick { renew, event }

/// 새 정원을 기다리는 창 (D-433): 다 꾸민 다음 정원을 미리 보여 주고, 나무 팻말에 남은 날. 닫으면 null.
Future<WaitPick?> showWaiting(BuildContext context, GameState game) {
  sfx(Sfx.open);
  return popDialog<WaitPick>(
    context: context,
    barrierColor: const Color(0xAA1E1A14),
    builder: (_) => WaitDialog(game: game),
  );
}

/// '3일 뒤' · '내일' · (날을 모르면) '곧'.
String waitDays(int? days) => days == null
    ? tr('way.waitSoon')
    : days == 1
    ? tr('way.waitTomorrow')
    : tr('way.waitDays', {'n': days});

class WaitDialog extends StatelessWidget {
  const WaitDialog({super.key, required this.game});
  final GameState game;

  @override
  Widget build(BuildContext context) {
    final wait = game.waitingArea;
    final next = wait?.area ?? Garden.areaAt(game.currentArea);
    final days = wait?.days;
    final now = game.now;
    final ev = game.eventGardenActive;
    final can = game.canRenew;
    final conds = renewConds(game);
    return RichDialog(
      bandRatio: MediaQuery.sizeOf(context).height < 700 ? 1.5 : 1.12,
      fadeFrom: 0.9,
      band: LayoutBuilder(
        builder: (_, c) =>
            GardenPreview(area: next, w: c.maxWidth, h: c.maxHeight),
      ),
      front: LayoutBuilder(
        builder: (_, c) {
          final w = c.maxWidth * .62;
          return Align(
            alignment: const Alignment(0, .98),
            child: SizedBox(
              width: w,
              height: w * 189 / 450,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    'assets/art/frames/title_plaque.webp',
                    fit: BoxFit.fill,
                    filterQuality: FilterQuality.medium,
                  ),
                  Align(
                    alignment: const Alignment(0, -.10),
                    child: SizedBox(
                      width: w * .60,
                      child: FitLine.oneLine(
                        waitDays(days),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: w * .152,
                          height: 1,
                          color: const Color(0xFF5A3A1E),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
      title: tr('way.waitTitle', {'name': areaName(next)}),
      titleSize: 26,
      body: [
        const SizedBox(height: 3),
        if (days != null)
          FitLine.oneLine(
            fmtDay(DateTime(now.year, now.month, now.day + days)),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, color: _soft),
          ),
        const SizedBox(height: 14),
        if (ev != null) ...[
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.pop(context, WaitPick.event),
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF1CF),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  ArtImage(Art.areaIcon(Garden.areaAt(ev.view)), size: 50),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FitLine.oneLine(
                          areaName(Garden.areaAt(ev.view)),
                          style: const TextStyle(fontSize: 17, color: _ink),
                        ),
                        const SizedBox(height: 2),
                        FitLine(
                          tr('way.waitEvent'),
                          maxLines: 2,
                          style: const TextStyle(
                            fontSize: 13.5,
                            height: 1.2,
                            color: _soft,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  ArtImage(Art.icon('chevron'), size: 20),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
      ],
      cta: tr(can ? 'way.renewGo' : 'renew.condTitle'),
      ctaFrame: 'button_gold',
      ctaSub: can
          ? '[[golden_seed]] +${game.renewSeedsPreview + game.renewSavingsSeeds}'
          : tr('renew.condCount', {
              'k': conds.where((c) => c.value >= 1).length,
              'n': conds.length,
            }),
      onCta: () => Navigator.pop(context, WaitPick.renew),
      later: tr('way.stay'),
    );
  }
}

/// 곧 열리는 새 정원 한 줄 (재단장 창, [AreaCalendar.soonDays] 일 안).
class SoonRow extends StatelessWidget {
  SoonRow({super.key, required AreaDef area, required int days})
    : art = Art.areaIcon(area),
      text = days == 1
          ? tr('way.soonTomorrow', {'name': areaName(area)})
          : tr('way.soonDays', {'name': areaName(area), 'n': days});

  /// 모두의 꽃을 피우는 중 (D-436): 물이 몇 번 남았는지.
  SoonRow.bloom({super.key, required int left})
    : art = Art.icon('event_sprout'),
      text = tr('bloom.left', {'n': left});
  final ArtRef art;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(10, 3, 12, 3),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFFFFF3C9), Color(0xFFFFE59A)],
      ),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFEBC25A), width: 1.5),
    ),
    child: Row(
      children: [
        ArtImage(art, size: 32),
        const SizedBox(width: 9),
        Expanded(
          child: FitLine(
            text,
            maxLines: 2,
            style: const TextStyle(
              fontSize: 15.5,
              height: 1.15,
              color: Color(0xFF7A4A08),
            ),
          ),
        ),
      ],
    ),
  );
}

class NextWayDialog extends StatelessWidget {
  const NextWayDialog({super.key, required this.game});
  final GameState game;

  @override
  Widget build(BuildContext context) {
    final next = Garden.areaAt(game.nextArea ?? game.currentArea);
    final cost = game.pathStars, can = game.canBuildPath;
    final best = game.renewRecommended;
    return RichDialog(
      bandRatio: MediaQuery.sizeOf(context).height < 700 ? 2.4 : 1.7,
      fadeFrom: 0.8,
      band: LayoutBuilder(
        builder: (_, c) => Stack(
          fit: StackFit.expand,
          children: [
            GardenShot(
              game: game,
              area: game.currentArea,
              width: c.maxWidth,
              height: c.maxHeight,
              zoom: 1.05,
              landmark: true,
            ),
            const StageShade(),
          ],
        ),
      ),
      title: tr('way.title'),
      titleSize: 24,
      subtitle: tr('way.sub'),
      body: [
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _Way(
                art: Art.frame('renew_hero'),
                tag: best ? tr('way.best') : null,
                title: tr('renew.title'),
                lines: [
                  '[[golden_seed]] +${game.renewSeedsPreview + game.renewSavingsSeeds}',
                  tr('way.renew'),
                ],
                frame: 'button_gold',
                ink: const Color(0xFF5A3A08),
                label: tr('way.renewGo'),
                onTap: () => _pick(context, NextWay.renew),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Way(
                art: Art.areaIcon(next),
                tag: best ? null : tr('way.best'),
                title: areaName(next),
                lines: [
                  can
                      ? '[[star]] ${fmt(cost.toDouble())}'
                      : '[[star]] ${fmt(game.stars.toDouble())}/${fmt(cost.toDouble())}',
                  tr('way.path'),
                ],
                frame: 'button_green',
                ink: Colors.white,
                label: tr('path.ok'),
                onTap: can ? () => _pick(context, NextWay.path) : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
      ],
      actions: [
        DialogPlainButton(
          label: tr('way.stay'),
          onTap: () {
            sfx(Sfx.tap);
            Navigator.pop(context);
          },
        ),
      ],
    );
  }

  void _pick(BuildContext context, NextWay v) {
    sfx(Sfx.tap);
    Navigator.pop(context, v);
  }
}

class _Way extends StatelessWidget {
  const _Way({
    required this.art,
    required this.title,
    required this.lines,
    required this.label,
    required this.frame,
    required this.ink,
    required this.onTap,
    this.tag,
  });
  final ArtRef art;
  final String title, label, frame;
  final List<String> lines;
  final Color ink;
  final String? tag;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final best = tag != null;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(10, 16, 10, 10),
          decoration: BoxDecoration(
            color: best ? const Color(0xFFFFF6D8) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: best ? const Color(0xFFE9A92B) : const Color(0xFFE8D3A0),
              width: best ? 2.5 : 2,
            ),
          ),
          child: Column(
            children: [
              ArtImage(
                art,
                size: min(92, MediaQuery.sizeOf(context).width * 0.24),
              ),
              const SizedBox(height: 6),
              // 두 카드의 줄이 나란히 맞게 칸 높이를 정해 둔다
              SizedBox(
                height: 24,
                child: Center(
                  child: FitLine.oneLine(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 18, color: _ink),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                height: 26,
                child: Center(
                  child: FitLine.oneLine(
                    lines[0],
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 18, color: _ink),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              SizedBox(
                height: 56,
                child: Center(
                  child: IconText(
                    lines[1],
                    maxLines: 3,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.25,
                      color: _soft,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 48,
                width: double.infinity,
                child: FilledButton(
                  style: framedButton(
                    FilledButton.styleFrom(
                      foregroundColor: ink,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    frame,
                  ),
                  onPressed: onTap,
                  child: FitLine.oneLine(
                    label,
                    style: TextStyle(fontSize: 17, color: ink),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (tag != null)
          Positioned(
            top: -10,
            left: 0,
            right: 0,
            child: Center(child: TagRibbon(tag!, size: 12)),
          ),
      ],
    );
  }
}

/// 별이 랜드마크 값만큼 모였다: 세우면 true.
Future<bool> askBuildLandmark(
  BuildContext context,
  GameState game,
  int area,
) async {
  sfx(Sfx.open);
  return await popDialog<bool>(
        context: context,
        barrierColor: const Color(0xAA1E1A14),
        builder: (ctx) => RichDialog(
          bandRatio: MediaQuery.sizeOf(context).height < 700 ? 1.7 : 1.2,
          fadeFrom: 0.8,
          band: LayoutBuilder(
            builder: (_, c) => Stack(
              fit: StackFit.expand,
              children: [
                GardenShot(
                  game: game,
                  area: area,
                  width: c.maxWidth,
                  height: c.maxHeight,
                  // 앞줄 장식은 랜드마크가 설 자리라 뺀다
                  hide: {
                    for (final (i, d) in Garden.areaAt(area).decor.indexed)
                      if (d.y > 0.6) i,
                  },
                ),
                const StageShade(),
              ],
            ),
          ),
          front: LayoutBuilder(
            builder: (_, c) => Align(
              alignment: const Alignment(0, 0.72),
              child: ArtImage(
                Art.landmark(area, 1),
                size: min(c.maxHeight * 0.72, c.maxWidth * 0.62),
              ),
            ),
          ),
          title: tr('landmark.${Landmarks.idOf(area)}'),
          titleSize: 27,
          subtitle: tr('landmark.placeSub'),
          body: const [SizedBox(height: 10)],
          cta: tr('landmark.build'),
          ctaSub: '[[star]] ${fmt(game.landmarkBuildStars(area).toDouble())}',
          onCta: () => Navigator.pop(ctx, true),
          later: tr('notifyAsk.later'),
        ),
      ) ??
      false;
}
