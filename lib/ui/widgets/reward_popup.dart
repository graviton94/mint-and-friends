import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../art/art.dart';
import '../../game/format.dart';
import '../../game/meta.dart' show Reward;
import '../../i18n/l10n.dart';
import '../../services/audio_service.dart';
import 'confetti.dart';
import 'fit_line.dart';
import 'frame_box.dart';
import 'icon_text.dart';
import 'sprout_scrollbar.dart';

/// 보상 받기 축하 창 (출석 · 쪽지 · 업적 · 선물 등 공용).
/// 화면을 살짝 어둡게 하고 가운데에 금색 리본 + 보상 아이콘(빛) + 수량이 통통 튀어 나온다.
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
    bool inlineTitle = false,
    Duration stay = const Duration(milliseconds: 2800),
  }) {
    if (r.isEmpty && art == null) return;
    _open(
      context,
      r,
      title: title,
      art: art,
      sub: sub,
      inlineTitle: inlineTitle,
      stay: stay,
    );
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
    bool inlineTitle = false,
    Duration? stay,
    List<Goods> goods = const [],
    String? action,
    String? ok,
    bool gold = false,
    bool party = false,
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
        inlineTitle: inlineTitle,
        items: items,
        goods: goods,
        action: action,
        ok: ok,
        gold: gold,
        party: party,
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
      if (!e.mounted) return;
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
    required this.inlineTitle,
    this.goods = const [],
    this.action,
    this.onAction,
    this.ok,
    this.gold = false,
    this.party = false,
  });
  final String? ok;
  final bool gold;

  /// 노력해서 받은 큰 보상: 꽃가루.
  final bool party;
  final String title;
  final ArtRef? art;
  final String? sub;
  final bool inlineTitle;
  final List<(ArtRef, String)> items;
  final List<Goods> goods;
  final String? action;
  final VoidCallback onClose;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final big = items.length <= 2;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onClose,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeOutBack,
        builder: (_, v, child) => ColoredBox(
          color: Color.fromRGBO(30, 22, 12, 0.45 * v.clamp(0.0, 1.0)),
          child: Center(
            child: Transform.scale(
              scale: 0.6 + 0.4 * v,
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
              child: Container(
                key: inlineTitle ? const ValueKey('inline-reward-panel') : null,
                width: 300,
                padding: EdgeInsets.fromLTRB(18, inlineTitle ? 18 : 34, 18, 18),
                margin: const EdgeInsets.only(top: 30),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF8EA),
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: const Color(0xFF7A5230), width: 3),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x44000000),
                      blurRadius: 18,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (inlineTitle) ...[
                          IconText(
                            title,
                            key: const ValueKey('inline-reward-title'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 21,
                              color: Color(0xFF5A3A08),
                            ),
                          ),
                          const SizedBox(height: 4),
                        ],
                        if (art != null)
                          GlowHalo(size: 150, child: ArtImage(art!, size: 110)),
                        if (goods.length == 1) ...[
                          _Pop(
                            delay: 80,
                            child: GlowHalo(
                              size: 170,
                              child: ArtImage(goods.first.art, size: 130),
                            ),
                          ),
                          FitLine(
                            goods.first.label,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 20,
                              color: Color(0xFF8A4E08),
                            ),
                          ),
                          const SizedBox(height: 6),
                        ] else if (goods.length > 1) ...[
                          // 여럿이면 하나씩 통통 튀어 나오는 칸. 많으면 창 안에서 넘겨 본다
                          ConstrainedBox(
                            // 세 줄(9칸)까지는 넘기지 않고 다 보이게. 낮은 화면에서는 화면 높이에 맞춘다
                            constraints: BoxConstraints(
                              maxHeight:
                                  (MediaQuery.sizeOf(context).height * 0.45)
                                      .clamp(220.0, 344.0),
                            ),
                            // 넘겨 보기는 다른 창과 같은 새싹 손잡이 (넘칠 때만 보인다)
                            child: SproutScrollbar(
                              builder: (sc) => SingleChildScrollView(
                                controller: sc,
                                padding: EdgeInsets.only(
                                  right:
                                      goods.length > 3 &&
                                          goods.length * 54 - 6 >
                                              (MediaQuery.sizeOf(context)
                                                          .height *
                                                      0.45)
                                                  .clamp(220.0, 344.0)
                                      ? 18
                                      : 0,
                                ),
                                child: SizedBox(
                                  width: double.infinity,
                                  // 셋까지는 큰 그림 칸 한 줄, 넷부터는 작은 아이콘 + 이름 한 줄 탭을 위아래로 (D-229, 많으면 넘겨 본다)
                                  child: LayoutBuilder(
                                    builder: (_, c) => Wrap(
                                      alignment: WrapAlignment.center,
                                      spacing: 8,
                                      runSpacing: goods.length > 3 ? 6 : 8,
                                      children: [
                                        for (var i = 0; i < goods.length; i++)
                                          _Pop(
                                            delay: 140 + i * 90,
                                            child: goods.length > 3
                                                ? _GoodsRow(
                                                    goods[i],
                                                    width: c.maxWidth,
                                                  )
                                                : _GoodsTile(goods[i]),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (sub != null) ...[
                          IconText(
                            sub!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 17,
                              color: Color(0xFF4A3A22),
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              for (var i = 0; i < items.length; i++)
                                _Pop(
                                  delay: 120 + i * 110,
                                  child: _Chip(
                                    icon: items[i].$1,
                                    value: items[i].$2,
                                    big: big && art == null,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        // D-202: 작은 '눌러서 닫기' 글씨 대신 다른 창과 같은 초록 버튼
                        if (action == null)
                          SizedBox(
                            width: ok == null ? 180 : 220,
                            height: 52,
                            child: FilledButton(
                              style: framedButton(
                                FilledButton.styleFrom(),
                                gold ? 'button_gold' : 'button_green',
                              ),
                              onPressed: onClose,
                              child: FitLine(
                                ok ?? tr('common.ok'),
                                style: const TextStyle(fontSize: 18),
                              ),
                            ),
                          )
                        else
                          // 고르기: 다른 확인 창(confirmPurchase)과 같은 모양 (글자 버튼 | 초록 버튼)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              TextButton(
                                onPressed: onClose,
                                child: IconText(tr('shop.later')),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: FilledButton(
                                  style: framedButton(
                                    FilledButton.styleFrom(
                                      minimumSize: const Size(120, 48),
                                    ),
                                    'button_green',
                                  ),
                                  onPressed: onAction,
                                  child: FitLine(
                                    action!,
                                    style: const TextStyle(fontSize: 18),
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                    // 제목 리본: 다른 창과 같은 늘어나는 리본 (D-228: 고정 폭 띠라 긴 제목이 밖으로 넘쳤다)
                    if (!inlineTitle)
                      Positioned(
                        left: -30,
                        right: -30,
                        top: -66,
                        child: Center(
                          // 제목이 길면(베트남어 '이야기 완성') 리본째 줄인다
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: GameRibbon(
                              gold: true,
                              child: IconText(title),
                            ),
                          ),
                        ),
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

/// 보상 하나: 빛 + 큰 아이콘 + 수량.
class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.value, required this.big});
  final ArtRef icon;
  final String value;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final s = big ? 76.0 : 52.0;
    return Container(
      width: big ? 118 : 120,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFEAD9B5), width: 2),
      ),
      child: Column(
        children: [
          GlowHalo(
            size: s * 1.5,
            child: ArtImage(icon, size: s),
          ),
          Text(
            '+$value',
            style: TextStyle(
              fontSize: big ? 24 : 20,
              color: const Color(0xFFB0640A),
              height: 1,
            ),
          ),
        ],
      ),
    );
  }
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

/// 산 물건 칸: 은은한 빛 위에 그림 + 이름 두 줄까지.
class _GoodsTile extends StatelessWidget {
  const _GoodsTile(this.g);
  final Goods g;

  @override
  Widget build(BuildContext context) => Container(
    width: 76,
    padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
    decoration: BoxDecoration(
      gradient: const RadialGradient(
        colors: [Color(0xFFFFF3C4), Colors.white],
        radius: 0.8,
      ),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFEAD9B5), width: 2),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ArtImage(g.art, size: 60),
        const SizedBox(height: 2),
        SizedBox(
          height: 32,
          child: Center(
            child: FitLine(
              g.label,
              maxLines: 2,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.15,
                color: Color(0xFF6B5638),
              ),
            ),
          ),
        ),
      ],
    ),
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
