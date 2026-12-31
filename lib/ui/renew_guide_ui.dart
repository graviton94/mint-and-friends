// 정원 재단장 안내 창 · 기념품 창 · 확인 창 (D-367).
// 글 목록 대신 그림 하나(민트가 황금 씨앗을 심는 정원 + 이번에 받을 기념품)와 조건 메달 셋.
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'widgets/pop_dialog.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/finale.dart';
import '../game/game_state.dart';
import '../game/trips.dart';
import '../game/tuning.dart';
import '../i18n/l10n.dart';
import '../services/audio_service.dart';
import 'field_ui.dart';
import 'next_way_ui.dart' show SoonRow;
import 'renew_ui.dart';
import 'sheets.dart' show SheetRebuilder, dotted;
import 'theme.dart';
import 'trip_ui.dart' show tripIcon;
import 'widgets/fit_line.dart';
import 'widgets/frame_box.dart';
import 'widgets/icon_text.dart';
import 'widgets/rich_dialog.dart';
import 'widgets/round_frame.dart';
import 'widgets/top_toast.dart';
import 'widgets/why_tap.dart';

const _ink = Color(0xFF4A2F1B);
const _soft = Color(0xFF8A6A3A);
const _line = Color(0xFFF0D9A0);
const _gold = Color(0xFFF2B632);
const _outline = Color(0xFF7A5230);
const _dim = Color(0xAA1E1A14);

/// 재단장 안내: 그림 → 조건 메달 셋 → 다음 회차에 좋아지는 것 → 바로 가기 → 재단장.
Future<void> showRenewGuide(
  BuildContext context,
  GameState game, {
  required VoidCallback onRenew,
}) => popDialog<void>(
  context: context,
  barrierColor: _dim,
  builder: (ctx) => SheetRebuilder(
    listen: game,
    build: () => _RenewGuide(game: game, onRenew: onRenew),
  ),
);

class _RenewGuide extends StatelessWidget {
  const _RenewGuide({required this.game, required this.onRenew});
  final GameState game;
  final VoidCallback onRenew;

  @override
  Widget build(BuildContext context) {
    final ready = game.canRenew;
    final conds = renewConds(game);
    final done = conds.where((c) => c.value >= 1).length;
    final small = MediaQuery.sizeOf(context).height < 700;
    final shorts = _shortcuts(context);
    // 새 정원이 며칠 안에 열리면 알고 고르게 (D-433)
    final wait = game.waitingArea;
    final soon = wait?.days != null && wait!.days! <= AreaCalendar.soonDays;
    return RichDialog(
      tag: tr('renew.round', {'n': game.renewCount}),
      tagColor: Palette.primary,
      bandRatio: small ? 2.1 : 1.5,
      fadeFrom: 0.82,
      band: const RenewBackdrop(),
      front: RenewStage(
        keep: game.nextKeepsake,
        onKeep: () => showKeepsakes(context, game),
      ),
      title: tr('renew.title'),
      titleSize: 25,
      subtitle: soon || game.bloomHere ? null : tr('renew.sub'),
      body: [
        if (game.bloomHere) SoonRow.bloom(left: Bloom.waters - game.bloom),
        if (soon) SoonRow(area: wait.area, days: wait.days!),
        richLabel(
          ready ? '[[check]] ${tr('renew.condAll')}' : tr('renew.condTitle'),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final c in conds)
              Expanded(
                child: _Medal(cond: c, size: small ? 56 : 66),
              ),
          ],
        ),
        richLabel(tr('renew.gainTitle')),
        RenewGains(tiles: RenewGains.next(game)),
        if (!game.fieldOpen)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: _OpenRow(tr('field.renewOpen')),
          ),
        // 첫 재단장 앞에는 갈 곳이 기념품뿐이라 줄을 두지 않는다 (그림의 액자를 누르면 열린다)
        if (game.renewCount > 1) ...[
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, s) in shorts.indexed) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(child: s),
              ],
            ],
          ),
        ],
      ],
      actions: [
        WhyTap(
          why: ready ? null : tr('why.renewCond'),
          child: _goldButton(
            '[[renew]] ${tr('renew.do')}',
            ready
                ? '[[golden_seed]] +${game.renewSeedsPreview + game.renewSavingsSeeds}'
                : tr('renew.condCount', {'k': done, 'n': conds.length}),
            ready
                ? () {
                    sfx(Sfx.tap);
                    Navigator.pop(context);
                    onRenew();
                  }
                : null,
          ),
        ),
      ],
    );
  }

  List<Widget> _shortcuts(BuildContext context) => [
    if (game.renewCount > 1 || game.seeds > 0)
      _Short(
        icon: 'golden_seed',
        label: tr('renew.seedsButton', {'n': game.seeds}),
        dot: game.seedDot,
        onTap: () => showSeedSheet(context, game),
      ),
    _Short(
      icon: 'renew_gift_closed',
      label: tr('keep.short'),
      onTap: () => showKeepsakes(context, game),
    ),
    if (game.gardens.isNotEmpty)
      _Short(
        icon: gardenAlbumIcon,
        label: tr('gardens.short'),
        onTap: () => showGardenAlbum(context, game),
      ),
    if (game.fieldOpen)
      _Short(
        icon: 'party',
        label: tr('field.short'),
        onTap: () {
          final nav = Navigator.of(context);
          nav.pop();
          nav.push(
            MaterialPageRoute<void>(builder: (_) => FieldEditor(game: game)),
          );
        },
      ),
  ];
}

/// 재단장하면 늘어나는 여행 자리. 첫 회차에는 재단장 조건인 네 번째 정원에서 이미 한 자리가 열리므로
/// 조건을 채웠을 때와 견준다.
int renewTripSlots(GameState game) => !Tuning.tripOpen
    ? 0
    : max(
        0,
        Trips.slotsFor(game.renewCount + 1) -
            Trips.slotsFor(
              game.renewCount,
              max(game.areaTop, game.renewNeedArea),
            ),
      );

/// 두 줄 금빛 버튼 (이름 + 작은 글).
Widget _goldButton(String label, String sub, VoidCallback? onTap) => SizedBox(
  height: 60,
  child: FilledButton(
    style: framedButton(
      FilledButton.styleFrom(
        backgroundColor: const Color(0xFFF2C14E),
        foregroundColor: const Color(0xFF5A3A08),
        padding: const EdgeInsets.symmetric(horizontal: 14),
      ),
      'button_gold',
    ),
    onPressed: onTap,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FitLine.oneLine(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, height: 1.1),
        ),
        FitLine.oneLine(
          sub,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, height: 1.15),
        ),
      ],
    ),
  ),
);

/// 그림 띠 바탕: 졸업 파티가 열리는 그 정원.
class RenewBackdrop extends StatelessWidget {
  const RenewBackdrop({super.key});

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      const ColoredBox(color: Color(0xFFBEC94D)),
      Image.asset(
        'assets/art/frames/renew_party_bg.webp',
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      ),
      const StageShade(),
    ],
  );
}

/// 그림 띠 앞: 민트가 황금 씨앗을 심고, 옆에는 받을 기념품이 액자에 담겨 떠 있다.
class RenewStage extends StatefulWidget {
  const RenewStage({
    super.key,
    this.keep,
    this.onKeep,
    this.hero = 'renew_hero',
  });

  /// 없으면 (다 모았거나 이번 회차에 없으면) 민트가 가운데.
  final Keepsake? keep;

  /// 액자를 누르면 (기념품 모두 보기).
  final VoidCallback? onKeep;

  /// 민트 그림 (`frames/<id>.webp`).
  final String hero;

  @override
  State<RenewStage> createState() => _RenewStageState();
}

class _RenewStageState extends State<RenewStage> with TickerProviderStateMixin {
  late final _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );
  late final _idle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _in.value = 1;
    } else if (_in.value == 0) {
      _in.forward();
      _idle.repeat();
    }
  }

  @override
  void dispose() {
    _in.dispose();
    _idle.dispose();
    super.dispose();
  }

  double _t(double a, double b, [Curve curve = Curves.easeOutCubic]) =>
      curve.transform(((_in.value - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, c) {
      final w = c.maxWidth, h = c.maxHeight;
      return ClipRect(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: Listenable.merge([_in, _idle]),
            builder: (_, _) => Stack(
              clipBehavior: Clip.none,
              children: [_mint(w, h), ..._prize(w, h)],
            ),
          ),
        ),
      );
    },
  );

  Widget _mint(double w, double h) {
    final keep = widget.keep;
    final size = min(h * 0.82, w * (keep == null ? 0.6 : 0.52));
    final p = _t(0, 0.35);
    return Positioned(
      left: w * (keep == null ? 0.5 : 0.285) - size / 2,
      bottom: -h * 0.01 - (1 - p) * 10,
      child: Opacity(
        opacity: p,
        child: ArtImage(Art.frame(widget.hero), size: size),
      ),
    );
  }

  /// 액자 (빛살 · 금테 · 기념품 그림) + 아래 이름표.
  List<Widget> _prize(double w, double h) {
    final keep = widget.keep;
    if (keep == null) return const [];
    final d = min(h * 0.5, w * 0.33);
    // 오른쪽 위 닫기 버튼을 비켜 선다
    final cx = w * 0.705, cy = h * 0.42;
    final pop = _t(0.25, 0.8, Curves.elasticOut);
    final show = _t(0.25, 0.4);
    final bob = sin(_idle.value * 2 * pi) * 2.5;
    final glow = d * 1.9;
    final name = _t(0.6, 0.85, Curves.easeOutBack);
    // 이름표: 대개 액자보다 조금 넓게, 긴 이름만 더 넓어진다
    final cap = w * 0.57;
    return [
      // 액자 뒤에 번지는 빛
      Positioned(
        left: cx - glow / 2,
        top: cy - glow / 2,
        width: glow,
        height: glow,
        child: Opacity(
          opacity: show,
          child: const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                stops: [0.5, 1],
                colors: [Color(0xE6FFFDEB), Color(0x00FFFDEB)],
              ),
            ),
          ),
        ),
      ),
      Positioned(
        left: cx - d / 2,
        top: cy - d / 2 + bob,
        child: Opacity(
          opacity: show,
          child: Transform.scale(
            scale: 0.5 + 0.5 * pop,
            child: _kept(
              0,
              (keep, d),
              () => _tap(
                RepaintBoundary(
                  child: KeepsakeMedal(keep: keep, size: d),
                ),
              ),
            ),
          ),
        ),
      ),
      Positioned(
        left: min(cx - cap / 2, w - cap - 6),
        width: cap,
        top: cy + d / 2 - 11,
        child: Opacity(
          opacity: name.clamp(0.0, 1.0),
          child: Transform.scale(
            scale: 0.8 + 0.2 * name,
            child: _kept(1, (
              keep,
              L10n.instance.lang,
            ), () => Center(child: _tap(_nameTag(keep)))),
          ),
        ),
      ),
    ];
  }

  /// 움직이는 동안 글 · 그림은 새로 만들지 않고 자리만 옮긴다 (D-403).
  final _keep = <int, (Object, Widget)>{};
  Widget _kept(int id, Object sig, Widget Function() make) {
    final hit = _keep[id];
    if (hit != null && hit.$1 == sig) return hit.$2;
    final w = make();
    _keep[id] = (sig, w);
    return w;
  }

  Widget _tap(Widget child) => widget.onKeep == null
      ? child
      : GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            sfx(Sfx.open);
            widget.onKeep!();
          },
          child: child,
        );

  Widget _nameTag(Keepsake k) => Container(
    padding: const EdgeInsets.fromLTRB(11, 3, 11, 4),
    decoration: BoxDecoration(
      color: const Color(0xFFFFFBF0),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: _outline, width: 2),
      boxShadow: const [
        BoxShadow(color: Color(0x40000000), offset: Offset(0, 2)),
      ],
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FitLine.oneLine(
          tr('keep.gotTitle', {'n': k.done}),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, height: 1.15, color: _soft),
        ),
        FitLine.oneLine(
          tr(k.nameKey),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15.5, height: 1.2, color: _ink),
        ),
      ],
    ),
  );
}

/// 기념품 동그란 액자. [got] 이 false 면 아직 못 받은 것 (흐리게).
class KeepsakeMedal extends StatelessWidget {
  const KeepsakeMedal({
    super.key,
    required this.keep,
    required this.size,
    this.got = true,
  });
  final Keepsake keep;
  final double size;
  final bool got;

  @override
  Widget build(BuildContext context) {
    final line = size * 0.055 + 1;
    final bg = keep.kind == KeepsakeKind.background;
    final inner = size - line * 2;
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: _outline,
          boxShadow: [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 6,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(1.5),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: got ? _gold : const Color(0xFFE6D6AE),
            ),
            child: Padding(
              padding: EdgeInsets.all(line - 1.5),
              child: ClipOval(
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: RadialGradient(
                      colors: [Color(0xFFFFFEF6), Color(0xFFFFEFC0)],
                    ),
                  ),
                  child: Center(
                    child: Opacity(
                      opacity: got ? 1 : 0.5,
                      child: bg
                          ? keepsakeImage(keep, inner)
                          : keepsakeImage(keep, inner * 0.9),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 조건 메달: 그림을 두른 고리가 채운 만큼 금빛으로 찬다. 누르면 무엇을 하면 되는지 한 줄.
class _Medal extends StatelessWidget {
  const _Medal({required this.cond, required this.size});
  final RenewCond cond;
  final double size;

  @override
  Widget build(BuildContext context) {
    final done = cond.value >= 1;
    return Semantics(
      button: true,
      label: cond.hint,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          sfx(Sfx.tap);
          TopToast.show(context, cond.hint);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
                dimension: size,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _RingPainter(
                          cond.value.clamp(0.0, 1.0).toDouble(),
                        ),
                      ),
                    ),
                    Center(child: ArtImage(cond.art, size: size * 0.56)),
                    if (done)
                      Positioned(
                        right: -size * 0.07,
                        bottom: -size * 0.05,
                        child: ArtImage(Art.icon('check'), size: size * 0.42),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              FitLine.oneLine(
                cond.count,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  height: 1.15,
                  color: done ? const Color(0xFF3E8E4E) : _ink,
                ),
              ),
              FitLine(
                cond.label,
                maxLines: 2,
                minScale: 0.85,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.15,
                  color: _soft,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.value);
  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2;
    final band = size.width * 0.105;
    canvas.drawCircle(c, r, Paint()..color = _outline);
    canvas.drawCircle(c, r - 2, Paint()..color = const Color(0xFFF1E2BC));
    if (value > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r - 2 - band / 2),
        -pi / 2,
        2 * pi * value,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = band
          ..color = value >= 1 ? const Color(0xFF6FBF4B) : _gold,
      );
    }
    canvas.drawCircle(c, r - 2 - band, Paint()..color = _outline);
    canvas.drawCircle(
      c,
      r - 3.5 - band,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFFFFEF6), Color(0xFFFFF0C8)],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value;
}

/// 새로 열리는 것 한 줄 (금빛 띠).
class _OpenRow extends StatelessWidget {
  const _OpenRow(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFFFFF3C9), Color(0xFFFFE59A)],
      ),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFEBC25A), width: 1.5),
    ),
    child: FitLine(
      text,
      maxLines: 2,
      iconScale: 1.6,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 15, color: Color(0xFF7A4A08)),
    ),
  );
}

/// 바로 가기 한 칸 (그림 + 이름).
class _Short extends StatelessWidget {
  const _Short({
    required this.icon,
    required this.label,
    required this.onTap,
    this.dot = false,
  });
  final String icon, label;
  final VoidCallback onTap;
  final bool dot;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        sfx(Sfx.open);
        onTap();
      },
      child: dotted(
        dot,
        Container(
          height: 72,
          padding: const EdgeInsets.fromLTRB(4, 5, 4, 3),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF4D6),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFD9B36A), width: 1.5),
            boxShadow: const [
              BoxShadow(color: Color(0xFFD9B36A), offset: Offset(0, 2.5)),
            ],
          ),
          child: Column(
            children: [
              ArtImage(Art.icon(icon), size: 32),
              Expanded(
                child: Center(
                  child: FitLine(
                    label,
                    maxLines: 2,
                    minScale: 0.85,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.1,
                      color: _ink,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------- 기념품 창

/// 회차 기념품 모두 보기: 받은 것은 또렷하게, 다음 것은 금빛으로. 누르면 어디에 쓰는지 한 줄.
Future<void> showKeepsakes(BuildContext context, GameState game) =>
    popDialog<void>(
      context: context,
      barrierColor: _dim,
      builder: (ctx) {
        final next = game.nextKeepsake;
        final small = MediaQuery.sizeOf(ctx).height < 700;
        return RichDialog(
          bandRatio: small ? 2.4 : 1.9,
          fadeFrom: 0.82,
          band: const RenewBackdrop(),
          front: RenewStage(keep: next, hero: 'renew_grad'),
          title: tr('keep.title'),
          titleSize: 25,
          subtitle: next == null ? tr('keep.allDone') : null,
          body: [
            const SizedBox(height: 10),
            _KeepGrid(game: game),
          ],
          actions: const [],
        );
      },
    );

class _KeepGrid extends StatelessWidget {
  const _KeepGrid({required this.game});
  final GameState game;

  @override
  Widget build(BuildContext context) {
    // 셋씩: 여러 나라 말에서 이름이 두 줄 안에 들어간다
    const perRow = 3;
    final all = Renewal.keepsakes, next = game.nextKeepsake;
    return LayoutBuilder(
      builder: (_, c) {
        final w = c.maxWidth / perRow;
        return Column(
          children: [
            for (var i = 0; i < all.length; i += perRow)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final k in all.skip(i).take(perRow))
                      SizedBox(
                        width: w,
                        child: _cell(context, k, w, k == next),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _cell(BuildContext context, Keepsake k, double w, bool next) {
    final got = game.hasKeepsake(k);
    final d = min(70.0, w - 16);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        sfx(Sfx.tap);
        TopToast.show(context, keepsakeUse(k));
      },
      child: Column(
        children: [
          SizedBox.square(
            dimension: d,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                if (next)
                  Positioned.fill(
                    left: -d * 0.3,
                    right: -d * 0.3,
                    top: -d * 0.3,
                    bottom: -d * 0.3,
                    child: ArtImage(Art.frame('rays'), size: d * 1.6),
                  ),
                KeepsakeMedal(keep: k, size: d, got: got || next),
                // 몇 번째 재단장인지 (아이템의 단계 숫자와 같은 모양)
                Positioned(
                  left: -4,
                  top: -4,
                  child: Container(
                    width: 23,
                    height: 23,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: got ? Palette.primary : const Color(0xFFB98A4E),
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: Text(
                      '${k.done}',
                      textScaler: TextScaler.noScaling,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.1,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                if (got)
                  Positioned(
                    right: -4,
                    bottom: -3,
                    child: ArtImage(Art.icon('check'), size: 24),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 3),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: FitLine(
              tr(k.nameKey),
              maxLines: 2,
              minScale: 0.85,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.12,
                color: got || next ? _ink : _soft,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 기념품을 어디에 쓰는지 한 줄.
String keepsakeUse(Keepsake k) => tr(switch (k.kind) {
  KeepsakeKind.outfit => 'keep.descOutfit',
  KeepsakeKind.souvenir => 'keep.descSouvenir',
  KeepsakeKind.landmark => 'keep.descLandmark',
  KeepsakeKind.background => 'keep.descBg',
});

// ---------------------------------------------------------------- 확인 창

/// 재단장 확인: 받을 씨앗 크게 → 졸업 선물 → 처음부터 · 그대로 나란히.
/// 광고를 보면 씨앗 1.5배. 결과: null(취소) · false(그냥) · true(광고).
/// '처음부터 · 그대로' 는 첫 재단장에만 펼쳐 둔다 (D-265).
Future<bool?> showRenewConfirm(
  BuildContext context,
  GameState game, {
  required bool adFree,
}) {
  final save = game.renewSavingsSeeds;
  final n = game.renewSeedsWith(ad: false);
  final adN = game.renewSeedsWith(ad: true);
  var open = game.renewCount == 1;
  return popDialog<bool>(
    context: context,
    barrierColor: _dim,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final small = MediaQuery.sizeOf(ctx).height < 700;
        return RichDialog(
          // 첫 재단장은 아래에 펼쳐 둔 것이 한눈에 들어오게 그림을 낮춘다
          bandRatio: small ? 2.4 : (open ? 2.15 : 1.75),
          fadeFrom: 0.82,
          band: const RenewBackdrop(),
          front: RenewStage(keep: Renewal.keepsakeAt(game.renewCount)),
          title: tr('renew.ask'),
          titleSize: 24,
          body: [
            const SizedBox(height: 6),
            Center(child: _SeedPlate(n)),
            // 남은 코인 씨앗 (D-277)
            if (save > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: IconText(
                  tr('renew.savings', {'n': save}),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, color: _soft),
                ),
              ),
            richLabel(tr('renew.giftTitle')),
            RichTiles(perRow: 4, [
              RichTile(
                art: Art.icon('album'),
                value: '+1',
                label: tr('party.card'),
              ),
              RichTile(
                art: Art.icon('diamond'),
                value:
                    '+${Renewal.giftGems + (game.renewCount == 1 ? Renewal.firstGiftGems : 0)}',
                label: tr('party.gems'),
              ),
              RichTile(
                art: Art.icon('energy'),
                value: '+${Renewal.giftEnergy}',
                label: tr('party.energy'),
              ),
              RichTile(
                art: Art.icon('boost'),
                value: '+1',
                label: tr('party.boostShort', {
                  'n': Renewal.giftBoost.inMinutes,
                }),
              ),
            ]),
            // 여행 간 친구는 모두 돌아온다 (다녀온 만큼 에너지를 들고, D-404)
            if (game.tripsOut.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: IconText(
                  tr('trip.renewBack', {
                    'n': game.tripsOut.length,
                    'e': game.tripRenewEnergyTotal,
                  }).replaceAll('[[stamp]]', '[[$tripIcon]]'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: _soft),
                ),
              ),
            const SizedBox(height: 10),
            if (open)
              const _Swap()
            else
              _FoldRow(onTap: () => setState(() => open = true)),
          ],
          actions: [
            DialogAdButton(
              label: tr('reward.times', {'n': '1.5'}),
              sub: '[[golden_seed]] +$adN',
              adFree: adFree,
              onTap: () => Navigator.pop(ctx, true),
            ),
            DialogPlainButton(
              label: '${tr('renew.do')}  [[golden_seed]] +$n',
              onTap: () => Navigator.pop(ctx, false),
            ),
          ],
        );
      },
    ),
  );
}

/// 마지막 확인 (D-404): 받는 것을 크게, 새로 시작하는 것은 한 줄로 (잃는 것만 보이면 망설이게만 한다).
/// [seeds] 는 앞 창에서 약속한 씨앗 수 (없으면 지금 셈). 재단장하면 true.
Future<bool> showRenewSure(
  BuildContext context,
  GameState game, {
  required bool ad,
  required bool adFree,
  int? seeds,
}) async {
  final got = seeds ?? game.renewSeedsWith(ad: ad);
  return await popDialog<bool>(
        context: context,
        barrierColor: _dim,
        builder: (ctx) => GameDialog(
          bg: 'renew_meadow',
          stage: ArtImage(Art.frame('renew_hero'), size: 140),
          title: IconText(tr('renew.sureTitle'), textAlign: TextAlign.center),
          stackActions: true,
          onClose: () => Navigator.pop(ctx, false),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 6),
              Center(child: _SeedPlate(got)),
              const SizedBox(height: 10),
              RenewGains(tiles: RenewGains.sure(game, got)),
              const SizedBox(height: 12),
              IconText(
                tr('renew.sureNote'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: _soft),
              ),
            ],
          ),
          actions: [
            if (ad)
              DialogAdButton(
                label: tr('renew.do'),
                adFree: adFree,
                onTap: () => Navigator.pop(ctx, true),
              )
            else
              FilledButton(
                style: framedButton(
                  FilledButton.styleFrom(
                    minimumSize: const Size(double.infinity, 50),
                    foregroundColor: const Color(0xFF5A3A08),
                  ),
                  'button_gold',
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: IconText(
                  tr('renew.do'),
                  style: const TextStyle(fontSize: 17),
                ),
              ),
            DialogPlainButton(
              label: tr('way.stay'),
              onTap: () => Navigator.pop(ctx, false),
            ),
          ],
        ),
      ) ??
      false;
}

/// 받을 황금 씨앗 (금빛 판).
class _SeedPlate extends StatelessWidget {
  const _SeedPlate(this.n);
  final int n;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 4, 20, 5),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFF3C4), Color(0xFFFFD968)],
      ),
      borderRadius: BorderRadius.circular(26),
      border: Border.all(color: const Color(0xFFC98B1C), width: 2.5),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ArtImage(Art.icon('golden_seed'), size: 40),
        const SizedBox(width: 6),
        Flexible(
          child: FitLine.oneLine(
            '${tr('renew.seeds')} +$n',
            style: const TextStyle(
              fontSize: 24,
              height: 1.15,
              color: Color(0xFF6A3E06),
            ),
          ),
        ),
      ],
    ),
  );
}

/// 접어 둔 한 줄: 두 번째 재단장부터.
class _FoldRow extends StatelessWidget {
  const _FoldRow({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () {
      sfx(Sfx.tap);
      onTap();
    },
    child: Container(
      padding: const EdgeInsets.fromLTRB(14, 9, 12, 9),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _line, width: 1.5),
      ),
      child: Row(
        children: [
          Expanded(
            child: FitLine(
              tr('renew.foldTitle'),
              maxLines: 2,
              style: const TextStyle(fontSize: 14, color: _ink),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            tr('renew.foldShow'),
            style: const TextStyle(fontSize: 14, color: Color(0xFF3E8E4E)),
          ),
        ],
      ),
    ),
  );
}

/// 처음부터 다시 시작하는 것 · 그대로 남는 것을 나란히.
class _Swap extends StatelessWidget {
  const _Swap();

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: _side(
          tr('renew.resetTitle'),
          tr('renew.resetShort'),
          [
            Art.item(Chain.flower, 3),
            Art.icon('star'),
            Art.icon('coin'),
            Art.icon('basket'),
            Art.icon('upgrade'),
            Art.icon('decorate'),
            Art.areaIcon(Garden.areaAt(0)),
          ],
          const Color(0xFFE58E6E),
          const Color(0xFFFFF4EE),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: _side(
          tr('renew.keepTitle'),
          tr('renew.keepShort'),
          [
            Art.icon(gardenAlbumIcon),
            Art.icon('friends'),
            Art.icon('book'),
            Art.icon('diamond'),
            Art.icon('outfit'),
            Art.landmark(0, 4),
            Art.icon('storage'),
          ],
          const Color(0xFF74B455),
          const Color(0xFFF3FAEC),
        ),
      ),
    ],
  );

  Widget _side(
    String title,
    String rows,
    List<ArtRef> art,
    Color head,
    Color paper,
  ) => RoundFrame(
    radius: 14,
    width: 2,
    line: head,
    color: paper,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ColoredBox(
          color: head,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 3, 6, 4),
            child: FitLine.oneLine(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, color: Colors.white),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(7, 3, 5, 3),
          child: Column(
            children: [
              for (final (i, t) in rows.split('\n').indexed)
                SizedBox(
                  height: 24.5,
                  child: Row(
                    children: [
                      ArtImage(art[i % art.length], size: 21),
                      const SizedBox(width: 6),
                      Expanded(
                        child: FitLine.oneLine(
                          t,
                          style: const TextStyle(fontSize: 13.5, color: _ink),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
