import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/format.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../services/audio_service.dart';
import '../i18n/names.dart';
import 'widgets/fit_line.dart';
import 'widgets/frame_box.dart';
import 'widgets/icon_text.dart';
import 'widgets/stage_band.dart';

/// 부탁 창에서 나갈 때 할 일.
enum OrderDo { deliver, make }

/// 부탁 창 (D-477): 친구가 말풍선으로 아이템을 부탁하고, 아래 두 카드에 바꾸면 될 아이템과 별이 보인다.
/// 카드를 누르면 창이 열린 채로 그 자리에서 바뀐다.
class OrderDialog extends StatefulWidget {
  const OrderDialog({
    super.key,
    required this.game,
    required this.order,
    required this.adFree,
    required this.recipe,
    required this.watchAd,
  });
  final GameState game;
  final Order order;
  final bool adFree;

  /// 처음 만드는 아이템의 만드는 순서.
  final Widget Function(Order o) recipe;

  /// 광고를 보고 나면 true.
  final Future<bool> Function(AdKind kind) watchAd;

  @override
  State<OrderDialog> createState() => _OrderDialogState();
}

class _OrderDialogState extends State<OrderDialog>
    with TickerProviderStateMixin {
  late Order o = widget.order, was = widget.order;
  bool busy = false, up = true;
  GameState get game => widget.game;

  /// 바뀌는 순간: 아이템이 톡 바뀌고 별이 퍼지고 친구가 폴짝.
  late final _pop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
    value: 1,
  );
  late final _idle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pop.dispose();
    _idle.dispose();
    super.dispose();
  }

  /// 다음에 나올 아이템 그림을 미리 풀어 둔다 (누른 뒤에 카드가 비어 보이지 않게).
  void _warm() {
    for (var d = -2; d <= 2; d++) {
      final l = o.level + d;
      if (l < 1 || l > Chains.maxLevel(o.chain)) continue;
      final art = Art.item(o.chain, l);
      if (art.available) precacheImage(AssetImage(art.path), context);
    }
    final happy = Art.friend(
      Friends.byId(o.friendId),
      outfit: game.outfitOf(o.friendId),
      happy: true,
    );
    if (happy.available) precacheImage(AssetImage(happy.path), context);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _warm();
  }

  int get _at => game.orders.indexWhere((x) => x.id == o.id);

  Future<void> _swap(bool easy) async {
    if (busy) return;
    busy = true;
    final free = easy ? game.freeEasyLeft : game.freeRerollsLeft;
    final ok =
        free > 0 || await widget.watchAd(easy ? AdKind.easy : AdKind.refresh);
    busy = false;
    if (!ok || !mounted) return;
    final i = _at;
    final n = i < 0 ? null : game.refreshOrder(i, easy: easy);
    if (n == null) {
      if (mounted) Navigator.pop(context);
      return;
    }
    sfx(Sfx.open);
    setState(() {
      was = o;
      o = n;
      up = !easy;
    });
    _pop.forward(from: 0);
    _warm();
  }

  @override
  Widget build(BuildContext context) {
    final i = _at;
    final ready = i >= 0 && game.canDeliver(i);
    final learn = o.level > (game.highest[o.chain] ?? 1);
    final stars = game.orderGivesStars(o);
    return GameDialog(
      bg: StageBand.here,
      title: IconText(
        tr('order.wants', {'name': friendName(o.friendId)}),
        textAlign: TextAlign.center,
      ),
      stage: _stage(),
      stageFloor: false,
      onClose: () => Navigator.pop(context),
      stackActions: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${itemName(Chains.item(o.chain, o.level))} Lv${o.level}',
            maxLines: 1,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, color: Color(0xFF8A6E4E)),
          ),
          const SizedBox(height: 8),
          if (learn && !ready) ...[
            widget.recipe(o),
            const SizedBox(height: 10),
          ],
          ScaleTransition(
            scale: _pop.drive(
              TweenSequence([
                TweenSequenceItem(
                  tween: Tween(begin: 1, end: 1.18),
                  weight: 30,
                ),
                TweenSequenceItem(
                  tween: Tween(begin: 1.18, end: 1),
                  weight: 70,
                ),
              ]),
            ),
            child: IconText(
              [
                if (stars) '[[star]]${game.orderShownStars(o)}',
                '[[coin]]${fmt(game.orderCoins(o))}',
                '[[xp]]+${Leveling.xpForOrder(game.relLevel(o.chain, o.level))}',
              ].join('   '),
              style: const TextStyle(fontSize: 19, color: Color(0xFF5A4630)),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _card(easy: true, stars: stars)),
              const SizedBox(width: 10),
              Expanded(child: _card(easy: false, stars: stars)),
            ],
          ),
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context, (
            ready ? OrderDo.deliver : OrderDo.make,
            o,
          )),
          child: FitLine.oneLine(
            tr(ready ? 'order.deliverShort' : 'order.make'),
            style: const TextStyle(fontSize: 20),
          ),
        ),
      ],
    );
  }

  /// 친구 + 말풍선 속 아이템.
  Widget _stage() => AnimatedBuilder(
    animation: Listenable.merge([_pop, _idle]),
    builder: (_, _) {
      final k = _pop.value, sway = Curves.easeInOut.transform(_idle.value);
      final hop = k < 1 ? sin(min(1, k * 1.6) * pi) * 16 : 0.0;
      final item = k < 0.22
          ? 1 - k / 0.22
          : Curves.elasticOut.transform((k - 0.22) / 0.78);
      return SizedBox(
        width: 216,
        height: 122,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // 친구 발밑 그림자: 뛰면 작아진다
            Positioned(
              left: 20 + hop * 0.5,
              bottom: -3,
              width: 78 - hop,
              height: 13,
              child: const DecoratedBox(
                decoration: ShapeDecoration(
                  shape: OvalBorder(),
                  color: Color(0x2E3A2A10),
                ),
              ),
            ),
            Positioned(
              left: 0,
              bottom: hop,
              // 그림은 모두 왼쪽을 본다: 오른쪽의 아이템을 바라보게
              child: ArtImage(
                Art.friend(
                  Friends.byId(o.friendId),
                  outfit: game.outfitOf(o.friendId),
                  happy: k < 1,
                ),
                size: 116,
                flipX: true,
              ),
            ),
            Positioned(
              right: 0,
              top: 12 + 3 * sway,
              child: CustomPaint(
                painter: const _WantBubble(),
                child: SizedBox(
                  width: 104,
                  height: 92,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: Center(
                      child: Transform.scale(
                        scale: max(0, item),
                        child: ArtImage(
                          Art.item(
                            (k < 0.22 ? was : o).chain,
                            (k < 0.22 ? was : o).level,
                          ),
                          size: 70,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (k > 0.2 && k < 1)
              Positioned(
                right: -8,
                top: 2,
                width: 120,
                height: 116,
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _StarPop((k - 0.2) / 0.8, up ? 9 : 5),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );

  Widget _card({required bool easy, required bool stars}) {
    final to = game.shiftedOrder(o, easy: easy);
    final free = easy ? game.freeEasyLeft : game.freeRerollsLeft;
    final ads = game.adsLeft(easy ? AdKind.easy : AdKind.refresh);
    final on = to != null && (free > 0 || ads > 0);
    return _SwapCard(
      label: tr(easy ? 'order.changeEasy' : 'order.changeMore'),
      colors: easy
          ? const [Color(0xFFF3FBE2), Color(0xFFCFEBA6)]
          : const [Color(0xFFFFF6D6), Color(0xFFFFD877)],
      lip: Color(easy ? 0xFF8DBB55 : 0xFFD9A02C),
      onTap: on ? () => _swap(easy) : null,
      id: ValueKey((to?.chain, to?.level, o.level)),
      free: on && free > 0 ? tr('order.freeLeft', {'n': free}) : null,
      ad: on && free <= 0 && !widget.adFree,
      body: to == null
          ? Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ArtImage(Art.item(o.chain, o.level), size: 40),
                const SizedBox(width: 6),
                Flexible(
                  child: FitLine.oneLine(
                    tr(easy ? 'order.changeMin' : 'order.changeMax'),
                    style: const TextStyle(
                      fontSize: 16,
                      color: Color(0xFF4A3A22),
                    ),
                  ),
                ),
              ],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ArtImage(Art.item(to.chain, to.level), size: 44),
                const SizedBox(width: 6),
                Flexible(
                  child: FitLine.oneLine(
                    stars
                        ? '[[star]]${game.orderShownStars(to)}'
                        : '[[coin]]${fmt(game.orderCoins(to))}',
                    style: const TextStyle(
                      fontSize: 20,
                      color: Color(0xFF4A3A22),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

/// 바꿀 부탁 한 장: 이름 + 될 아이템 + 별. 누르면 아래 턱만큼 눌린다. 못 누르면 같은 모양에 색만 없다.
class _SwapCard extends StatefulWidget {
  const _SwapCard({
    required this.label,
    required this.colors,
    required this.lip,
    required this.body,
    required this.id,
    this.onTap,
    this.free,
    this.ad = false,
  });
  final String label;
  final List<Color> colors;
  final Color lip;
  final Widget body;

  /// 내용이 바뀌면 달라진다 (톡 바뀌는 움직임).
  final Key id;
  final VoidCallback? onTap;
  final String? free;
  final bool ad;

  @override
  State<_SwapCard> createState() => _SwapCardState();
}

class _SwapCardState extends State<_SwapCard> {
  bool down = false;
  static const _noColor = ColorFilter.matrix(<double>[
    0.25, 0.45, 0.12, 0, 26, //
    0.25, 0.45, 0.12, 0, 26, //
    0.25, 0.45, 0.12, 0, 26, //
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null;
    Widget card = TweenAnimationBuilder<double>(
      tween: Tween(end: down ? 1 : 0),
      duration: const Duration(milliseconds: 70),
      builder: (_, k, child) => CustomPaint(
        painter: _KeyPainter(widget.colors, widget.lip, k * 4),
        child: Transform.translate(offset: Offset(0, k * 4), child: child),
      ),
      child: Container(
        height: 102,
        padding: const EdgeInsets.fromLTRB(10.5, 11.5, 10.5, 14.5),
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: FitLine.oneLine(
                  widget.label,
                  style: const TextStyle(
                    fontSize: 18,
                    color: Color(0xFF4A3A22),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 46,
              child: Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  switchInCurve: Curves.easeOutBack,
                  transitionBuilder: (c, a) =>
                      ScaleTransition(scale: a, child: c),
                  layoutBuilder: (now, _) => now ?? const SizedBox(),
                  child: KeyedSubtree(key: widget.id, child: widget.body),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (!on) {
      card = ColorFiltered(colorFilter: _noColor, child: card);
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: on ? (_) => setState(() => down = true) : null,
      onTapCancel: on ? () => setState(() => down = false) : null,
      onTapUp: on ? (_) => setState(() => down = false) : null,
      onTap: widget.onTap,
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.passthrough,
        children: [
          card,
          if (widget.free != null)
            Positioned(
              right: 8,
              top: -10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF8A3D),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: Text(
                  widget.free!,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.1,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          if (widget.ad)
            Positioned(
              right: 4,
              top: -12,
              child: ArtImage(Art.icon('ad'), size: 28),
            ),
        ],
      ),
    );
  }
}

/// 도톰한 단추: 아래 턱 위에 얹힌 면이 누른 만큼([press]) 내려간다.
class _KeyPainter extends CustomPainter {
  const _KeyPainter(this.colors, this.lip, this.press);
  final List<Color> colors;
  final Color lip;
  final double press;

  @override
  void paint(Canvas canvas, Size s) {
    final box = RRect.fromRectAndRadius(
      (Offset.zero & s).deflate(1.25),
      const Radius.circular(18.75),
    );
    canvas.drawRRect(box, Paint()..color = lip);
    final face = Rect.fromLTRB(
      1.25,
      1.25 + press,
      s.width - 1.25,
      s.height - 6.5 + press,
    );
    canvas
      ..save()
      ..clipRRect(box)
      ..drawRRect(
        RRect.fromRectAndRadius(face, const Radius.circular(18)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: colors,
          ).createShader(face),
      )
      ..restore()
      ..drawRRect(
        box,
        Paint()
          ..color = const Color(0xFF5A3A1E)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
  }

  @override
  bool shouldRepaint(_KeyPainter o) => o.press != press || o.lip != lip;
}

/// 말풍선: 꼬리는 왼쪽 친구에게.
class _WantBubble extends CustomPainter {
  const _WantBubble();

  @override
  void paint(Canvas canvas, Size s) {
    final body = Path()
      ..addRRect(
        RRect.fromLTRBR(10, 0, s.width, s.height, const Radius.circular(30)),
      );
    final y = s.height * 0.56;
    final tail = Path()
      ..moveTo(14, y - 11)
      ..quadraticBezierTo(6, y + 2, -4, y + 7)
      ..quadraticBezierTo(8, y + 12, 16, y + 10)
      ..close();
    final p = Path.combine(PathOperation.union, body, tail);
    canvas.drawPath(
      p.shift(const Offset(0, 3)),
      Paint()..color = const Color(0x2E3A2A10),
    );
    canvas.drawPath(p, Paint()..color = const Color(0xFFFFFDF5));
    canvas.drawPath(
      p,
      Paint()
        ..color = const Color(0xFF7A5230)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_WantBubble o) => false;
}

/// 바뀌는 순간 둘레로 퍼지는 작은 별.
class _StarPop extends CustomPainter {
  const _StarPop(this.k, this.n);
  final double k;
  final int n;

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final out = Curves.easeOutCubic.transform(k);
    final paint = Paint()
      ..color = const Color(0xFFFFC933).withValues(alpha: 1 - k * k);
    for (var i = 0; i < n; i++) {
      final a = i * 2 * pi / n - pi / 2;
      final at = c + Offset(cos(a), sin(a)) * (26 + 44 * out);
      final r = (i.isEven ? 8.0 : 5.5) * (1 - 0.5 * k);
      final p = Path();
      for (var j = 0; j < 10; j++) {
        final q = a + k * 2 + j * pi / 5, d = j.isEven ? r : r * 0.48;
        final v = at + Offset(cos(q), sin(q)) * d;
        j == 0 ? p.moveTo(v.dx, v.dy) : p.lineTo(v.dx, v.dy);
      }
      canvas.drawPath(p..close(), paint);
    }
  }

  @override
  bool shouldRepaint(_StarPop o) => o.k != k;
}
