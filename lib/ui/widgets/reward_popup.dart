import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../art/art.dart';
import '../../game/config.dart';
import '../../game/format.dart';
import '../../game/meta.dart' show Reward;
import '../../i18n/l10n.dart';
import '../../game/photo_cards.dart';
import '../../i18n/names.dart';
import '../cards_ui.dart';
import '../../services/audio_service.dart';
import '../garden/garden_scene.dart' show GardenBubble;
import 'confetti.dart';
import 'fit_line.dart';
import 'frame_box.dart';
import 'icon_text.dart';
import 'offer_parts.dart';
import 'round_frame.dart';
import 'sprout_scrollbar.dart';
import 'stage_band.dart';

/// 보상 받기 축하 창 (출석 · 쪽지 · 업적 · 선물 등 공용).
/// 화면을 살짝 어둡게 하고, 내 정원 앞 무대에 받은 것이 통통 튀어 나온다 (D-387).
/// 아무 데나 누르거나 2.8초 지나면 닫힌다. 창 · 시트 위에도 보인다.
/// 산 물건 하나: 그림 + 이름 (구매 결과 창에 차례로 튀어 나온다, D-229).
class Goods {
  const Goods(this.art, this.label);
  final ArtRef art;
  final String label;
}

/// 재화 보상을 그림 줄로 (D-231): 다이아 · 코인 · 에너지 · 별. [gemArt] 는 다이아 팩 그림.
List<Goods> goodsOf(Reward r, {ArtRef? gemArt}) => [
  if (r.gems > 0)
    Goods(gemArt ?? Art.icon('dia_2'), tr('goods.gems', {'n': fmtInt(r.gems)})),
  if (r.coins > 0)
    Goods(
      Art.icon('coins_l'),
      tr('goods.coins', {'n': fmt(r.coins.toDouble())}),
    ),
  if (r.energy > 0)
    Goods(
      Art.icon('energy_crate'),
      tr('goods.energy', {'n': fmtInt(r.energy)}),
    ),
  if (r.stars > 0)
    Goods(Art.icon('star_jar'), tr('goods.stars', {'n': fmtInt(r.stars)})),
];

class RewardPopup {
  static OverlayEntry? _live;

  /// 축하 창이 떠 있는지 (이야기 장면이 그 뒤에 오게, D-315).
  static bool get showing => _live?.mounted ?? false;

  static void show(
    BuildContext context,
    Reward r, {
    String? title,
    ArtRef? art,
    String? sub,
    Duration stay = const Duration(milliseconds: 2800),
  }) {
    if (r.isEmpty && art == null) return;
    _open(context, r, title: title, art: art, sub: sub, stay: stay);
  }

  /// 구매 결과 창 (D-229): 산 것을 그림으로 하나씩 보여 주고 꽃가루를 터뜨린다. 저절로 닫히지 않는다.
  /// [action] 이 있으면 '나중에' 와 [action] 두 버튼 (예: 모두 입히기) 이고, [action] 을 누르면 true.
  static Future<bool> showGoods(
    BuildContext context, {
    required List<Goods> goods,
    Reward reward = const Reward(),
    String? title,
    String? sub,
    String? action,
    String? ok,
    bool gold = false,
  }) {
    final done = Completer<bool>();
    _open(
      context,
      reward,
      title: title ?? tr('reward.bought'),
      sub: sub,
      goods: goods,
      action: action,
      ok: ok,
      gold: gold,
      done: done,
    );
    return done.future;
  }

  /// 깜짝 손님의 선물 (D-455): 받은 것과 그 손님의 인사를 한 창에. 닫히면 끝난다.
  static Future<void> showGuest(
    BuildContext context,
    Reward r, {
    required String guest,
    required String say,
    PhotoCard? card,
    String? sub,
  }) async {
    final done = Completer<bool>();
    _open(
      context,
      r,
      title: tr('guest.gift', {'name': friendName(guest)}),
      sub: sub,
      guest: guest,
      say: say,
      card: card,
      ok: tr('levelUp.ok'),
      // 카드가 있으면 누를 때까지 남는다
      stay: card == null ? const Duration(milliseconds: 4500) : null,
      done: done,
    );
    await done.future;
  }

  /// 노력해서 받은 큰 보상 (이야기 완성 · 이벤트 마지막 칸 · 출석 7일째):
  /// 산 것과 같은 축하. 꽃가루가 터지고, 누를 때까지 남는다.
  static Future<bool> showBig(
    BuildContext context,
    Reward r, {
    required String title,
    List<Goods> goods = const [],
    String? sub,
  }) {
    haptic(Haptic.big);
    final done = Completer<bool>();
    _open(
      context,
      r,
      title: title,
      sub: sub,
      goods: goods,
      ok: tr('levelUp.ok'),
      gold: true,
      party: true,
      done: done,
    );
    return done.future;
  }

  static void _open(
    BuildContext context,
    Reward r, {
    String? title,
    ArtRef? art,
    String? sub,
    Duration? stay,
    List<Goods> goods = const [],
    String? action,
    String? ok,
    bool gold = false,
    bool party = false,
    String? guest,
    String? say,
    PhotoCard? card,
    Completer<bool>? done,
  }) {
    final overlay =
        Overlay.maybeOf(context, rootOverlay: true) ??
        // 앱 맨 위 내비게이터의 context 로 부르면 그 안의 오버레이를 찾지 못한다 (D-142: 결제 · 방치 보상 창이 안 떴다)
        Navigator.maybeOf(context, rootNavigator: true)?.overlay;
    if (overlay == null) {
      done?.complete(false);
      return;
    }
    _live?.remove();
    sfx(
      party
          ? Sfx.cardShine
          : goods.isEmpty
          ? Sfx.coin
          : Sfx.levelup,
    );
    final items = <(ArtRef, String)>[
      if (r.coins > 0) (Art.coin, fmt(r.coins.toDouble())),
      if (r.energy > 0) (Art.icon('energy'), '${r.energy}'),
      if (r.stars > 0) (Art.icon('star'), fmt(r.stars.toDouble())),
      if (r.gems > 0) (Art.icon('diamond'), '${r.gems}'),
    ];
    late OverlayEntry e;
    Timer? t;
    void close([bool picked = false]) {
      t?.cancel();
      if (_live == e) _live = null;
      if (e.mounted) e.remove();
      if (done != null && !done.isCompleted) done.complete(picked);
    }

    e = OverlayEntry(
      builder: (ctx) => _RewardView(
        title: title ?? tr('reward.got'),
        art: art,
        sub: sub,
        items: items,
        goods: goods,
        action: action,
        ok: ok,
        gold: gold,
        party: party,
        guest: guest,
        say: say,
        card: card,
        onClose: close,
        onAction: () => close(true),
      ),
    );
    _live = e;
    overlay.insert(e);
    if (stay == null) return;
    // 광고 · 결제 화면에서 돌아오는 중이면 앱이 다시 보일 때부터 시간을 잰다
    // (안 그러면 보이기도 전에 저절로 닫혀 '받았다' 창을 못 본다)
    void arm() {
      // 아직 안 그려진 창도 mounted 가 아니다 (D-404: 그래서 시간을 재지 않아 저절로 안 닫혔다)
      if (_live != e) return;
      final st = WidgetsBinding.instance.lifecycleState;
      if (st == null || st == AppLifecycleState.resumed) {
        t = Timer(stay, close);
      } else {
        t = Timer(const Duration(milliseconds: 300), arm);
      }
    }

    arm();
  }
}

class _RewardView extends StatelessWidget {
  const _RewardView({
    required this.title,
    required this.items,
    required this.onClose,
    this.art,
    this.sub,
    this.goods = const [],
    this.action,
    this.onAction,
    this.ok,
    this.gold = false,
    this.party = false,
    this.guest,
    this.say,
    this.card,
  });

  /// 선물을 준 손님과 그 인사.
  final String? guest, say;

  /// 그 손님이 함께 준 사진 카드.
  final PhotoCard? card;
  final String? ok;
  final bool gold;

  /// 노력해서 받은 큰 보상: 꽃가루.
  final bool party;
  final String title;
  final ArtRef? art;
  final String? sub;
  final List<(ArtRef, String)> items;
  final List<Goods> goods;
  final String? action;
  final VoidCallback onClose;
  final VoidCallback? onAction;

  /// 무대에 서는 그림: 산 물건(셋까지) · 주인공 그림 · 받은 재화와 수량.
  Widget _hero() {
    if (guest case final g?) {
      final face = ArtImage(Art.guest(g, 'happy'), size: 130);
      return switch (card) {
        null => face,
        final c => Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            face,
            const SizedBox(width: 10),
            _Pop(delay: 160, child: PhotoCardView(card: c, width: 100)),
          ],
        ),
      };
    }
    if (goods.length == 1) return ArtImage(goods.first.art, size: 130);
    if (goods.isNotEmpty) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (i, g) in goods.take(3).indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            _Pop(delay: 120 + i * 110, child: ArtImage(g.art, size: 104)),
          ],
        ],
      );
    }
    if (art != null) return ArtImage(art!, size: 130);
    final mint = Friends.byId(Friends.starter);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        ArtImage(
          Art.friendPose(mint, 'cheer') ?? Art.friend(mint, happy: true),
          size: 112,
        ),
        const SizedBox(width: 8),
        _Pop(delay: 160, child: ArtImage(_big(items.first.$1), size: 96)),
      ],
    );
  }

  /// 재화마다 푸짐한 그림.
  static ArtRef _big(ArtRef a) => a.path == Art.coin.path
      ? Art.icon('coins_l')
      : a.path == Art.icon('energy').path
      ? Art.icon('energy_crate')
      : a.path == Art.icon('star').path
      ? Art.icon('star_jar')
      : Art.icon('dia_3');

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    // 무대에 물건이나 주인공이 서 있으면 재화는 글 아래 칸으로
    final chips = items.isNotEmpty && (goods.isNotEmpty || art != null);
    final listMax = (size.height * 0.36).clamp(190.0, 300.0);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onClose,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 460),
        curve: Curves.easeOutBack,
        builder: (_, v, child) => ColoredBox(
          color: Color.fromRGBO(30, 26, 20, 0.6 * v.clamp(0.0, 1.0)),
          child: Center(
            child: Transform.scale(
              scale: 0.7 + 0.3 * v,
              child: Opacity(opacity: v.clamp(0.0, 1.0), child: child),
            ),
          ),
        ),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            // 산 물건이 있으면 꽃가루 (창 뒤에, 글자 · 버튼을 가리지 않게)
            if (goods.isNotEmpty || party)
              const Positioned(
                top: -120,
                child: IgnorePointer(child: ConfettiBurst(width: 230)),
              ),
            Material(
              type: MaterialType.transparency,
              child: SizedBox(
                // 다른 창(RichDialog)과 같은 폭
                width: min(460, size.width - (size.width < 360 ? 24 : 40)),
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
                      AspectRatio(
                        aspectRatio: size.height < 700 ? 2.1 : 1.72,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            StageBand(
                              // 산 것 · 큰 축하는 꽃 아치, 보통 보상은 무지개 구름
                              bg: guest != null
                                  ? StageBand.here
                                  : goods.isNotEmpty || party
                                  ? 'renew_studio'
                                  : 'cloud_garden',
                              pop:
                                  goods.length == 1 ||
                                  art != null ||
                                  guest != null,
                              child: _hero(),
                            ),
                            const PaperFade(from: 0.8),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            FitLine(
                              title,
                              maxLines: 2,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 24,
                                height: 1.2,
                                color: Color(0xFF5A3B1E),
                              ),
                            ),
                            if (say case final t?) ...[
                              const SizedBox(height: 6),
                              Center(
                                child: GardenBubble(
                                  text: t,
                                  size: 15,
                                  down: true,
                                ),
                              ),
                            ],
                            if (goods.length == 1) ...[
                              const SizedBox(height: 4),
                              FitLine(
                                goods.first.label,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 19,
                                  color: Color(0xFFB0640A),
                                ),
                              ),
                            ],
                            if (sub != null) ...[
                              const SizedBox(height: 4),
                              IconText(
                                sub!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 16,
                                  color: Color(0xFF8A6A3A),
                                ),
                              ),
                            ],
                            if (goods.length > 1) ...[
                              const SizedBox(height: 10),
                              _goodsList(listMax),
                            ],
                            if (chips) ...[
                              const SizedBox(height: 10),
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final (i, e) in items.indexed)
                                    _Pop(
                                      delay: 160 + i * 110,
                                      child: _Chip(icon: e.$1, value: e.$2),
                                    ),
                                ],
                              ),
                            ],
                            if (items.isNotEmpty && !chips) ...[
                              const SizedBox(height: 10),
                              RewardTiles([
                                for (final (i, e) in items.indexed)
                                  _Pop(
                                    delay: 220 + i * 110,
                                    child: RewardTile(
                                      art: ArtImage(e.$1, size: 48),
                                      size: 48,
                                      value: '+${e.$2}',
                                    ),
                                  ),
                              ]),
                            ],
                            const SizedBox(height: 14),
                            _buttons(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 여럿이면 하나씩 통통 튀어 나오는 줄. 많으면 창 안에서 넘겨 본다 (D-229).
  Widget _goodsList(double max) {
    final long = goods.length * 54 - 6 > max;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: max),
      child: SproutScrollbar(
        builder: (sc) => SingleChildScrollView(
          controller: sc,
          padding: EdgeInsets.only(right: long ? 18 : 0),
          child: LayoutBuilder(
            builder: (_, c) => Column(
              children: [
                for (final (i, g) in goods.indexed) ...[
                  if (i > 0) const SizedBox(height: 6),
                  _Pop(
                    delay: 140 + i * 90,
                    child: _GoodsRow(g, width: c.maxWidth),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _button(String label, String frame, VoidCallback? onTap) => SizedBox(
    height: 54,
    child: FilledButton(
      style: framedButton(FilledButton.styleFrom(), frame),
      onPressed: onTap,
      child: FitLine.oneLine(label, style: const TextStyle(fontSize: 19)),
    ),
  );

  Widget _buttons() {
    if (action == null) {
      return _button(
        ok ?? tr('common.ok'),
        gold ? 'button_gold' : 'button_green',
        onClose,
      );
    }
    // 고르기: 다른 Y/N 창과 같은 모양 (왼쪽 본 버튼, 오른쪽 흰 캡슐)
    return SizedBox(
      height: 54,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _button(action!, 'button_green', onAction)),
          const SizedBox(width: 10),
          Expanded(
            child: TextButton(
              style: cancelButton(),
              onPressed: onClose,
              child: IconText(tr('shop.later')),
            ),
          ),
        ],
      ),
    );
  }
}

/// 물건과 함께 받은 재화: 작은 그림 + 수량 한 줄.
class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.value});
  final ArtRef icon;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(8, 4, 14, 4),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF3D6),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFF0D9A0), width: 1.5),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ArtImage(icon, size: 30),
        const SizedBox(width: 6),
        Text(
          '+$value',
          style: const TextStyle(fontSize: 19, color: Color(0xFFB0640A)),
        ),
      ],
    ),
  );
}

/// 차례로 통통 튀어 나오기.
class _Pop extends StatefulWidget {
  const _Pop({required this.delay, required this.child});
  final int delay;
  final Widget child;

  @override
  State<_Pop> createState() => _PopState();
}

class _PopState extends State<_Pop> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
    scale: CurvedAnimation(parent: _c, curve: Curves.elasticOut),
    child: widget.child,
  );
}

/// 산 물건 한 줄 탭: 왼쪽 작은 그림 + 오른쪽 이름 (많이 샀을 때, 창이 길어지지 않게).
class _GoodsRow extends StatelessWidget {
  const _GoodsRow(this.g, {required this.width});
  final Goods g;
  final double width;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: 48,
    padding: const EdgeInsets.fromLTRB(8, 3, 10, 3),
    decoration: BoxDecoration(
      gradient: const LinearGradient(colors: [Color(0xFFFFF3C4), Colors.white]),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFEAD9B5), width: 2),
    ),
    child: Row(
      children: [
        ArtImage(g.art, size: 40),
        const SizedBox(width: 10),
        Expanded(
          child: FitLine(
            g.label,
            maxLines: 2,
            style: const TextStyle(
              fontSize: 16,
              height: 1.1,
              color: Color(0xFF6B5638),
            ),
          ),
        ),
      ],
    ),
  );
}
