import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:material_ui/material_ui.dart';

import '../../art/art.dart';
import '../../game/config.dart';
import 'skins.dart';
import '../../game/format.dart';
import '../../game/game_state.dart';
import '../../i18n/l10n.dart';
import '../../services/audio_service.dart';
import '../theme.dart';
import '../widgets/top_toast.dart';
import '../widgets/frame_box.dart';
import '../widgets/icon_text.dart' show Breath;
import '../widgets/item_halo.dart';

/// 머지 보드.
///
/// 레이어 (아래 → 위), 각각 RepaintBoundary 로 분리:
///  L0 칸     : 바닥 타일, 잠긴 칸(자물쇠), 합칠 수 있는 칸 강조.
///  L1 아이템 : 아이템, 비눗방울, 선택 테두리, 부탁 표시.
///  L2 이펙트 : 합치기 반짝임.
///  L3 드래그 : 손가락을 따라오는 아이템. 보드 밖(부탁 카드, 정보 줄, 버튼) 위로도 보여야 하므로
///             화면 최상단 Overlay 에 그린다 (OverlayPortal).
///
/// 입력: 드래그 = 이동/합치기/교환, 탭 = 선택(판매·정보), 잠긴 칸 탭 = 칸 열기, 비눗방울 탭 = 꺼내기.
class BoardView extends StatefulWidget {
  /// 미리보기: 자동 진행 표시 방식 ('fill' · 'bar').
  static void debugAutoFx(String style) => _BoardViewState.autoFxStyle = style;

  /// 가끔 아이템 하나가 흔들 · 띠용 · 폴짝 (D-206). 테스트 · 촬영에서 끈다.
  static bool idleFidget = true;

  const BoardView({
    super.key,
    required this.game,
    required this.selected,
    required this.onSelect,
    required this.onLockedTap,
    this.floating,
    required this.onBubbleTap,
  });

  final GameState game;
  final int? selected;
  final void Function(int? cell) onSelect;
  final void Function(int cell) onLockedTap;

  /// 판 위에 띄우는 정보 카드 (선택한 아이템 등). 선택 칸이 아래쪽이면 위에, 위쪽이면 아래에 뜬다.
  final Widget? floating;
  final void Function(int cell) onBubbleTap;

  @override
  State<BoardView> createState() => _BoardViewState();
}

class _Burst {
  final int cell;
  final int key;
  final int level; // 0 = 행운 바구니
  final bool label; // 행운 글자를 띄울지 (연달아 나오면 첫 번째만)
  final int jump; // 행운 단계 (2 = 대박)

  /// 반짝 연출 (D-159): 1 선물 등장 · 2 무지개 등장 · 3 선물 열림 · 4 무지개 2단계
  final int special;
  final Reward? reward;

  /// 새 단계를 처음 만들었다 (D-190): 빛줄기 + 'NEW!' 글자.
  final bool discovery;

  /// 최고 단계 둘을 합쳤다 (D-361): 그 아이템과 번 코인.
  final Item? top;
  final double coins;
  _Burst(
    this.cell,
    this.key,
    this.level, {
    this.label = true,
    this.jump = 1,
    this.special = 0,
    this.reward,
    this.discovery = false,
    this.top,
    this.coins = 0,
  });
}

class _BoardViewState extends State<BoardView> {
  /// 자동 진행 표시 방식 (미리보기에서 바꿔 본다): 'fill' 칸 배경 차오름, 'bar' 칸 아래 막대.
  static String autoFxStyle = 'fill';

  List<Widget> _autoFx(
    double cell,
    Widget Function(int, Widget, {Key? key}) at,
  ) {
    final out = <Widget>[];
    final pair = game.autoMergeInterval == null ? null : game.nextAutoMergePair;
    if (pair != null) {
      for (final c in [pair.$1, pair.$2]) {
        out.add(
          at(
            c,
            key: ValueKey('m$c'),
            _AutoFill(
              frac: game.autoMergeFrac,
              size: cell,
              color: _skin?.merge ?? const Color(0xFF7CCB4E),
              skin: _skin,
              bar: autoFxStyle == 'bar',
            ),
          ),
        );
      }
    }
    final sc = game.nextAutoSpawnCell;
    if (sc != null) {
      out.add(
        at(
          sc,
          key: ValueKey('s$sc'),
          _AutoFill(
            frac: game.autoSpawnFrac,
            size: cell,
            color: _skin?.spawn ?? const Color(0xFFF2B33D),
            skin: _skin,
            bar: autoFxStyle == 'bar',
            basket: Chains.basketIcon[game.basket],
          ),
        ),
      );
    }
    return out; // IgnorePointer 는 _AutoFill 안에서 (Positioned 는 Stack 바로 아래여야 한다)
  }

  final _dragPortal = OverlayPortalController();
  double _cellSize = 0;
  int? _dragFrom;
  Offset _dragPos = Offset.zero;
  Offset _grabOffset = Offset.zero;
  final List<_Burst> _bursts = [];
  int _burstKey = 0;
  StreamSubscription<GameEvent>? _sub;

  GameState get game => widget.game;

  // 행운 글자는 1.5초에 한 번만 (빠르게 누르거나 자동 놓기가 겹치면 글자가 여러 개 떠 보였다, D-087)
  DateTime _lastLuckyLabel = DateTime(2000);
  bool _luckyLabelOk() {
    final now = DateTime.now();
    if (now.difference(_lastLuckyLabel).inMilliseconds < 1500) return false;
    _lastLuckyLabel = now;
    return true;
  }

  // 살아 있는 판 (D-206): 1.4~3.2초마다 아이템 하나가 살짝 움직인다 (한 번에 하나만)
  final Random _fidgetRnd = Random();
  Timer? _fidgetTimer;
  int? _fidgetId;
  int _fidgetSeq = 0;
  int _fidgetKind = 0;

  void _scheduleFidget() {
    _fidgetTimer = Timer(
      Duration(milliseconds: 1400 + _fidgetRnd.nextInt(1800)),
      () {
        if (!mounted) return;
        if (BoardView.idleFidget && _dragFrom == null) {
          final ids = [
            for (var i = 0; i < GameConfig.cellCount; i++)
              if (game.board[i] case final it?
                  when !it.isBubble && i != widget.selected)
                it.id,
          ];
          if (ids.isNotEmpty) {
            setState(() {
              _fidgetId = ids[_fidgetRnd.nextInt(ids.length)];
              _fidgetSeq++;
              _fidgetKind = _fidgetRnd.nextInt(3);
            });
          }
        }
        _scheduleFidget();
      },
    );
  }

  /// 0.1초 박자 (D-403): 저절로 합치기 · 놓기가 차오르는 동안만 판을 다시 살핀다.
  /// 바뀐 칸 말고는 지난 위젯을 그대로 쓴다.
  void _onBeat() {
    if (!mounted || !TickerMode.valuesOf(context).enabled) return;
    if (game.autoMergeInterval != null && game.nextAutoMergePair != null ||
        game.nextAutoSpawnCell != null) {
      setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
      onHide: () {
        _pointers.clear();
        if (_dragFrom != null) _drop(null);
      },
    );
    _scheduleFidget();
    game.beat.addListener(_onBeat);
    _sub = game.events.listen((e) {
      final b = switch (e) {
        MergedEvent() => _Burst(e.cell, _burstKey++, e.level),
        LuckySpawnEvent(:final jump, :final byBoost) => _Burst(
          e.cell,
          _burstKey++,
          0,
          // 대박 · 부스트 덕은 늘 글자 (보통 행운 글자는 1.5초에 한 번)
          label: jump >= 2 || byBoost || _luckyLabelOk(),
          jump: jump,
        ),
        SpecialFoundEvent() => _Burst(e.cell, _burstKey++, 0, special: e.kind),
        SpecialMergeEvent(:final rainbow) => _Burst(
          e.cell,
          _burstKey++,
          0,
          special: rainbow ? 4 : 3,
          reward: e.reward,
        ),
        MaxMergeEvent(:final cell, :final item, :final payout) => _Burst(
          cell,
          _burstKey++,
          item.level,
          top: item,
          coins: payout,
        ),
        DiscoveryEvent(:final cell) when cell >= 0 => _Burst(
          cell,
          _burstKey++,
          e.level,
          discovery: true,
        ),
        _ => null,
      };
      if (b != null) {
        setState(() => _bursts.add(b));
        Future.delayed(
          Duration(
            milliseconds:
                b.special != 0 || b.jump >= 2 || b.discovery || b.top != null
                ? 1800
                : 750,
          ),
          () {
            if (mounted) setState(() => _bursts.remove(b));
          },
        );
      }
    });
  }

  @override
  void dispose() {
    _fidgetTimer?.cancel();
    game.beat.removeListener(_onBeat);
    _sub?.cancel();
    _life.dispose();
    if (_dragFrom != null) game.holdCell = null;
    super.dispose();
  }

  // 끌기 안전망 (D-214): 끌기 제스처가 끝 · 취소 신호 없이 사라지면(위젯이 다시 만들어지거나 앱이 뒤로 가는 등)
  // 아이템이 들린 채 떠 있고 자동 합치기도 멈췄다. 손가락 신호를 직접 세어 모든 손가락이 떨어졌는데도
  // 끌기가 남아 있으면 놓아 준다.
  final Set<int> _pointers = {};
  late final AppLifecycleListener _life;

  void _pointerDown(PointerDownEvent e) {
    // 새 손가락이 닿았는데 이전 끌기가 남아 있으면(손가락이 하나도 없던 상태) 남은 끌기를 정리
    if (_pointers.isEmpty && _dragFrom != null) _drop(null);
    _pointers.add(e.pointer);
  }

  void _pointerUp(PointerEvent e, {required bool cancel}) {
    _pointers.remove(e.pointer);
    if (_pointers.isNotEmpty || _dragFrom == null) return;
    final at = cancel ? null : cellAt0(_dragPos);
    // 보통은 같은 신호에서 onPanEnd 가 먼저 처리한다. 다음 프레임에도 남아 있을 때만 놓는다
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _pointers.isEmpty && _dragFrom != null) _drop(at);
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  /// 판 좌표 → 칸 (build 밖에서 쓰는 cellAt).
  int? cellAt0(Offset p) => _cellAtFn?.call(p);
  int? Function(Offset)? _cellAtFn;

  /// 최상단 Overlay 에 그리는 드래그 중인 아이템.
  Widget _dragOverlay(BuildContext overlayContext) {
    final from = _dragFrom;
    final it = from == null ? null : game.board[from];
    final board = context.findRenderObject() as RenderBox?;
    final overlayBox =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (it == null || board == null || overlayBox == null || !board.attached) {
      return const SizedBox.shrink();
    }
    final global = board.localToGlobal(_dragPos - _grabOffset);
    final local = overlayBox.globalToLocal(global);
    final cell = _cellSize;
    // 합치면 처음 보는 단계 (D-191): 머리 위에 '?' 그림자 + 발견 보상. 짝 위에 오면 커지고 금빛
    final bonus = game.nextDiscoveryBonus(it);
    var onPartner = false;
    if (bonus != null) {
      const pad = 5.0;
      final col = ((_dragPos.dx - pad) / cell).floor();
      final row = ((_dragPos.dy - pad) / cell).floor();
      if (col >= 0 &&
          row >= 0 &&
          col < GameConfig.cols &&
          row < GameConfig.rows) {
        final i = row * GameConfig.cols + col;
        final t = game.board[i];
        onPartner =
            i != from &&
            t != null &&
            !t.isBubble &&
            t.chain == it.chain &&
            t.level == it.level &&
            game.isCellOpen(i);
      }
    }
    return Positioned.fill(
      child: IgnorePointer(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: local.dx,
              top: local.dy,
              width: cell,
              height: cell,
              child: Transform.scale(
                scale: 1.15,
                child: ItemTile(item: it, size: cell, lifted: true),
              ),
            ),
            if (bonus != null)
              Positioned(
                left: local.dx - cell * 0.6,
                top: local.dy - cell * 0.98,
                width: cell * 2.2,
                height: cell * 0.8,
                child: Center(
                  child: AnimatedScale(
                    scale: onPartner ? 1.15 : 1,
                    duration: const Duration(milliseconds: 140),
                    child: NextMystery(
                      item: it,
                      bonus: bonus,
                      size: cell * 0.5,
                      hot: onPartner,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return OverlayPortal(
      controller: _dragPortal,
      overlayChildBuilder: _dragOverlay,
      child: _board(context),
    );
  }

  Widget _board(BuildContext context) {
    return AspectRatio(
      aspectRatio: GameConfig.cols / GameConfig.rows,
      child: LayoutBuilder(
        builder: (context, c) {
          final pad = _skin == null ? 5.0 : SkinBoard.pad;
          final cell = (c.maxWidth - pad * 2) / GameConfig.cols;
          _cellSize = cell;
          Offset origin(int i) => Offset(
            pad + (i % GameConfig.cols) * cell,
            pad + (i ~/ GameConfig.cols) * cell,
          );
          int? cellAt(Offset p) {
            final col = ((p.dx - pad) / cell).floor();
            final row = ((p.dy - pad) / cell).floor();
            if (col < 0 ||
                row < 0 ||
                col >= GameConfig.cols ||
                row >= GameConfig.rows)
              return null;
            return row * GameConfig.cols + col;
          }

          Positioned at(int i, Widget child, {Key? key}) {
            final o = origin(i);
            return Positioned(
              key: key,
              left: o.dx,
              top: o.dy,
              width: cell,
              height: cell,
              child: child,
            );
          }

          final dragItem = _dragFrom == null ? null : game.board[_dragFrom!];
          final hover = _dragFrom == null ? null : cellAt(_dragPos);

          _cellAtFn = cellAt;
          return Listener(
            onPointerDown: _pointerDown,
            onPointerUp: (e) => _pointerUp(e, cancel: false),
            onPointerCancel: (e) => _pointerUp(e, cancel: true),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              // 손가락이 처음 닿은 칸을 집는다 (D-323). 기본값은 조금 움직인 뒤의 위치라
              // 빠르게 끌면 옆 칸을 집거나 아무것도 안 집혔다
              dragStartBehavior: DragStartBehavior.down,
              onTapUp: (d) => _onTap(cellAt(d.localPosition)),
              onPanStart: (d) {
                final i = cellAt(d.localPosition);
                if (i == null || !game.canTake(i)) return;
                final it = game.board[i];
                if (it == null || it.isBubble) return;
                // 끌기 시작하면 정보 카드는 닫는다 (카드는 아이템을 '눌렀을' 때만)
                widget.onSelect(null);
                game.holdCell = i;
                setState(() {
                  _dragFrom = i;
                  _dragPortal.show();
                  _dragPos = d.localPosition;
                  _grabOffset = d.localPosition - origin(i);
                });
              },
              onPanUpdate: (d) {
                if (_dragFrom != null)
                  setState(() => _dragPos = d.localPosition);
              },
              onPanEnd: (_) => _drop(cellAt(_dragPos)),
              onPanCancel: () => _drop(null),
              child: Container(
                decoration: _skin != null
                    ? SkinBoard(_skin!)
                    : BoxDecoration(
                        color: Palette.board,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x22000000),
                            blurRadius: 10,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // L0 칸
                    Positioned.fill(
                      child: RepaintBoundary(
                        child: Stack(
                          children: [
                            for (var i = 0; i < GameConfig.cellCount; i++)
                              at(i, _cellCached(i, dragItem, hover, cell)),
                          ],
                        ),
                      ),
                    ),
                    // 보드 장식: 칸 배경 뒤가 아니라 테 위, 아이템보다 아래 (D-446)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: _skin == null
                            ? const SizedBox()
                            : SkinOrn(skin: _skin!),
                      ),
                    ),
                    // L0.5 자동 합치기 · 자동 놓기 진행 (D-094): 다음에 움직일 칸이 차오른다
                    // 늘 한 층으로 (표시 칸 수가 바뀌어도 아래 아이템 층의 자리가 밀리지 않게:
                    // 밀리면 아이템 층이 통째로 새로 만들어져 모든 아이템이 '뿅' 했다, D-100)
                    Positioned.fill(
                      key: const ValueKey('autoFx'),
                      child: IgnorePointer(
                        child: Stack(
                          clipBehavior: Clip.none,
                          // 끄는 동안에도 차오름은 그대로 (D-107)
                          children: _autoFx(cell, at),
                        ),
                      ),
                    ),
                    // L0.7 새 단계 빛줄기 · 번쩍 (D-211: 아이템 아래로, 'NEW!' 글자만 위에)
                    for (final b in _bursts)
                      if (b.discovery)
                        at(
                          key: ValueKey('fxu${b.key}'),
                          b.cell,
                          IgnorePointer(
                            child: _DiscoveryFx(
                              key: ValueKey('u${b.key}'),
                              size: cell,
                              glow: true,
                            ),
                          ),
                        ),
                    // L1 아이템
                    Positioned.fill(
                      key: const ValueKey('items'),
                      child: RepaintBoundary(
                        child: IgnorePointer(
                          child: Stack(children: _itemLayer(cell, origin)),
                        ),
                      ),
                    ),
                    // L3 정보 카드
                    if (widget.floating != null)
                      KeyedSubtree(
                        key: const ValueKey('floating'),
                        child: _floatingAt(widget.floating!, cell, pad),
                      ),
                    // L2 이펙트
                    for (final b in _bursts)
                      at(
                        key: ValueKey('fx${b.key}'),
                        b.cell,
                        IgnorePointer(
                          child: b.discovery
                              ? _DiscoveryFx(
                                  key: ValueKey(b.key),
                                  size: cell,
                                  glow: false,
                                )
                              : b.top != null
                              ? _TopMergeFx(
                                  key: ValueKey(b.key),
                                  size: cell,
                                  item: b.top!,
                                  coins: b.coins,
                                )
                              : b.special != 0
                              ? _SpecialFx(
                                  key: ValueKey(b.key),
                                  size: cell,
                                  kind: b.special,
                                  reward: b.reward,
                                )
                              : b.level == 0
                              ? _LuckyFx(
                                  key: ValueKey(b.key),
                                  size: cell,
                                  label: b.label,
                                  jump: b.jump,
                                )
                              : _BurstFx(
                                  key: ValueKey(b.key),
                                  size: cell,
                                  level: b.level,
                                ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _floatingAt(Widget card, double cell, double pad) {
    // 카드 몸통을 눌러도 밑의 칸이 눌리거나 끌리지 않게 (D-140)
    final child = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      onPanStart: (_) {},
      child: card,
    );
    final sel = widget.selected;
    if (sel == null) {
      return Positioned(
        left: 8,
        right: 8,
        bottom: pad + 4,
        child: Center(child: child),
      );
    }
    // 카드는 늘 맨 아래 줄에: 고른 칸 옆 줄을 덮으면 짝 대신 판매가 눌린다 (D-340).
    // 고른 칸이나 그 짝이 아래 두 줄에 있으면 맨 위로, 위아래에 하나씩이면 가운데로
    final rows = [
      sel ~/ GameConfig.cols,
      if (widget.game.pairOf(sel) case final p?) p ~/ GameConfig.cols,
    ];
    final low = rows.any((r) => r >= GameConfig.rows - 2);
    final high = rows.any((r) => r < 2);
    if (low && high) {
      return Positioned.fill(left: 6, right: 6, child: Center(child: child));
    }
    return Positioned(
      left: 6,
      right: 6,
      top: low ? pad + 2 : null,
      bottom: low ? null : pad + 2,
      child: child,
    );
  }

  final Map<int, (Object, Widget)> _cellsMemo = {};

  /// 쓰고 있는 화면 꾸미기 세트 (D-446). null = 원래 보드.
  Skin? get _skin => Skins.of(game.skin);

  /// 칸 그림도 모습이 같으면 지난 위젯 그대로 (D-108).
  Widget _cellCached(int i, Item? dragItem, int? hover, double cell) {
    final t = game.board[i];
    final sig = (
      game.isCellOpen(i),
      t != null,
      t?.chain,
      t?.level,
      t?.isBubble,
      dragItem?.chain,
      dragItem?.level,
      i == _dragFrom,
      hover == i,
      cell,
      _skin,
    );
    final hit = _cellsMemo[i];
    if (hit != null && hit.$1 == sig) return hit.$2;
    final w = _cellTile(i, dragItem, hover, cell);
    _cellsMemo[i] = (sig, w);
    return w;
  }

  Widget _cellTile(int i, Item? dragItem, int? hover, double cell) {
    final open = game.isCellOpen(i);
    final target = game.board[i];
    final highlight =
        dragItem != null &&
        target != null &&
        i != _dragFrom &&
        !target.isBubble &&
        target.level == dragItem.level &&
        target.chain == dragItem.chain;
    final vault = GameConfig.isVault(i) && !widget.game.inFirstYard;
    final base = vault
        ? const Color(0xFFE6E0F5) // 보관 칸: 연보라
        : (i ~/ GameConfig.cols + i % GameConfig.cols).isEven
        ? Palette.cell
        : Palette.cellAlt;
    // 판 칸 그림 (오목한 칸, D-098): 평소 칸은 그림, 끌어다 맞출 때 반짝 강조는 단색
    final kit = !open
        ? 'cell_locked'
        : vault
        ? 'cell_vault'
        : (i ~/ GameConfig.cols + i % GameConfig.cols).isEven
        ? 'cell'
        : 'cell_alt';
    final skin = _skin;
    final even = (i ~/ GameConfig.cols + i % GameConfig.cols).isEven;
    final useKit = skin != null || !highlight && Art.frame(kit).available;
    return Padding(
      padding: const EdgeInsets.all(2.5),
      child: AnimatedContainer(
        duration: Duration(milliseconds: useKit ? 0 : 120),
        decoration: skin != null
            ? SkinCell(
                skin,
                highlight
                    ? Color.lerp(
                        skin.merge,
                        Colors.white,
                        hover == i ? 0.3 : 0.6,
                      )!
                    : skin.cell(open: open, vault: vault, even: even),
                cell * 0.2,
              )
            : useKit
            ? FrameBox.decorationFor(
                kit,
                BoxDecoration(color: base),
                corner: cell * 0.2,
              )
            : BoxDecoration(
                color: !open
                    ? (vault
                          ? const Color(0xFFD6CFE6)
                          : const Color(0xFFD9CFB8))
                    : highlight
                    ? Palette.accent.withValues(alpha: hover == i ? 0.75 : 0.35)
                    : base,
                borderRadius: BorderRadius.circular(cell * 0.2),
              ),
        child: open || target != null
            ? null
            : Center(
                child: Opacity(
                  opacity: 0.55,
                  child: ArtImage(
                    vault ? Art.icon('diamond') : Art.lock,
                    size: cell * 0.36,
                  ),
                ),
              ),
      ),
    );
  }

  /// 같은 모습이면 지난번 위젯을 그대로 돌려준다 (D-108): 게임 시계가 0.1초마다 화면을 다시 그려도
  /// 바뀐 아이템만 새로 만든다 (예전엔 매번 판의 모든 아이템을 다시 만들었다).
  final Map<int, (Object, Widget)> _tiles = {};

  /// 자리까지 같으면 자리 위젯도 그대로 (D-403).
  final Map<Key, (Object, Widget)> _spots = {};

  Widget _tile(
    Item it,
    double cell, {
    required double wiggle,
    required bool selected,
    required bool wanted,
    bool ready = false,
    int hint = 0,
  }) {
    final perHour = game.itemIncomePerHour(it);
    final secs = it.isBubble
        ? max(0, it.bubbleUntil!.difference(game.now).inSeconds)
        : 0;
    final fidget = it.id == _fidgetId ? _fidgetSeq : 0;
    final sig = (
      fidget,
      it.chain,
      it.level,
      it.isBubble,
      it.special,
      cell,
      wiggle,
      selected,
      wanted,
      ready,
      secs,
      perHour,
      hint,
      _skin,
    );
    final hit = _tiles[it.id];
    if (hit != null && hit.$1 == sig) return hit.$2;
    final w = ItemTile(
      wiggle: wiggle,
      fidget: fidget,
      fidgetKind: _fidgetKind,
      item: it,
      size: cell,
      popKey: '${it.id}-${it.level}-${it.isBubble}',
      skin: _skin,
      selected: selected,
      wanted: wanted,
      ready: ready,
      hint: hint,
      now: game.now,
      // 시간당 코인: 모든 칸 오른쪽 아래 (D-211 복원, 글자는 최소 10px)
      perHour: widget.game.inFirstYard ? null : perHour,
    );
    _tiles[it.id] = (sig, w);
    return w;
  }

  List<Widget> _itemLayer(double cell, Offset Function(int) origin) {
    final wanted = {for (final o in game.orders) '${o.chain.index}-${o.level}'};
    final ready = game.readyCells;
    // 합칠 수 있는 짝: 옅은 테두리 (D-190, 설정에서 끌 수 있다)
    final hints = AudioService.instance.mergeHintOn
        ? game.mergeHintCells
        : const <int>{};
    // 그중 합치면 처음 보는 단계가 나오는 짝 (D-191): '?' 표시
    bool fresh(int i) {
      final it = game.board[i];
      return it != null && game.nextDiscoveryBonus(it) != null;
    }

    // 곧 자동으로 합쳐질 두 칸: 차오를수록 흔들흔들 (D-099)
    final pair = game.autoMergeInterval == null ? null : game.nextAutoMergePair;
    bool inPair(int i) => pair != null && (pair.$1 == i || pair.$2 == i);
    final out = <Widget>[];
    final ids = <int>{};
    for (var i = 0; i < GameConfig.cellCount; i++) {
      final it = game.board[i];
      if (it == null || i == _dragFrom) continue;
      // 번호가 겹치면 (있어서는 안 되지만) 칸 번호로: 겹친 key 는 아이템끼리 자리를 바꿔 그린다
      final key = ids.add(it.id) ? ValueKey(it.id) : ValueKey('c$i');
      final o = origin(i);
      final tile = _tile(
        it,
        cell,
        wiggle: inPair(i) ? game.autoMergeFrac : 0,
        selected: widget.selected == i,
        wanted:
            !it.isBubble && wanted.contains('${it.chain.index}-${it.level}'),
        ready: ready.contains(i),
        // 곧 자동으로 합쳐질 두 칸은 초록 칠을 빼서 차오름(_AutoFill)이 보이게
        hint: hints.contains(i) && !inPair(i) ? (fresh(i) ? 2 : 1) : 0,
      );
      final sig = (o, cell, identityHashCode(tile));
      final hit = _spots[key];
      if (hit != null && hit.$1 == sig) {
        out.add(hit.$2);
        continue;
      }
      final spot = AnimatedPositioned(
        key: key,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        left: o.dx,
        top: o.dy,
        width: cell,
        height: cell,
        child: tile,
      );
      _spots[key] = (sig, spot);
      out.add(spot);
    }
    _tiles.removeWhere((id, _) => !ids.contains(id));
    if (_spots.length > out.length) {
      final live = {for (final w in out) w.key};
      _spots.removeWhere((k, _) => !live.contains(k));
    }
    return out;
  }

  void _onTap(int? i) {
    if (i == null) return widget.onSelect(null);
    final it = game.board[i];
    // 잠긴 칸 · 빈칸 · 비눗방울을 눌러도 고른 아이템 창은 닫는다 (D-141)
    if (!game.canTake(i) || it == null || it.isBubble) {
      if (widget.selected != null) widget.onSelect(null);
    }
    if (!game.canTake(i)) return widget.onLockedTap(i);
    if (it == null) return;
    if (it.isBubble) return widget.onBubbleTap(i);
    // 눌러서 합치기 (D-219): 고른 아이템과 같은 그림을 누르면 합친다.
    // 첫 합치기 단계에서 끌기를 못 해 나가는 사람이 많았다 (튜토리얼 2단계 20명 → 첫 합치기 12명).
    final sel = widget.selected;
    final a = sel == null ? null : game.board[sel];
    if (sel != null &&
        sel != i &&
        a != null &&
        !a.isBubble &&
        game.canTake(sel) &&
        a.chain == it.chain &&
        a.level == it.level &&
        a.level < Chains.maxLevel(a.chain)) {
      _dragFrom = sel;
      _drop(i);
      return;
    }
    widget.onSelect(widget.selected == i ? null : i);
  }

  void _drop(int? target) {
    final from = _dragFrom;
    _dragPortal.hide();
    game.holdCell = null;
    setState(() => _dragFrom = null);
    if (from == null || target == null) return;
    final r = game.move(from, target);
    // 손으로 합쳤을 때만 진동 (자동 합치기 · 바구니는 없음, D-114)
    if (r == MoveResult.merged) {
      final it = game.board[target];
      // 단계가 오를수록 묵직하게 (D-389)
      if (it != null) hapticMerge(it.level, Chains.maxLevel(it.chain));
    }
    if (r == MoveResult.maxMerged) haptic(Haptic.big);
    // 보관 칸에 처음 놓으면 잠금 효과 한 번 안내 (D-262: 아무 데서도 설명하지 않았다)
    if ((r == MoveResult.moved || r == MoveResult.swapped) &&
        GameConfig.isVault(target) &&
        !game.tipsSeen.contains('vaultLock')) {
      game.markTip('vaultLock');
      TopToast.show(context, tr('vault.lockTip'));
    }
    if (r == MoveResult.merged ||
        r == MoveResult.moved ||
        r == MoveResult.swapped) {
      widget.onSelect(null);
    } else if (r == MoveResult.maxMerged) {
      widget.onSelect(null);
    }
  }
}

/// 아이템 한 칸. 그림은 ArtImage 가 담당 (아트가 있으면 PNG, 없으면 이모지).
class ItemTile extends StatelessWidget {
  const ItemTile({
    super.key,
    required this.item,
    required this.size,
    this.popKey,
    this.lifted = false,
    this.wanted = false,
    this.ready = false,
    this.selected = false,
    this.now,
    this.perHour,
    this.wiggle = 0,
    this.hint = 0,
    this.fidget = 0,
    this.fidgetKind = 0,
    this.skin,
  });

  /// 놓인 보드의 꾸미기 세트 (D-446): 부탁 · 짝 · 고른 칸의 색.
  final Skin? skin;

  /// 가끔 움직임 (D-206): 값이 바뀔 때마다 한 번 (0 은 없음). 종류 0 흔들 · 1 띠용 · 2 폴짝.
  final int fidget;
  final int fidgetKind;

  /// 판 위에 같은 짝이 있다 (D-190): 1 옅은 테두리, 2 합치면 처음 보는 단계 ('?' 표시, D-191).
  final int hint;

  /// 자동 합치기 차오름 (0~1): 아이템 그림만 흔들흔들 (레벨 · 수익 꼬리표는 그대로, D-099).
  final double wiggle;

  /// 이 아이템의 시간당 방치 수익 (오른쪽 아래에 작게). null 이면 표시 안 함.
  final double? perHour;
  final Item item;
  final double size;
  final String? popKey;
  final bool lifted;
  final bool wanted;

  /// 전달할 수 있는 부탁이 가져갈 바로 그 아이템 (금빛으로 숨 쉬듯 반짝인다, D-152).
  final bool ready;
  final bool selected;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final bubble = item.isBubble;
    final art = item.boost != null
        // 부스트 방울 (D-246): 아이템 대신 부스트 그림
        ? ArtImage(Art.icon(boostIcon(item.boost!)), size: size * 0.6)
        : item.special != 0
        ? SpecialArt(
            kind: item.special,
            art: Art.item(item.chain, item.level),
            size: size * 0.66,
          )
        : ArtImage(Art.item(item.chain, item.level), size: size * 0.66);
    final tile = Stack(
      alignment: Alignment.center,
      children: [
        if (ready && !selected) _ReadyGlow(size: size, skin: skin),
        // 합칠 짝 · 고른 칸: 판 칸 그림을 그대로 물들인다 (모양이 칸과 똑같게)
        if (hint > 0 && !ready && !selected && !lifted)
          _CellTint(
            size: size,
            color: skin?.hint ?? const Color(0xFFC6E3F5),
            skin: skin,
          ),
        if (selected)
          _CellTint(
            size: size,
            color: skin?.ready ?? const Color(0xFFFFD58C),
            skin: skin,
          ),
        if (lifted)
          Container(
            margin: EdgeInsets.all(size * 0.12),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 10,
                  offset: Offset(0, 6),
                ),
              ],
            ),
          ),
        _Wiggle(
          amount: wiggle,
          child: _Fidget(
            seq: fidget,
            kind: fidgetKind,
            size: size,
            // 투명도는 방울에만: 다른 아이템까지 감싸면 칸마다 층이 하나씩 늘 생긴다 (D-403)
            child: bubble ? Opacity(opacity: 0.92, child: art) : art,
          ),
        ),
        if (bubble)
          Art.bubble.available
              // 방울 그림이 거의 불투명해서 안의 아이템이 안 보였다 → 반쯤 비치게 (D-132)
              ? Opacity(
                  // 황금 반짝이 든 방울은 더 비치게 (D-460)
                  opacity: item.special != 0 ? 0.35 : 0.5,
                  child: ArtImage(Art.bubble, size: size * 0.92),
                )
              : Container(
                  margin: EdgeInsets.all(size * 0.06),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        Colors.white.withValues(alpha: 0.05),
                        const Color(0x8899D8FF),
                      ],
                      stops: const [0.6, 1],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.9),
                      width: 2,
                    ),
                  ),
                ),
        // 반짝 표시: 오른쪽 위 작은 그림 (선물 · 반짝). 방울 안이어도 보이게 방울 위에
        if (item.special != 0)
          Positioned(
            right: size * 0.04,
            top: size * 0.03,
            child: ArtImage(
              Art.icon(item.special == 1 ? 'free_gift' : 'sparkle'),
              size: size * 0.3,
            ),
          ),
        // 배치 (D-213): 레벨 왼쪽 위 · (?) 와 부탁 편지 오른쪽 위 · 시간당 코인 오른쪽 아래 (서로 겹치지 않게)
        Positioned(
          left: size * 0.05,
          top: size * 0.05,
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: size * 0.05,
              vertical: size * 0.005,
            ),
            decoration: BoxDecoration(
              color: (bubble ? const Color(0xFF4AA3D8) : Palette.primary)
                  .withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(size * 0.12),
            ),
            // 레벨 숫자는 10px 이상, 두 자리도 한 줄 (D-201)
            child: Text(
              bubble && now != null
                  ? tr('unit.sec', {
                      'n': max(0, item.bubbleUntil!.difference(now!).inSeconds),
                    })
                  : '${item.level}',
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                color: Colors.white,
                fontSize: max(10.0, size * 0.19),
                height: 1.15,
                fontFamily: 'Jua', // 숫자는 모든 언어에서 같은 폭 (ja 글꼴 숫자가 넓다)
              ),
            ),
          ),
        ),
        if (perHour != null && !bubble)
          Positioned(
            left: size * 0.04,
            right: size * 0.04,
            bottom: size * 0.05,
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Container(
                  padding: EdgeInsets.fromLTRB(
                    size * 0.02,
                    size * 0.005,
                    size * 0.05,
                    size * 0.005,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xEEFFF6DA),
                    borderRadius: BorderRadius.circular(size * 0.12),
                    border: Border.all(
                      color: const Color(0x99B8892E),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ArtImage(Art.coin, size: max(11.0, size * 0.18)),
                      Text(
                        fmtShort(perHour!),
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          color: const Color(0xFF7A5A12),
                          fontSize: max(10.0, size * 0.17),
                          height: 1.15,
                          fontFamily: 'Jua',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (wanted || (hint == 2 && !bubble && !lifted))
          Positioned(
            right: size * 0.05,
            top: size * 0.05,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hint == 2 && !bubble && !lifted) _QBadge(size: size * 0.24),
                if (wanted) ArtImage(Art.icon('letter'), size: size * 0.26),
              ],
            ),
          ),
      ],
    );
    if (popKey == null) return tile;
    // 또이잉 (D-081): 바닥에 붙은 채 납작 → 길쭉 → 납작… 젤리처럼 몇 번 출렁이다 멈춘다.
    return TweenAnimationBuilder<double>(
      key: ValueKey(popKey),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      builder: (_, t, child) {
        final d = t >= 1 ? 0.0 : exp(-4.2 * t) * cos(2 * pi * 2.6 * t);
        final sy = 1 - 0.34 * d;
        final sx = 1 + 0.26 * d;
        return Transform(
          alignment: Alignment.bottomCenter,
          transform: Matrix4.diagonal3Values(sx, sy, 1),
          child: child,
        );
      },
      child: tile,
    );
  }
}

/// 합치기 이펙트 (D-081): 별 조각이 사방으로 살짝 튄다 (물결은 빼고 탄력은 타일이 맡는다).
/// 결과 단계가 높을수록 조금 더 크고 많이 (5단계마다 한 계층, 소리와 같은 기준).
class _BurstFx extends StatelessWidget {
  const _BurstFx({super.key, required this.size, required this.level});
  final double size;
  final int level;

  @override
  Widget build(BuildContext context) {
    final tier = ((level - 1) ~/ 5).clamp(0, 5);
    final n = 5 + tier;
    final reach = size * (0.55 + 0.06 * tier);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          // 별 조각
          for (var i = 0; i < n; i++)
            Transform.translate(
              offset: Offset.fromDirection(-pi / 2 + 2 * pi * i / n, reach * v),
              child: Opacity(
                opacity: (1 - v).clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: 1 - 0.5 * v,
                  child: ArtImage(Art.icon('sparkle'), size: size * 0.24),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 최고 단계 둘을 합쳤을 때 (D-361): 아이템이 커지며 빛나다가 코인으로 톡 터지고, 번 코인이 떠오른다.
/// 두 아이템이 소리만 내고 사라져 무엇을 받았는지 눈에 안 보이던 것.
class _TopMergeFx extends StatelessWidget {
  const _TopMergeFx({
    super.key,
    required this.size,
    required this.item,
    required this.coins,
  });
  final double size;
  final Item item;
  final double coins;

  /// 터지는 때 (0~1).
  static const double _pop = 0.34;
  static const _edge = Color(0xFFB8860B);

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 1700),
    builder: (_, v, _) {
      final grow = Curves.easeOutBack.transform((v / _pop).clamp(0.0, 1.0));
      final fly = ((v - _pop) / (1 - _pop)).clamp(0.0, 1.0);
      final out = Curves.easeOutCubic.transform(fly);
      final glow = v < _pop ? v / _pop : (1 - fly * 1.8).clamp(0.0, 1.0);
      final rise = ((v - 0.38) / 0.62).clamp(0.0, 1.0);
      // 빛과 코인 수는 칸보다 크다
      return OverflowBox(
        maxWidth: size * 5,
        maxHeight: size * 5,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Opacity(
              opacity: glow,
              child: Transform.scale(
                scale: 1 + 0.9 * out,
                child: Container(
                  width: size * 2,
                  height: size * 2,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [Color(0xFFFFE07A), Color(0x00FFE27A)],
                    ),
                  ),
                ),
              ),
            ),
            if (fly < 0.25)
              Opacity(
                opacity: 1 - fly * 4,
                child: Transform.rotate(
                  angle: sin(v / _pop * pi * 4) * 0.07 * (1 - fly * 4),
                  child: Transform.scale(
                    scale: 0.9 + 0.75 * grow + fly * 2,
                    child: ArtImage(
                      Art.item(item.chain, item.level),
                      size: size * 0.86,
                    ),
                  ),
                ),
              ),
            if (fly > 0)
              for (var i = 0; i < 10; i++)
                Transform.translate(
                  offset:
                      Offset.fromDirection(
                        -pi / 2 + 2 * pi * (i + 0.5) / 10,
                        size * (i.isEven ? 1.35 : 0.95) * out,
                      ) +
                      Offset(0, size * 0.8 * fly * fly),
                  child: Opacity(
                    opacity: (1.6 - 1.6 * fly).clamp(0.0, 1.0),
                    child: Transform.rotate(
                      angle: (i.isEven ? 1 : -1) * 2.4 * fly,
                      child: ArtImage(
                        i % 3 == 2 ? Art.icon('sparkle') : Art.coin,
                        size: size * (i.isEven ? 0.36 : 0.28),
                      ),
                    ),
                  ),
                ),
            if (rise > 0)
              Transform.translate(
                offset: Offset(
                  0,
                  -size * (0.2 + 0.75 * Curves.easeOut.transform(rise)),
                ),
                child: Opacity(
                  opacity: rise < 0.8 ? 1 : (1 - rise) / 0.2,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ArtImage(Art.coin, size: size * 0.42),
                      Text(
                        '+${fmt(coins)}',
                        softWrap: false,
                        overflow: TextOverflow.visible,
                        style: TextStyle(
                          fontSize: size * 0.38,
                          color: Colors.white,
                          shadows: const [
                            Shadow(color: _edge, offset: Offset(1.5, 0)),
                            Shadow(color: _edge, offset: Offset(-1.5, 0)),
                            Shadow(color: _edge, offset: Offset(0, 1.5)),
                            Shadow(color: _edge, offset: Offset(0, -1.5)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

/// 반짝 아이템 연출 (D-159). 행운 바구니(_LuckyFx)와 같은 말씨: 칸에서 번지는 빛 + 흰 글자에 테두리.
/// kind 1 선물 등장 · 2 무지개 등장 · 3 선물 열림(보상 그림 + 수) · 4 무지개 2단계.
class _SpecialFx extends StatelessWidget {
  const _SpecialFx({
    super.key,
    required this.size,
    required this.kind,
    this.reward,
  });
  final double size;
  final int kind;
  final Reward? reward;

  bool get _rainbow => kind == 2 || kind == 4;
  static const _gold = Color(0xFFB8860B);
  static const _violet = Color(0xFF8A56C9);

  static const _rainbowColors = [
    Color(0xFFFF8A8A),
    Color(0xFFFFD36E),
    Color(0xFF8FE38A),
    Color(0xFF7CC7FF),
    Color(0xFFC59BFF),
    Color(0xFFFF8A8A),
  ];

  Widget _label(String text, double fontSize, {Widget? icon}) {
    final edge = _rainbow ? _violet : _gold;
    final t = Text(
      text,
      softWrap: false,
      overflow: TextOverflow.visible,
      style: TextStyle(
        fontSize: fontSize,
        color: Colors.white,
        shadows: [
          Shadow(color: edge, offset: const Offset(1.5, 0)),
          Shadow(color: edge, offset: const Offset(-1.5, 0)),
          Shadow(color: edge, offset: const Offset(0, 1.5)),
          Shadow(color: edge, offset: const Offset(0, -1.5)),
        ],
      ),
    );
    if (icon == null) return t;
    return Row(mainAxisSize: MainAxisSize.min, children: [icon, t]);
  }

  /// 보상 중 가장 큰 것 하나 (선물은 한 가지만 준다)
  (ArtRef, String)? get _rewardShown {
    final r = reward;
    if (r == null) return null;
    if (r.gems > 0) return (Art.icon('diamond'), '+${r.gems}');
    if (r.stars > 0) return (Art.star, '+${r.stars}');
    if (r.energy > 0) return (Art.icon('energy'), '+${r.energy}');
    if (r.coins > 0) return (Art.coin, '+${fmt(r.coins.toDouble())}');
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final opening = kind == 3;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1700),
      builder: (_, v, _) {
        // 앞 0.55: 빛 · 조각 · (선물) 상자 / 뒤: 글자가 떠오른다
        final a = (v / 0.55).clamp(0.0, 1.0);
        final ease = Curves.easeOutCubic.transform(a);
        final label = switch (kind) {
          1 => tr('special.popGift'),
          2 => tr('special.popRainbow'),
          4 => tr('special.popUp2'),
          _ => null,
        };
        final shown = opening ? _rewardShown : null;
        final rise = Curves.easeOut.transform(
          ((v - 0.15) / 0.85).clamp(0.0, 1.0),
        );
        final textOpacity = v < 0.15
            ? v / 0.15
            : v < 0.8
            ? 1.0
            : (1 - v) / 0.2;
        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            // 번지는 빛: 선물은 금빛 원, 무지개는 무지개 고리
            Opacity(
              opacity: (1 - a * a).clamp(0.0, 1.0),
              child: _rainbow
                  ? SizedBox(
                      width: size * (0.9 + 1.3 * ease),
                      height: size * (0.9 + 1.3 * ease),
                      child: CustomPaint(
                        painter: _RingPainter(_rainbowColors, size * 0.13),
                      ),
                    )
                  : Container(
                      width: size * (1.0 + 1.4 * ease),
                      height: size * (1.0 + 1.4 * ease),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [Color(0xFFFFD34D), Color(0x00FFE27A)],
                        ),
                      ),
                    ),
            ),
            // 선물 열림: 선물 상자가 톡 커졌다가 사라진다
            if (opening)
              Opacity(
                opacity: (1 - ((v - 0.3) / 0.2)).clamp(0.0, 1.0),
                child: Transform.rotate(
                  angle: sin(a * pi * 3) * 0.18 * (1 - a),
                  child: Transform.scale(
                    scale: 0.5 + 0.9 * Curves.elasticOut.transform(a),
                    child: ArtImage(Art.icon('free_gift'), size: size * 0.6),
                  ),
                ),
              ),
            if (label != null || shown != null)
              Transform.translate(
                offset: Offset(0, -size * (0.45 + 0.45 * rise)),
                child: Opacity(
                  opacity: textOpacity.clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale: v < 0.15 ? 0.7 + 2 * v : 1,
                    child: shown != null
                        ? _label(
                            shown.$2,
                            size * 0.4,
                            icon: ArtImage(shown.$1, size: size * 0.5),
                          )
                        : _label(label!, size * 0.34),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.colors, this.width);
  final List<Color> colors;
  final double width;

  @override
  void paint(Canvas canvas, Size s) {
    final r = Offset.zero & s;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, width * 0.25)
      ..shader = SweepGradient(colors: colors).createShader(r);
    canvas.drawCircle(r.center, s.width / 2 - width / 2, p);
  }

  @override
  bool shouldRepaint(_RingPainter old) => false;
}

/// 합치면 처음 보는 단계 (D-191): 작은 '?' 동그라미.
class _QBadge extends StatelessWidget {
  const _QBadge({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: const Color(0xFF8E6FD8),
      border: Border.all(color: Colors.white, width: 1.5),
    ),
    child: Text(
      '?',
      softWrap: false,
      style: TextStyle(fontSize: size * 0.66, height: 1, color: Colors.white),
    ),
  );
}

/// 다음 단계 수수께끼 (D-191): 아직 못 본 다음 단계의 검은 그림자 + '?' + 발견 보상 코인.
/// 끄는 아이템 머리 위 · 고른 아이템 카드에 쓴다. [hot] 이면 금빛 (짝 위에 올렸다).
class NextMystery extends StatelessWidget {
  const NextMystery({
    super.key,
    required this.item,
    required this.bonus,
    required this.size,
    this.hot = false,
    this.showBonus = true,
  });
  final Item item;
  final double bonus;
  final double size;
  final bool hot;
  final bool showBonus;

  @override
  Widget build(BuildContext context) {
    final next = Art.item(item.chain, item.level + 1);
    final shadow = SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ColorFiltered(
            colorFilter: const ColorFilter.mode(
              Color(0xFF4A3B5C),
              BlendMode.srcIn,
            ),
            child: ArtImage(next, size: size),
          ),
          Text(
            '?',
            softWrap: false,
            style: TextStyle(
              fontSize: size * 0.55,
              height: 1,
              color: Colors.white,
              shadows: const [Shadow(color: Color(0xFF4A3B5C), blurRadius: 3)],
            ),
          ),
        ],
      ),
    );
    if (!showBonus) return shadow;
    return Container(
      padding: EdgeInsets.fromLTRB(
        size * 0.12,
        size * 0.08,
        size * 0.24,
        size * 0.08,
      ),
      decoration: BoxDecoration(
        color: hot ? const Color(0xFFFFF3C4) : const Color(0xF2FFFBF0),
        borderRadius: BorderRadius.circular(size),
        border: Border.all(
          color: hot ? const Color(0xFFE9B528) : const Color(0xFF8E6FD8),
          width: 2,
        ),
        boxShadow: [
          BoxShadow(
            color: hot ? const Color(0x88FFD34D) : const Color(0x33000000),
            blurRadius: hot ? 10 : 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          shadow,
          SizedBox(width: size * 0.1),
          ArtImage(Art.coin, size: size * 0.42),
          Text(
            '+${fmt(bonus)}',
            softWrap: false,
            style: TextStyle(
              fontSize: size * 0.4,
              height: 1.1,
              color: const Color(0xFF7A5A12),
            ),
          ),
        ],
      ),
    );
  }
}

/// 새 단계 발견 (D-190): 하얀 번쩍 → 금빛 빛줄기가 돌며 퍼지고 'NEW!' 이 떠오른다.
class _DiscoveryFx extends StatelessWidget {
  const _DiscoveryFx({super.key, required this.size, required this.glow});
  final double size;

  /// true: 빛줄기 · 번쩍만 (아이템 아래 층), false: 'NEW!' 글자만 (위 층).
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1700),
      builder: (_, v, _) {
        final fade = v < 0.6 ? 1.0 : (1 - v) / 0.4;
        // 칸 크기에 묶이지 않게: 빛줄기는 칸 밖으로 퍼진다
        return OverflowBox(
          maxWidth: size * 4,
          maxHeight: size * 4,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              if (glow)
                Opacity(
                  opacity: fade.clamp(0.0, 1.0) * 0.9,
                  child: Transform.rotate(
                    angle: v * 1.4,
                    child: CustomPaint(
                      size: Size.square(
                        size * (1.6 + 1.8 * Curves.easeOut.transform(v)),
                      ),
                      painter: const _RaysPainter(),
                    ),
                  ),
                ),
              // 처음 0.25초: 하얀 번쩍
              if (glow && v < 0.25)
                Opacity(
                  opacity: 1 - v / 0.25,
                  child: Container(
                    width: size * (0.9 + v * 1.6),
                    height: size * (0.9 + v * 1.6),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [Color(0xFFFFFFFF), Color(0x00FFFFFF)],
                      ),
                    ),
                  ),
                ),
              if (!glow)
                Transform.translate(
                  offset: Offset(
                    0,
                    -size * (0.25 + 0.4 * Curves.easeOut.transform(v)),
                  ),
                  child: Transform.scale(
                    scale: v < 0.15
                        ? 0.6 + v / 0.15 * 0.5
                        : 1.1 - min(0.1, v - 0.15),
                    child: Opacity(
                      opacity: fade.clamp(0.0, 1.0),
                      child: Text(
                        tr('board.new'),
                        softWrap: false,
                        overflow: TextOverflow.visible,
                        style: TextStyle(
                          fontSize: size * 0.36,
                          color: Colors.white,
                          shadows: const [
                            Shadow(
                              color: Color(0xFFD2691E),
                              offset: Offset(1.5, 0),
                            ),
                            Shadow(
                              color: Color(0xFFD2691E),
                              offset: Offset(-1.5, 0),
                            ),
                            Shadow(
                              color: Color(0xFFD2691E),
                              offset: Offset(0, 1.5),
                            ),
                            Shadow(
                              color: Color(0xFFD2691E),
                              offset: Offset(0, -1.5),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _RaysPainter extends CustomPainter {
  const _RaysPainter();
  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = s.width / 2;
    final p = Paint()
      ..shader = RadialGradient(
        colors: const [Color(0xFFFFF6C2), Color(0xCCFFC23D), Color(0x00FFB020)],
        stops: const [0.15, 0.55, 1],
      ).createShader(Rect.fromCircle(center: c, radius: r));
    const n = 12;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * pi / n;
      final w = pi / n * 0.55;
      final path = Path()
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + r * cos(a - w), c.dy + r * sin(a - w))
        ..lineTo(c.dx + r * cos(a + w), c.dy + r * sin(a + w))
        ..close();
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(_RaysPainter old) => false;
}

/// 행운 바구니 (+1단계)가 나왔을 때 (D-080): 금빛 후광이 번지고 '+1' 이 떠오른다.
class _LuckyFx extends StatelessWidget {
  const _LuckyFx({
    super.key,
    required this.size,
    this.label = true,
    this.jump = 1,
  });
  final double size;
  final bool label;
  final int jump;

  @override
  Widget build(BuildContext context) {
    // 대박(+2): 후광이 더 크고 오래, 글자도 크게 (D-189)
    final big = jump >= 2;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: big ? 1600 : 750),
      builder: (_, v, _) => OverflowBox(
        maxWidth: size * 4,
        maxHeight: size * 4,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Opacity(
              opacity: (1 - v * v).clamp(0.0, 1.0),
              child: Container(
                width: size * (1.0 + (big ? 1.6 : 0.3) * v),
                height: size * (1.0 + (big ? 1.6 : 0.3) * v),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: big
                        ? const [
                            Color(0xFFFFF3B0),
                            Color(0xFFFFC23D),
                            Color(0x00FF9F1C),
                          ]
                        : const [Color(0xFFFFD34D), Color(0x00FFE27A)],
                  ),
                ),
              ),
            ),
            if (label)
              Transform.translate(
                offset: Offset(0, -size * (0.2 + 0.45 * v)),
                child: Opacity(
                  opacity: v < 0.7 ? 1 : (1 - v) / 0.3,
                  child: Text(
                    big ? tr('board.luckyBig', {'n': jump}) : tr('board.lucky'),
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: TextStyle(
                      fontSize: size * (big ? 0.32 : 0.24),
                      color: Colors.white,
                      shadows: const [
                        Shadow(
                          color: Color(0xFFB8860B),
                          offset: Offset(1.5, 0),
                        ),
                        Shadow(
                          color: Color(0xFFB8860B),
                          offset: Offset(-1.5, 0),
                        ),
                        Shadow(
                          color: Color(0xFFB8860B),
                          offset: Offset(0, 1.5),
                        ),
                        Shadow(
                          color: Color(0xFFB8860B),
                          offset: Offset(0, -1.5),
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
}

/// 자동 진행 칸 (D-094). fill: 칸 바닥부터 은은한 색이 차오르고 위쪽에 밝은 물결선.
/// bar: 칸 아래쪽 안에 가는 막대가 왼쪽부터 찬다. 자동 놓기 칸에는 바구니 그림이 흐리게.
class _AutoFill extends StatelessWidget {
  const _AutoFill({
    required this.frac,
    required this.size,
    required this.color,
    this.bar = false,
    this.basket,
    this.skin,
  });

  /// 꾸미기 세트 (D-446): 파인 바닥만 채우고, 바구니 그림은 차오르는 색 위에.
  final Skin? skin;
  final double frac;
  final double size;
  final Color color;
  final bool bar;
  final String? basket;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(size * 0.2);
    return IgnorePointer(
      child: Padding(
        padding: const EdgeInsets.all(2.5),
        child: TweenAnimationBuilder<double>(
          // 0.1초마다 오는 값을 부드럽게 잇는다 (0 으로 돌아갈 때는 바로)
          tween: Tween(end: frac),
          duration: Duration(milliseconds: frac < 0.05 ? 0 : 140),
          builder: (_, v, _) {
            final s = skin;
            final art = basket == null
                ? null
                : Center(
                    child: _Wiggle(
                      amount: v,
                      child: Opacity(
                        opacity:
                            (s == null ? 0.18 : 0.3) +
                            (s == null ? 0.3 : 0.35) * v,
                        child: ArtImage(Art.icon(basket!), size: size * 0.5),
                      ),
                    ),
                  );
            return Stack(
              fit: StackFit.expand,
              children: [
                if (skin == null) ?art,
                if (!bar)
                  Padding(
                    padding: s == null
                        ? EdgeInsets.zero
                        : SkinCell.inset(size - 5),
                    child: ClipRRect(
                      borderRadius: s == null
                          ? r
                          : BorderRadius.circular(
                              SkinCell.floorRadius(size - 5, size * 0.2),
                            ),
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: FractionallySizedBox(
                          heightFactor: v,
                          widthFactor: 1,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: s == null
                                    ? [
                                        color.withValues(alpha: 0.55),
                                        color.withValues(alpha: 0.28),
                                      ]
                                    : [
                                        Color.lerp(
                                          color,
                                          Colors.white,
                                          .22,
                                        )!.withValues(alpha: .95),
                                        Color.lerp(
                                          color,
                                          Colors.white,
                                          .5,
                                        )!.withValues(alpha: .92),
                                      ],
                                stops: const [0.0, 0.25],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        size * 0.14,
                        0,
                        size * 0.14,
                        size * 0.07,
                      ),
                      child: Container(
                        height: size * 0.07,
                        decoration: BoxDecoration(
                          color: const Color(0x33000000),
                          borderRadius: BorderRadius.circular(size),
                        ),
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: v,
                          child: Container(
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: BorderRadius.circular(size),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (skin != null) ?art,
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 흔들흔들 (D-099): amount(0~1, 자동 진행 차오름)가 커질수록 빨리 · 크게 흔들린다.
/// 끝나면 합치기 · 놓기가 일어나며 '뿅'(통 튀는 탄력)으로 이어진다. 거의 0 이면 그대로 그린다.
class _Wiggle extends StatefulWidget {
  const _Wiggle({required this.amount, required this.child});
  final double amount;
  final Widget child;

  @override
  State<_Wiggle> createState() => _WiggleState();
}

class _WiggleState extends State<_Wiggle> with TickerProviderStateMixin {
  AnimationController? _c;

  double get _a => ((widget.amount - 0.3) / 0.7).clamp(0.0, 1.0);

  void _sync() {
    if (_a > 0 && _c == null) {
      _c = AnimationController(
        vsync: this,
        duration: const Duration(seconds: 1),
      )..repeat();
    } else if (_a <= 0 && _c != null) {
      _c!.dispose();
      _c = null;
    }
  }

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_Wiggle old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 흔들기 시작 · 끝에 위젯 구조가 바뀌면 아이템의 '뿅'(놓일 때 탄력)이 다시 재생된다:
    // 늘 같은 구조(AnimatedBuilder + Transform)로 그리고, 멈춰 있을 땐 움직이지 않는 애니메이션을 준다
    final c = _c;
    return AnimatedBuilder(
      animation: c ?? kAlwaysDismissedAnimation,
      builder: (_, child) {
        final a = _a;
        final t = (c?.lastElapsedDuration?.inMicroseconds ?? 0) / 1e6;
        // 살랑살랑: 진할수록 조금 빠르게 (초당 1.2 → 2.2번)
        final w = c == null ? 0.0 : sin(t * pi * 2 * (1.2 + 1.0 * a));
        return Transform(
          alignment: Alignment.bottomCenter,
          transform: Matrix4.identity()
            ..rotateZ(w * 0.05 * a) // 최대 약 3°
            ..scaleByDouble(1 + 0.02 * a, 1 + 0.02 * a, 1, 1),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// 가끔 움직임 (D-206): [seq] 가 바뀌면 0.7초 동안 한 번. 흔들(좌우로 살랑) · 띠용(위아래로 늘었다 줄었다) · 폴짝.
class _Fidget extends StatefulWidget {
  const _Fidget({
    required this.seq,
    required this.kind,
    required this.size,
    required this.child,
  });
  final int seq;
  final int kind;
  final double size;
  final Widget child;

  @override
  State<_Fidget> createState() => _FidgetState();
}

class _FidgetState extends State<_Fidget> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  int _kind = 0;

  @override
  void didUpdateWidget(_Fidget old) {
    super.didUpdateWidget(old);
    if (widget.seq != 0 && widget.seq != old.seq) {
      _kind = widget.kind;
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, child) {
      final t = _c.value;
      if (t == 0 || t == 1) return child!;
      final fade = 1 - t; // 점점 잦아든다
      final m = Matrix4.identity();
      switch (_kind) {
        case 0: // 흔들흔들 (최대 약 7°)
          m.rotateZ(sin(t * pi * 4) * 0.12 * fade);
        case 1: // 띠용: 위로 늘었다 납작해졌다
          final k = sin(t * pi * 3) * fade;
          m.scaleByDouble(1 - 0.07 * k, 1 + 0.13 * k, 1, 1);
        default: // 폴짝 (두 번, 두 번째는 작게)
          final h = (sin(t * pi * 2)).abs() * fade;
          m.translateByDouble(0, -widget.size * 0.1 * h, 0, 1);
      }
      return Transform(
        alignment: Alignment.bottomCenter,
        transform: m,
        child: child,
      );
    },
    child: widget.child,
  );
}

/// 전달할 아이템: 금빛 테두리가 천천히 밝아졌다 어두워진다.
class _ReadyGlow extends StatelessWidget {
  const _ReadyGlow({required this.size, this.skin});
  final double size;
  final Skin? skin;

  @override
  Widget build(BuildContext context) {
    final still =
        !TickerMode.valuesOf(context).enabled ||
        WidgetsBinding
            .instance
            .platformDispatcher
            .accessibilityFeatures
            .disableAnimations;
    // 칸 그림을 금빛으로 물들여 숨 쉬듯 (모양이 칸과 똑같게, D-207).
    // 모든 칸이 시계 하나로 함께 숨 쉰다 (D-403: 칸마다 시계 · 층이 하나씩 있었다)
    return RepaintBoundary(
      child: still
          ? _CellTint(size: size, color: _gold(0.7), skin: skin)
          : ListenableBuilder(
              listenable: Breath.clock,
              builder: (_, _) => _CellTint(
                size: size,
                color: _gold(Breath.clock.value),
                skin: skin,
              ),
            ),
    );
  }

  Color _gold(double v) => skin != null
      ? Color.lerp(skin!.a, skin!.ready, 0.67 + 0.33 * v)!
      : const Color(0xFFFFD866).withValues(alpha: 0.45 + 0.55 * v);
}

/// 판 칸 그림을 한 가지 색으로 물들인 칸 (칸과 같은 자리 · 같은 모양).
class _CellTint extends StatelessWidget {
  const _CellTint({required this.size, required this.color, this.skin});
  final Skin? skin;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Padding(
      padding: const EdgeInsets.all(2.5),
      child: DecoratedBox(
        decoration: skin != null
            ? SkinCell(skin!, color, size * 0.2)
            : FrameBox.decorationFor(
                'cell',
                BoxDecoration(
                  color: Palette.cell,
                  borderRadius: BorderRadius.circular(size * 0.2),
                ),
                corner: size * 0.2,
                tint: color,
              ),
        child: const SizedBox.expand(),
      ),
    ),
  );
}

/// 반짝 아이템 그림 (D-150): 아이템 그림 윤곽을 따라 금빛(선물) · 무지개(2단 진화)로 빛난다.
/// 칸 테두리가 아니라 그림 모양 그대로 (그림을 한 가지 색으로 칠해 조금 크게 · 흐리게 뒤에 깐다).
class SpecialArt extends StatelessWidget {
  const SpecialArt({
    super.key,
    required this.kind,
    required this.art,
    required this.size,
  });
  final int kind;
  final ArtRef art;
  final double size;

  static const _rainbow = SweepGradient(
    colors: [
      Color(0xFFFF8A8A),
      Color(0xFFFFD36E),
      Color(0xFF8FE38A),
      Color(0xFF7CC7FF),
      Color(0xFFC59BFF),
      Color(0xFFFF8A8A),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // 넓고 흐린 빛 + 좁고 진한 윤곽
          Positioned.fill(
            child: ItemHalo(
              art: art,
              size: size,
              solid: kind == 1 ? const Color(0xFFFFC83D) : null,
              sweep: _rainbow,
            ),
          ),
          ArtImage(art, size: size),
        ],
      ),
    );
  }
}
