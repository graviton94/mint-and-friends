import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'gift_box.dart';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

import '../widgets/confetti.dart';
import '../../art/art.dart';
import '../../game/config.dart';
import '../../game/event_garden.dart';
import '../../game/format.dart';
import '../../game/pass_lamp.dart';
import '../../game/game_state.dart';
import '../../i18n/l10n.dart';
import '../../i18n/names.dart';
import '../widgets/fit_line.dart';
import '../widgets/icon_text.dart';
import '../widgets/prose_text.dart';
import '../../game/sky.dart';
import '../tutorial.dart' show CoachGlove;
import '../story_fx.dart' show paintMeteors;
import 'bed_ring.dart';
import 'sky_layer.dart';
import 'stage_fx.dart';

/// 위쪽 정원 씬.
///
/// 레이어 (아래 → 위), 각 레이어는 RepaintBoundary 로 분리해 따로 다시 그린다.
///  L0 배경   : 하늘·땅 (구역 배경 이미지가 있으면 그 이미지). 구역이 바뀔 때만 다시 그림.
///  L1 월드   : 장식 + 친구 + 손님. 발 위치(y) 기준으로 앞뒤 정렬해 겹침이 자연스럽다.
///  L2 표시   : 아직 꾸미지 않은 장식 자리 (탭 대상이라 캐릭터 위).
///  L3 이펙트 : 말풍선, 하트·코인 떠오름. 터치를 받지 않는다.
///  L4 UI     : 구역 이름, 메뉴 버튼, 알림 (부모가 overlay 로 넘김).
///
/// 캐릭터 움직임은 모두 코드 애니메이션이라 그림은 정지 이미지 2장(기본/기쁨)이면 된다.
class GardenScene extends StatefulWidget {
  /// 시간대 · 날씨 (D-274). [debugSky] 는 미리보기 · 테스트용 덮어쓰기, [skyOn] 은 홍보 캡처처럼
  /// 시계와 무관하게 같은 그림이 필요할 때 끈다.
  static Sky? debugSky;
  static bool skyOn = true;

  const GardenScene({
    super.key,
    required this.game,
    required this.area,
    required this.onSlotTap,
    required this.onVisitorTap,
    this.overlay = const [],
    this.radius = 20,
    this.focusY = 0.8,
    this.markerScale = 1,
    this.corners = Size.zero,
    this.showEmptySlots = true,
    this.onOrderTap,
    this.onOrderSwap,
    this.orderTopInset = 0,
    this.onLandmarkTap,
    this.onTripClaim,
    this.onGiftBox,
    this.coachOrder = false,
    this.spots,
    this.party = false,
    this.bloom,
  });

  /// 친구가 지금 서 있는 화면 자리를 밖에 알려 준다 (D-344: 전달한 아이템이 그 친구에게 날아가게).
  final FriendSpots? spots;

  /// 정원 완성 축하 (D-344): 장식이 차례로 반짝이고 친구들이 번갈아 깡충 뛴다.
  final bool party;

  /// 완성 축하의 되감기 (D-356): 놓은 순서대로 이만큼만 보인다. 다 차면 친구들이 달려온다. null = 전부.
  final ValueListenable<int>? bloom;

  /// 첫 안내 중: 전달할 수 있는 말풍선을 손장갑이 가리킨다 (D-323).
  final bool coachOrder;

  /// 다녀온 친구를 누르면 그 여행 자리 번호로 부른다 (홈 화면, D-309). null 이면 선물을 띄우지 않는다.
  final void Function(int slot)? onTripClaim;

  /// 정원 선물 상자를 누르면 (열 수 있을 때는 상자가 열린 뒤). null 이면 상자를 그리지 않는다.
  final VoidCallback? onGiftBox;

  /// 랜드마크를 누르면 (D-048). null 이면 보기만.
  final void Function(int area)? onLandmarkTap;

  /// 부탁 말풍선이 올라가지 않을 위쪽 띠 (창 위에 겹친 버튼 · 이름표 자리).
  final double orderTopInset;

  /// 부탁 말풍선을 친구 머리 위에 띄운다 (홈 화면). 누르면 그 부탁 번호로 부른다.
  final void Function(int index)? onOrderTap;

  /// 줄 수 있는 부탁의 바꾸기 단추: 바로 전달하지 않고 부탁 창을 연다.
  final void Function(int index)? onOrderSwap;

  /// 빈 장식 자리 표시 · 가격표 (친구 정원 구경처럼 보기 전용이면 끈다).
  final bool showEmptySlots;

  final GameState game;
  final int area;
  final void Function(int slot) onSlotTap;
  final VoidCallback onVisitorTap;
  final List<Widget> overlay;

  /// 모서리 둥글기 (전체 화면 정원은 0).
  final double radius;

  /// 상자가 3:2 보다 납작할 때 캔버스의 어느 높이를 보여 줄지 (0 위 ~ 1 아래). 땅이 보이게 아래쪽 기본.
  final double focusY;

  /// 빈 장식 자리 표시 크기 배율 (작은 창에서는 키워서 누르기 쉽게).
  final double markerScale;

  /// 창 아래 두 모서리를 이만큼 다른 것(이벤트 별 병 · 저금통)이 덮고 있다: 값 표를 그 위로 비켜 올린다.
  final Size corners;

  /// 배경 그림 비율 (1536x1024). 씬 안의 모든 좌표는 이 비율의 캔버스 기준.
  static const double aspect = 1.5;

  /// 장식 · 친구 크기 (장면 폭 대비). D-048: 18% · 15% → 15% · 12% (가운데 랜드마크 자리).
  static const double decorK = 0.15, friendK = 0.12;

  /// 장식 · 친구의 가로 자리 (친구 사진관도 같은 자리에 그린다).
  static double gx(double x, double width) => _GardenSceneState.gx(x, width);

  /// 미리보기 · 점검용: 친구를 이 자리(정원 좌표 0~1)에 세워 두고 이 말을 계속 하게 한다.
  @visibleForTesting
  static Map<String, (Offset, String)>? debugSpeech;

  /// 정원에 동시에 보이는 친구 수 (부탁을 든 친구는 늘 보이고, 나머지는 시간마다 번갈아).
  static const int maxFriends = 8;

  @override
  State<GardenScene> createState() => _GardenSceneState();
}

/// [GardenScene] 이 채우는 친구 자리 (화면 좌표, 친구 가슴께). 안 보이면 null.
class FriendSpots {
  Offset? Function(String id)? at;
}

class _Walker {
  Offset pos;
  Offset target;
  double pauseLeft;
  bool facingRight = false;
  double happyLeft = 0;
  double speechLeft = 0;
  String say = '';

  /// 잠깐 다른 자세 ('sleep' · 'wave'), 남은 시간.
  String? pose;
  double poseLeft = 0;

  /// 장식을 구경하러 가는 중이면 그 장식 이름 (도착하면 한마디).
  String? visitingDecor;

  /// 대화 상대에게 답할 차례 (남은 시간, 상대 id).
  double replyIn = 0;
  String? replyTo;
  _Walker(this.pos, this.target, this.pauseLeft);
}

class _Float {
  final Offset pos;
  final String text;
  double age = 0;
  _Float(this.pos, this.text);
}

/// 정원 안의 모든 움직임이 함께 듣는 시계 하나 (D-403).
/// 전에는 매 프레임 정원 위젯을 통째로 다시 만들었다. 이제 움직이는 층만 이 시계를 듣는다.
class _GardenClock extends ChangeNotifier {
  double t = 0;
  void beat(double now) {
    t = now;
    notifyListeners();
  }
}

class _GardenSceneState extends State<GardenScene>
    with SingleTickerProviderStateMixin {
  final _clock = _GardenClock();

  /// 움직이지 않는 층(배경 · 빈 자리 · 누르는 곳)을 마지막으로 다시 만든 때.
  /// 게임이 바뀌면 바로, 그 밖(시간대 · 날씨 · 저절로 늘어난 별)은 0.5초마다 살핀다.
  double _baseAt = 0;
  late final Ticker _ticker;
  final _rng = Random();
  final Map<String, _Walker> _walkers = {};
  final List<_Float> _floats = [];

  /// 방금 놓은 장식 (D-323): 그 자리에 반짝임과 이름표를 잠깐. 값은 놓은 시각.
  final Map<int, double> _justPlaced = {};

  /// 고맙다고 말하는 친구 (D-344): 끝나는 시각, 받은 것 한 줄. 그동안 자리에 남아 있다.
  final Map<String, ({double from, double to, String gain})> _thanks = {};

  /// 아이템이 친구에게 닿는 데 걸리는 시간 · 인사하는 시간 (초).
  static const double thanksDelay = 0.42, thanksFor = 1.5;

  /// 새로 온 부탁의 말풍선은 앞 친구의 인사가 끝난 뒤에 나온다.
  final Map<int, double> _orderBorn = {};

  /// 완성 축하에서 앞줄에 서는 친구 수 · 크기.
  static const int partyFriends = 5;
  static const double partyScale = 1.75;
  Size _canvas = Size.zero;
  static const double placedShow = 2.0;
  StreamSubscription<GameEvent>? _sub;
  Duration _last = Duration.zero;
  double _t = 0;
  // 손님(고슴도치): 정원 여기저기를 천천히 걸어 다닌다 (D-080). 오른쪽 밖에서 들어와 떠날 때 다시 나간다.
  Offset? _vPos;
  Offset _vTarget = Offset.zero;
  double _vWait = 0;
  bool _vLeft = false; // 왼쪽을 보는지
  bool _vWalking = false;
  double _vAge = 0; // 들어온 뒤 지난 초
  String _vPose = 'idle';
  final _vRng = Random();

  Offset _visitorSpot() {
    final w = _def.walk.first;
    return Offset(
      w.x0 + (w.x1 - w.x0) * (0.1 + 0.8 * _vRng.nextDouble()),
      w.y0 + (w.y1 - w.y0) * (0.35 + 0.6 * _vRng.nextDouble()),
    );
  }

  void _updateVisitor(double dt) {
    if (!game.visitorVisible) {
      _vPos = null;
      return;
    }
    final w = _def.walk.first;
    _vAge += dt;
    if (_vPos == null) {
      _vAge = 0;
      _vPose = 'wave';
      _vPos = Offset(1.12, w.y0 + (w.y1 - w.y0) * 0.6);
      _vTarget = _visitorSpot();
      _vWait = 0;
    }
    final left = game.visitorUntil!.difference(game.now).inMilliseconds / 1000;
    if (left < 5) _vTarget = Offset(1.15, _vPos!.dy); // 떠날 때는 오른쪽으로
    final d = _vTarget - _vPos!;
    if (d.distance < 0.01) {
      _vWalking = false;
      _vWait -= dt;
      if (_vWait <= 0 && left >= 5) {
        _vTarget = _visitorSpot();
        _vWait = 1.5 + 2.5 * _vRng.nextDouble(); // 멈춰서 두리번 1.5~4초
        // 멈출 때 자세: 처음 들어와서는 인사, 그 뒤로는 가끔 기쁨
        _vPose = _vAge < 12
            ? 'wave'
            : (_vRng.nextDouble() < 0.25 ? 'happy' : 'idle');
      }
      return;
    }
    _vWalking = true;
    // 화면 폭 / 초: 로즈힙은 종종걸음, 클로브는 느릿느릿 (D-455)
    final speed = switch (game.guestId) {
      'visitor' => 0.075,
      'clove' => 0.03,
      _ => 0.05,
    };
    final step = min(d.distance, speed * dt);
    _vPos = _vPos! + d / d.distance * step;
    if (d.dx.abs() > 0.002) _vLeft = d.dx < 0;
  }

  static const groundTop = 0.28; // 씬 높이 대비 땅 시작 위치
  static const _speed = 0.07; // 초당 이동량 (씬 크기 대비)

  GameState get game => widget.game;

  @override
  void initState() {
    super.initState();
    widget.spots?.at = (id) {
      if (!mounted) return null;
      final w = _walkers[id];
      final box = context.findRenderObject() as RenderBox?;
      if (w == null || box == null || !box.hasSize || _canvas == Size.zero) {
        return null;
      }
      final l = (box.size.width - _canvas.width) / 2;
      final t = (box.size.height - _canvas.height) * widget.focusY;
      final unit = min(_canvas.width, _canvas.height * 1.6);
      return box.localToGlobal(
        Offset(
          l + gx(w.pos.dx, _canvas.width),
          t + w.pos.dy * _canvas.height - unit * GardenScene.friendK * 0.5,
        ),
      );
    };
    if (widget.party && widget.bloom == null) {
      for (var i = 0; i < _def.decor.length; i++) {
        Future.delayed(Duration(milliseconds: 450 + 130 * i), () {
          if (mounted) _justPlaced[i] = _t;
        });
      }
    }
    if (widget.bloom != null) {
      _bloomDone = false;
      widget.bloom!.addListener(_onBloom);
      _onBloom();
    }
    _ticker = createTicker(_onTick);
    _sub = game.events.listen(_onGameEvent);
    game.addListener(_onGame);
  }

  void _onGame() {
    // 0.1초마다 오는 게임 시계는 흘려보낸다
    if (!mounted || game.tickNotifying) return;
    // 앞의 창에서 꽃가루가 흩날리면 쉰다. 창이 닫힐 때 다시 그린다 (D-453)
    if (_behind && ConfettiBurst.falling.value > 0) return;
    setState(() {});
  }

  bool _behind = false;

  @override
  void didUpdateWidget(GardenScene old) {
    super.didUpdateWidget(old);
    if (old.game == game) return;
    old.game.removeListener(_onGame);
    game.addListener(_onGame);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 위에 창이 떠 있는 동안 정원은 쉰다: 창의 움직임에 힘을 몰아준다 (D-403)
    _behind = !(ModalRoute.isCurrentOf(context) ?? true);
    if (!_behind) {
      if (!_ticker.isActive) {
        _last = Duration.zero;
        _ticker.start();
      }
    } else if (_walkArea == widget.area) {
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    widget.bloom?.removeListener(_onBloom);
    _sub?.cancel();
    game.removeListener(_onGame);
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  /// 지금 보고 있는 구역의 걸을 수 있는 땅에서 무작위 지점.
  Offset _randomSpot() {
    final zones = _def.walk;
    var p = Offset.zero;
    // 랜드마크 바닥은 피한다 (몇 번 다시 뽑기)
    for (var i = 0; i < 8; i++) {
      final z = zones[_rng.nextInt(zones.length)];
      p = Offset(
        z.x0 + _rng.nextDouble() * (z.x1 - z.x0),
        z.y0 + _rng.nextDouble() * (z.y1 - z.y0),
      );
      if (!_inLandmark(p)) break;
    }
    return p;
  }

  // ---- 완성 축하의 되감기 (D-356)
  late final List<int> _bloomOrder = switch (EventGardens.byView(widget.area)) {
    final g? => game.eventPlaced(g.event).toList(),
    null when widget.area == game.currentArea => game.placed.toList(),
    null => const [],
  };
  double _bloomAt = 0;
  bool _bloomDone = true;
  bool _bloomed(int slot) {
    final b = widget.bloom;
    if (b == null) return true;
    final k = _bloomOrder.indexOf(slot);
    return k < b.value;
  }

  void _onBloom() {
    final n = widget.bloom!.value;
    if (n > 0 && n <= _bloomOrder.length) _justPlaced[_bloomOrder[n - 1]] = _t;
    // 랜드마크가 맨 마지막에 솟는다 (D-394)
    if (n >= _bloomOrder.length + (_landmarkArt == null ? 0 : 1) &&
        !_bloomDone) {
      _bloomDone = true;
      _bloomAt = _t;
    }
  }

  /// 이 구역에 세운 랜드마크 그림 (안 세웠거나 그림이 없으면 null).
  ArtRef? get _landmarkArt {
    // 졸업 정원 (D-265): 고른 랜드마크를 그 레벨 모습으로
    final la = _field ? game.fieldLandmark : widget.area;
    if (la == null) return null;
    if (la < 0) {
      final a = Art.fieldLandmark(la, 1);
      return a.available ? a : null;
    }
    final lv = game.landmarkLook(la);
    if (lv <= 0 || Landmarks.idOf(la) == null) return null;
    final a = Art.landmark(la, lv);
    return a.available ? a : null;
  }

  bool get _field => widget.area == FieldGarden.view;

  /// 이 씬의 구역 모양 (졸업 정원은 게임 상태가 놓은 조각으로 만든다).
  AreaDef get _def =>
      _field ? (_fieldArea ??= game.fieldArea) : Garden.areaAt(widget.area);

  /// 졸업 정원 모양은 부를 때마다 새로 만들어진다: 한 프레임에 한 번만 (D-403).
  AreaDef? _fieldArea;

  /// 아직 안 세운 랜드마크 자리를 '세우기' 로 보여 줄지.
  bool get _landmarkGhost =>
      !_field &&
      _landmarkArt == null &&
      widget.showEmptySlots &&
      widget.onLandmarkTap != null &&
      game.landmarkOpen(widget.area) &&
      game.landmarkLevel(widget.area) == 0 &&
      Art.landmark(widget.area, 1).available;

  /// 랜드마크 바닥 근처 (친구 · 부탁 자리가 들어가지 않는 곳).
  bool _inLandmark(Offset p) {
    if (_landmarkArt == null && !_landmarkGhost) return false;
    final a = _def;
    return (p.dx - a.landmarkX).abs() < 0.13 &&
        p.dy > a.landmarkY - 0.12 &&
        p.dy < a.landmarkY + 0.08;
  }

  int? _walkArea;

  /// 같은 입력이면 지난 프레임의 위젯을 그대로 (D-108): 친구가 걷느라 매 프레임 다시 그려도
  /// 배경 · 장식처럼 가만히 있는 것은 새로 만들지 않는다.
  final Map<String, (Object?, Widget)> _memo = {};

  Widget _cache(String key, Object? sig, Widget Function() make) {
    final hit = _memo[key];
    if (hit != null && hit.$1 == sig) return hit.$2;
    final w = make();
    _memo[key] = (sig, w);
    return w;
  }

  /// 지금 정원에 나와 있는 친구 (순서는 [GameState.gardenFriends]). 매 프레임 다시 고르지 않는다.
  Set<String> _shown = {};
  double _shownAt = -1;
  Set<String> _shownFriends({required bool entered}) {
    if (entered || _shownAt < 0 || _t - _shownAt >= 0.5) {
      _shownAt = _t;
      _shown = game.gardenFriends(
        _def,
        widget.party ? partyFriends : GardenScene.maxFriends,
      );
      if (widget.party) _shown = _shown.take(partyFriends).toSet();
    }
    if (_thanks.isNotEmpty) return {..._shown, ..._thanks.keys};
    return _shown;
  }

  /// 부탁을 든 친구가 자기 자리에서 서성이는 범위 (씬 대비).
  static const double _orderRoam = 0.05;

  /// 자리 [spot] 근처의 걸을 수 있는 한 점.
  Offset _nearSpot(Offset spot) {
    final zones = _def.walk;
    final p = Offset(
      spot.dx + (_rng.nextDouble() * 2 - 1) * _orderRoam,
      spot.dy + (_rng.nextDouble() * 2 - 1) * _orderRoam * 0.5,
    );
    if (_inLandmark(p)) return spot;
    for (final z in zones) {
      if (p.dx >= z.x0 && p.dx <= z.x1 && p.dy >= z.y0 && p.dy <= z.y1) {
        return p;
      }
    }
    return spot;
  }

  /// 부탁을 든 친구가 서 있을 자리: 부탁 순서대로 왼쪽 · 가운데 · 오른쪽에 고르게 (말풍선이 겹치지 않게).
  /// 걸을 수 있는 땅 안에서 그 x 에 가장 가까운 곳, 높이는 땅 위쪽 1/3 (말풍선이 화면 위로 넘치지 않게 조금 아래).
  Map<String, Offset> _orderSpots() {
    final ids = [
      for (final o in game.orders)
        if (_walkers.containsKey(o.friendId) && !game.tripAway(o.friendId))
          o.friendId,
    ];
    final zones = _def.walk;
    final n = ids.length;
    final out = <String, Offset>{};
    for (var k = 0; k < n; k++) {
      final x = 0.18 + 0.64 * (n == 1 ? 0.5 : k / (n - 1));
      WalkZone best = zones.first;
      var bd = double.infinity;
      for (final z in zones) {
        final d = x < z.x0 ? z.x0 - x : (x > z.x1 ? x - z.x1 : 0.0);
        if (d < bd) {
          bd = d;
          best = z;
        }
      }
      var spot = Offset(
        x.clamp(best.x0, best.x1).toDouble(),
        best.y0 + (best.y1 - best.y0) * (0.45 + 0.1 * (k % 2)),
      );
      if (_inLandmark(spot)) {
        final a = _def;
        spot = Offset(
          (spot.dx < a.landmarkX ? a.landmarkX - 0.13 : a.landmarkX + 0.13)
              .clamp(best.x0, best.x1)
              .toDouble(),
          spot.dy,
        );
      }
      out[ids[k]] = spot;
    }
    return out;
  }

  void _onTick(Duration elapsed) {
    // 120Hz 화면에서도 정원은 60번이면 넉넉하다
    if (_last != Duration.zero && (elapsed - _last).inMicroseconds < 12000) {
      return;
    }
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _last = elapsed;
    _fieldArea = null;
    _t += dt;

    // 구역을 넘기면 친구들을 그 구역의 땅 위로 옮긴다
    final entered = _walkArea != widget.area;
    if (entered) {
      _walkArea = widget.area;
      for (final w in _walkers.values) {
        w.pos = _randomSpot();
        w.target = _randomSpot();
      }
    }
    final shown = _shownFriends(entered: entered);
    for (final id in shown) {
      if (!_walkers.containsKey(id)) _warm(id);
      _walkers.putIfAbsent(
        id,
        () => _Walker(_randomSpot(), _randomSpot(), _rng.nextDouble() * 2),
      );
    }
    _walkers.removeWhere((id, _) => !shown.contains(id));

    _thanks.removeWhere((_, v) => _t > v.to);
    for (final e in _thanks.entries) {
      final w = _walkers[e.key];
      if (w == null) continue;
      w.pauseLeft = max(w.pauseLeft, 0.2);
      // 받는 순간 한 번, 조금 뒤 한 번 더 깡충
      final k = _t - e.value.from;
      if (k >= 0 && w.happyLeft <= 0 && k < 0.9) w.happyLeft = 0.6;
    }
    if (widget.party) {
      // 앞줄에 나란히 (장식에 가려지지 않게)
      final ids = _walkers.keys.toList();
      for (var i = 0; i < ids.length; i++) {
        final n = ids.length;
        final w = _walkers[ids[i]]!;
        final spot = Offset(0.5 + (i - (n - 1) / 2) * min(0.2, 0.7 / n), 0.955);
        // 되감기: 장식이 다 놓일 때까지 화면 밖에 있다가 양옆에서 깡충깡충 달려온다
        final k = _bloomDone
            ? Curves.easeOutCubic.transform(
                ((_t - _bloomAt - i * 0.07) / 0.55).clamp(0.0, 1.0),
              )
            : 0.0;
        final left = spot.dx < 0.5;
        w.pos = Offset.lerp(
          Offset(left ? -0.35 : 1.35, spot.dy),
          spot,
          widget.bloom == null ? 1 : k,
        )!;
        w.target = w.pos;
        w.pauseLeft = 1;
        w.facingRight = left;
      }
    }
    if (widget.party && _bloomDone && _t - _bloomAt > 0.5) {
      final ids = _walkers.keys.toList();
      for (var i = 0; i < ids.length; i++) {
        final w = _walkers[ids[i]]!;
        // 0.18초씩 어긋나 번갈아 뛴다
        final k = (_t - _bloomAt - 0.5 - i * 0.18) % 1.7;
        if (_t - _bloomAt - 0.5 > i * 0.18 && k < 0.05 && w.happyLeft <= 0) {
          w.happyLeft = 0.6;
        }
      }
    }

    _lifeTimer -= dt;
    if (_lifeTimer <= 0) {
      // 친구가 많아도 시끄럽지 않게: 15~30초에 한 번, 누가 말하는 중이면 건너뛴다
      _lifeTimer = 15 + _rng.nextDouble() * 15;
      final talking = _walkers.values.any(
        (w) => w.speechLeft > 0 || w.replyTo != null,
      );
      if (!talking) _randomLife();
    }
    for (final e in _walkers.entries) {
      final w = e.value;
      if (w.replyTo != null) {
        w.replyIn -= dt;
        if (w.replyIn <= 0) {
          _speak(e.key, pick(e.key, 'chatB', 3), hop: true);
          w.replyTo = null;
        }
      }
    }

    // 부탁을 든 친구는 정해진 자리로 가서 기다린다
    // (자리 근처에서는 조금씩 서성이며 쉰다: 말풍선이 따라다녀도 겹치지 않을 만큼만)
    final spots = _orderSpots();
    for (final e in spots.entries) {
      final w = _walkers[e.key]!;
      // 정원을 막 열었거나 넘겼을 때는 처음부터 제자리에 (걸어오는 몇 초 동안 말풍선이 서로 가렸다, D-328)
      if (entered) w.pos = e.value;
      if ((w.target - e.value).distance > _orderRoam * 1.5) w.target = e.value;
      w.visitingDecor = null;
    }
    final dbg = GardenScene.debugSpeech;
    if (dbg != null) {
      for (final e in dbg.entries) {
        final w = _walkers[e.key];
        if (w == null) continue;
        w
          ..pos = e.value.$1
          ..target = e.value.$1
          ..pauseLeft = 999
          ..speechLeft = 999
          ..say = e.value.$2;
      }
    }
    for (final e in _walkers.entries) {
      final w = e.value;
      final waiting = spots.containsKey(e.key);
      w.happyLeft = max(0, w.happyLeft - dt);
      w.speechLeft = max(0, w.speechLeft - dt);
      w.poseLeft = max(0, w.poseLeft - dt);
      if (w.poseLeft <= 0) w.pose = null;
      if (w.pauseLeft > 0 || w.happyLeft > 0) {
        w.pauseLeft = max(0, w.pauseLeft - dt);
        continue;
      }
      final d = w.target - w.pos;
      final dist = d.distance;
      if (dist < 0.01 && waiting) {
        // 자리 근처에서 잠깐 쉬었다가 (가만히 서서) 가까운 곳으로 몇 걸음
        w.pauseLeft = 2.5 + _rng.nextDouble() * 4;
        w.target = _nearSpot(spots[e.key]!);
        w.facingRight = w.pos.dx < 0.5;
        continue;
      }
      if (dist < 0.01) {
        w.pauseLeft = 1 + _rng.nextDouble() * 3.5;
        w.target = _randomSpot();
        final decor = w.visitingDecor;
        if (decor != null) {
          w.visitingDecor = null;
          w.pauseLeft = 3;
          w.say = _shared(e.key, 'decor.${_rng.nextInt(2)}', {'decor': decor});
          w.speechLeft = 3;
          w.happyLeft = 0.6;
        }
      } else {
        w.pos += d / dist * min(dist, _speed * dt);
        w.facingRight = d.dx > 0;
      }
    }

    for (final f in _floats) {
      f.age += dt;
    }
    _floats.removeWhere((f) => f.age > 1.2);
    _justPlaced.removeWhere((_, at) => _t - at > placedShow);

    _updateVisitor(dt);
    _clock.beat(_t);
    if (_t - _baseAt >= 0.5) setState(() {});
  }

  // ---------------------------------------------------------------- 대사 · 행동

  double _lifeTimer = 4;

  /// 함께 쓰는 대사 (line.*). 존댓말 친구는 존댓말 한 벌에서 (D-342).
  String _shared(String id, String key, [Map<String, Object?> p = const {}]) =>
      tr(Friends.polite.contains(id) ? 'lineP.$key' : 'line.$key', p);
  String pick(String id, String key, int n) =>
      _shared(id, '$key.${_rng.nextInt(n)}');

  /// 친구 대사 하나: 성격 대사 위주, 가끔 시간대 · 물 · 계절 대사.
  String _lineFor(String id) {
    final w = _walkers[id];
    final area = _def;
    final inWater =
        w != null && area.water.any((z) => z.contains(w.pos.dx, w.pos.dy));
    final r = _rng.nextDouble();
    if (eventBubble(_def.id, id, game.eventStorySeen) case final said?
        when _rng.nextBool()) {
      return said;
    }
    if (inWater && r < 0.5) return pick(id, 'water', 2);
    if (r < 0.25) {
      final h = DateTime.now().hour;
      final part = h < 11
          ? 'morning'
          : h < 17
          ? 'day'
          : h < 21
          ? 'evening'
          : 'night';
      return pick(id, part, 2);
    }
    final key = 'friend.$id.line.${_rng.nextInt(6)}';
    final t = tr(key);
    return t == key ? friendLine(id) : t;
  }

  /// 깡충 뛰는 그림을 미리 불러 둔다 (처음 뛸 때 그림이 잠깐 사라지지 않게).
  void _warm(String id) {
    final a = Art.friend(
      Friends.byId(id),
      happy: true,
      outfit: game.outfitOf(id),
    );
    if (a.available) precacheImage(AssetImage(a.path), context);
  }

  void _speak(String id, String text, {bool hop = false}) {
    final w = _walkers[id];
    if (w == null) return;
    w.say = text;
    w.speechLeft = 3.2;
    if (hop) w.happyLeft = 0.6;
  }

  /// 몇 초마다 한 가지: 혼잣말 · 둘이 대화 · 장식 구경 · 깡충.
  void _randomLife() {
    if (_walkers.isEmpty) return;
    // 자는 친구는 건드리지 않는다
    final waiting = _orderSpots();
    final ids = [
      for (final e in _walkers.entries)
        if (e.value.pose != 'sleep' && !waiting.containsKey(e.key)) e.key,
    ]..shuffle(_rng);
    if (ids.isEmpty) return;
    final a = ids.first;
    final r = _rng.nextDouble();
    final h = DateTime.now().hour;
    final night = h >= 21 || h < 6;
    if (night && r < 0.3) {
      // 밤에는 꾸벅꾸벅 존다 (탭하면 깬다)
      final w = _walkers[a]!;
      w.pauseLeft = 10 + _rng.nextDouble() * 8;
      w.pose = 'sleep';
      w.poseLeft = w.pauseLeft;
      // 졸기 그림에 Zzz 가 그려져 있으면 말풍선은 띄우지 않는다
      if (Art.friendPose(Friends.byId(a), 'sleep') == null) {
        w.say = 'Zzz…';
        w.speechLeft = 2.5;
      }
      return;
    }
    if (r < 0.25) {
      _speak(a, _lineFor(a));
    } else if (r < 0.4 && ids.length >= 2) {
      // 가장 가까운 친구에게 말 걸기 → 상대가 잠시 뒤 대답
      final wa = _walkers[a]!;
      final b =
          (ids.skip(1).toList()..sort(
                (x, y) => (_walkers[x]!.pos - wa.pos).distance.compareTo(
                  (_walkers[y]!.pos - wa.pos).distance,
                ),
              ))
              .first;
      final wb = _walkers[b]!;
      wa.facingRight = wb.pos.dx > wa.pos.dx;
      wb.facingRight = wa.pos.dx > wb.pos.dx;
      wa.pauseLeft = 3;
      wb.pauseLeft = 3;
      wa.pose = 'wave';
      wa.poseLeft = 1.4;
      _speak(
        a,
        _shared(a, 'chatA.${_rng.nextInt(3)}', {'name': friendName(b)}),
      );
      wb.replyTo = a;
      wb.replyIn = 1.3;
    } else if (r < 0.6 && widget.area == game.currentArea) {
      // 놓인 장식 하나를 구경하러 간다
      final area = _def;
      final placed = [
        for (var i = 0; i < area.decor.length; i++)
          if (game.isPlaced(widget.area, i)) i,
      ];
      if (placed.isEmpty) return _speak(a, _lineFor(a));
      final d = area.decor[placed[_rng.nextInt(placed.length)]];
      final w = _walkers[a]!;
      w.target = Offset(
        (d.x + (_rng.nextBool() ? 0.07 : -0.07)).clamp(0.05, 0.95),
        (d.y + 0.05).clamp(0.1, 0.95),
      );
      w.pauseLeft = 0;
      w.visitingDecor = decorName(d);
    } else {
      _walkers[a]!.happyLeft = 0.6; // 기분 좋아서 깡충
    }
  }

  /// 부탁을 들어준 친구는 깡충 뛰며 고맙다고 한다.
  void _onGameEvent(GameEvent e) {
    if (e is OrderDeliveredEvent && mounted) {
      final home = widget.onOrderTap != null;
      _speak(
        e.friendId,
        tr('friend.${e.friendId}.thanks.${_rng.nextInt(2)}'),
        hop: !home,
      );
      if (home) {
        _thanks[e.friendId] = (
          from: _t + thanksDelay,
          to: _t + thanksDelay + thanksFor,
          gain:
              '[[coin]]+${fmt(e.coins)}${e.affectionUp ? '  [[heart]]+1' : ''}',
        );
        for (final o in game.orders) {
          _orderBorn.putIfAbsent(o.id, () => _t + thanksDelay + thanksFor);
        }
        if (_orderBorn.length > 40) {
          final ids = {for (final o in game.orders) o.id};
          _orderBorn.removeWhere((id, _) => !ids.contains(id));
        }
      }
    }
    final placed = switch (e) {
      DecorPlacedEvent(:final area, :final slot) => (area, [slot]),
      EventDecorEvent(:final garden, :final slot) => (garden.view, [slot]),
      DecorBulkEvent(:final area, :final slots) => (area, slots),
      _ => null,
    };
    if (placed != null && mounted) {
      // 정원 창이 다른 구역을 보고 있다가 넘어오는 중일 수도 있어 다음 프레임에 확인
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || widget.area != placed.$1) return;
        for (final i in placed.$2) {
          _justPlaced[i] = _t;
        }
      });
    }
  }

  void _tapFriend(String id, Offset at) {
    final w = _walkers[id];
    final coins = game.tapFriend(id);
    if (w != null) {
      w.pose = null;
      w.poseLeft = 0;
      w.pauseLeft = 0;
      w.happyLeft = 0.6;
      w.say = _lineFor(id);
      w.speechLeft = 3;
    }
    _floats.add(
      _Float(at, coins == null ? '[[heart]]' : '[[heart]] +${fmt(coins)}'),
    );
  }

  @override
  Widget build(BuildContext context) {
    _baseAt = _t;
    _fieldArea = null;
    final area = _def;
    return LayoutBuilder(
      builder: (context, c) {
        // 배경 비율(3:2) 그대로의 캔버스가 상자를 덮게 놓는다. 배경 · 장식 · 친구 좌표가 모두
        // 같은 캔버스 기준이라 상자 모양이 바뀌어도 서로 어긋나거나 배경만 잘리지 않는다.
        final cw = max(c.maxWidth, c.maxHeight * GardenScene.aspect);
        final canvas = Size(cw, cw / GardenScene.aspect);
        final left = (c.maxWidth - canvas.width) / 2;
        final top = (c.maxHeight - canvas.height) * widget.focusY;
        final seen = Rect.fromLTWH(-left, -top, c.maxWidth, c.maxHeight);
        // 매 프레임 움직이는 층: 정원 시계만 듣고 그 층만 다시 만든다
        Widget moving(
          List<Widget> Function() make, {
          Clip clip = Clip.hardEdge,
        }) => Positioned.fill(
          child: RepaintBoundary(
            child: ListenableBuilder(
              listenable: _clock,
              builder: (_, _) => Stack(clipBehavior: clip, children: make()),
            ),
          ),
        );
        return ClipRRect(
          borderRadius: BorderRadius.circular(widget.radius),
          child: Stack(
            children: [
              Positioned(
                left: left,
                top: top,
                width: canvas.width,
                height: canvas.height,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: RepaintBoundary(
                        child: _cache(
                          'bg',
                          // 졸업 정원은 모양을 매번 새로 만들어 그림 이름으로 (같은 배경이면 다시 그리지 않게)
                          (_field ? area.id : area, _nightTwinkle(area)),
                          () => _BackgroundLayer(
                            area: area,
                            t: _nightTwinkle(area),
                          ),
                        ),
                      ),
                    ),
                    // 시간대 · 날씨: 배경에만 색 · 빛 (빈 자리 표시부터는 그대로)
                    if (_sky case final sky?)
                      Positioned.fill(
                        child: RepaintBoundary(
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter: SkyGround(
                                sky,
                                _skyTime,
                                nightArt: _nightArt(area),
                                clock: _clock,
                              ),
                            ),
                          ),
                        ),
                      ),
                    // 빈 장식 자리: 땅에 그린 표식이라 캐릭터 · 장식보다 아래 (캐릭터를 가리지 않는다)
                    if (widget.showEmptySlots)
                      Positioned.fill(
                        child: RepaintBoundary(
                          child: IgnorePointer(
                            child: Stack(
                              children: _markerLayer(area, canvas, seen),
                            ),
                          ),
                        ),
                      ),
                    // 정원 배경 효과 (D-435): 먼 것은 장식 뒤, 가까운 것은 앞. 계절 효과와 함께 보인다
                    if (game.stageFxOn(widget.area))
                      Positioned.fill(
                        child: RepaintBoundary(
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter: StageFxPainter(
                                _clock,
                                () => _clock.t,
                                area.id,
                                front: false,
                              ),
                            ),
                          ),
                        ),
                      ),
                    _tinted(moving(() => _worldLayer(_def, canvas))),
                    // 비 · 눈 · 반딧불: 장식 · 친구 위, 누르는 것들 아래
                    if (_sky case final sky?)
                      Positioned.fill(
                        child: RepaintBoundary(
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter: SkyAir(
                                sky,
                                _skyTime,
                                nightArt: _nightArt(area),
                                season: _seasonShown,
                                clock: _clock,
                              ),
                            ),
                          ),
                        ),
                      ),
                    // 빈 자리 탭 영역: 보이지 않는 층 (표식을 눌렀는데 캐릭터가 가로채지 않게)
                    if (widget.showEmptySlots)
                      Positioned.fill(
                        child: Stack(children: _markerHits(area, canvas, seen)),
                      ),
                    if (game.stageFxOn(widget.area))
                      Positioned.fill(
                        child: RepaintBoundary(
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter: StageFxPainter(
                                _clock,
                                () => _clock.t,
                                area.id,
                                front: true,
                              ),
                            ),
                          ),
                        ),
                      ),
                    // 말풍선 아래에 (빗방울 · 별똥별이 글자를 가리지 않게)
                    // 정원 효과: 계절 세트 풍경(그 구역, 진하게)이 우선, 아니면 새싹 정원 패키지의 옅은 계절 효과
                    if (game.landscapeOf(widget.area) != null ||
                        game.effectOn != null)
                      Positioned.fill(
                        child: RepaintBoundary(
                          child: IgnorePointer(
                            child: CustomPaint(
                              painter:
                                  const {
                                    'rain',
                                    'rainbow',
                                    'meteor',
                                  }.contains(game.effectOn)
                                  ? EventFxPainter(
                                      _clock,
                                      () => _clock.t,
                                      game.effectOn!,
                                    )
                                  : switch (game.landscapeOf(widget.area)) {
                                      final st? => _SeasonPainter(
                                        clock: _clock,
                                        season: Garden.seasonIndexOf(st),
                                        intense: true,
                                        night:
                                            Color(area.sky).computeLuminance() <
                                            0.2,
                                        particles: _seasonParticles(
                                          Garden.seasonIndexOf(st),
                                        ),
                                        mapleOnly: _ginkgoOn,
                                      ),
                                      null when game.effectOn == 'camp' =>
                                        _SeasonPainter(
                                          clock: _clock,
                                          season: 2,
                                          intense: true,
                                          particles: _seasonParticles(2),
                                          mapleOnly: _ginkgoOn,
                                        ),
                                      null => _SeasonPainter(
                                        clock: _clock,
                                        season: _SeasonPainter.seasonOfMonth(
                                          Season.month,
                                        ),
                                        particles: _seasonParticles(
                                          _SeasonPainter.seasonOfMonth(
                                            Season.month,
                                          ),
                                        ),
                                        mapleOnly: _ginkgoOn,
                                      ),
                                    },
                            ),
                          ),
                        ),
                      ),
                    Positioned.fill(
                      child: RepaintBoundary(
                        child: IgnorePointer(
                          child: ListenableBuilder(
                            listenable: _clock,
                            builder: (_, _) {
                              final fx = _fxLayer(canvas, seen);
                              return fx.isEmpty
                                  ? const SizedBox.shrink()
                                  : Stack(children: fx);
                            },
                          ),
                        ),
                      ),
                    ),
                    if (widget.onOrderTap != null)
                      moving(() => _orderLayer(canvas, seen), clip: Clip.none),
                  ],
                ),
              ),
              ...widget.overlay,
            ],
          ),
        );
      },
    );
  }

  bool get _ginkgoOn => _def.id == 'orchard' && game.stageFxOn(widget.area);

  double _skyTime() => (_clock.t / 12) % 1;

  /// 이 정원에 지금 보일 하늘 (D-274). 시계 · 날짜로만 정해져 매 프레임 계산해도 가볍다.
  Sky? get _sky =>
      GardenScene.debugSky ??
      (GardenScene.skyOn ? game.skyFor(widget.area) : null);

  bool _nightArt(AreaDef a) =>
      SkyClock.nightAreas.contains(a.id) ||
      Color(a.sky).computeLuminance() < 0.2;

  /// 지금 정원에 계절 효과가 보이면 그 계절 (0봄 1여름 2가을 3겨울), 없으면 null.
  int? get _seasonShown {
    if (_field) return null;
    if (game.landscapeOf(widget.area) case final st?) {
      return Garden.seasonIndexOf(st);
    }
    return switch (game.effectOn) {
      Starter.effect => _SeasonPainter.seasonOfMonth(Season.month),
      'camp' => 2, // 단풍잎
      _ => null, // 비 · 비눗방울 · 별똥별은 계절과 상관없다
    };
  }

  /// 비 · 눈이 오는 동안 계절 효과의 날리는 것은 쉰다 (배경은 그대로).
  /// 겨울 계절 효과에 눈이 오면 계절 눈송이를 그대로 쓰고 조금 늘린다.
  double _seasonParticles(int season) => switch (_sky) {
    Sky.rain => 0,
    Sky.snow => season == 3 ? 1.5 : 0,
    _ => 1,
  };

  /// 장식 · 친구도 배경과 같은 빛을 받게 (안 그러면 붕 떠 보인다).
  /// 층 전체를 물들이면 매 프레임 정원만 한 임시 그림이 하나 더 생긴다: 그림마다 물들인다 (D-403)
  Widget _tinted(Widget child) {
    final sky = _sky;
    return ArtTint(
      color: sky == null || _nightArt(_def) ? null : skyTint(sky),
      child: child,
    );
  }

  // 밤 구역의 별 반짝임만 배경을 다시 그리게 한다 (낮 구역은 상수 → 다시 그리지 않음).
  double _nightTwinkle(AreaDef a) =>
      Color(a.sky).computeLuminance() < 0.2 ? (_t * 2).floorToDouble() : 0;

  // ---------------------------------------------------------------- L1 월드

  /// 가로 위치: 가장자리 7% 안으로만 당긴다 (둥근 테두리에 장식 · 친구가 잘리지 않게,
  /// 가운데 장식은 배경 그림과의 자리가 그대로).
  static double gx(double x, double width) =>
      x.clamp(0.08, 0.92).toDouble() * width;

  List<Widget> _worldLayer(AreaDef area, Size s) {
    final unit = min(s.width, s.height * 1.6);
    Offset px(double x, double y) => Offset(gx(x, s.width), y * s.height);
    final layers = <({double y, Widget child})>[];

    // 랜드마크 (D-048): 구역 가운데 큰 조형물, 바닥 높이로 다른 것들과 앞뒤를 정한다
    final lm = _landmarkArt;
    if (lm != null &&
        (widget.bloom == null || widget.bloom!.value > _bloomOrder.length)) {
      final h =
          unit * GardenScene.decorK * Landmarks.scale * area.landmarkScale;
      final p = px(area.landmarkX, area.landmarkY);
      layers.add((
        y: p.dy,
        child: _cache(
          'landmark',
          (widget.area, lm.path, h, p, widget.onLandmarkTap == null),
          () => Positioned(
            key: ValueKey('landmark-${widget.area}'),
            left: p.dx - h * 0.6,
            top: p.dy - h,
            width: h * 1.2,
            height: h,
            child: GestureDetector(
              onTap: widget.onLandmarkTap == null
                  ? null
                  : () => widget.onLandmarkTap!(widget.area),
              // 다른 장식처럼 구역을 넘기거나 모습 단계가 바뀌면 '퐁' 하고 나타난다
              child: TweenAnimationBuilder<double>(
                key: ValueKey('landmark-pop-${widget.area}-${lm.path}'),
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 600),
                curve: Curves.elasticOut,
                builder: (_, v, ch) => Transform.scale(
                  scale: v,
                  alignment: Alignment.bottomCenter,
                  child: ch,
                ),
                child: Builder(
                  builder: (context) => Image.asset(
                    lm.path,
                    fit: BoxFit.contain,
                    alignment: Alignment.bottomCenter,
                    color: ArtTint.of(context),
                    colorBlendMode: BlendMode.modulate,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ));
    }

    // 정원 등불 (D-414): 정원 패스를 쓰는 동안. 장식보다 작게 · 가장자리에
    if (game.lampOn && !_field) {
      final (lamp, lx, ly) = PassLamp.of(area.id);
      final p = px(lx, ly);
      final h = unit * GardenScene.decorK * 0.58;
      layers.add((
        y: p.dy,
        child: _cache('lamp', (lamp, area.id, p, h), () => _lamp(lamp, p, h)),
      ));
    }

    // 내일 열리는 선물 상자: 장식 자리와 겹치지 않는 앞쪽 가장자리에 작게
    if (widget.onGiftBox != null &&
        game.giftBoxShown &&
        widget.area == game.currentArea &&
        !_field) {
      final (bx, by) = GiftBox.spotOf(area.id);
      final p = px(bx, by);
      final sz = unit * GardenScene.decorK * 0.72;
      final ready = game.giftBoxMail != null;
      layers.add((
        y: p.dy,
        child: Positioned(
          key: const ValueKey('gift-box'),
          left: p.dx - 60,
          top: p.dy - sz - 26,
          width: 120,
          height: sz + 26,
          child: GiftBox(
            key: ValueKey('gift-box-${game.giftBoxMail?.id}'),
            size: sz,
            ready: ready,
            // 연못: 통나무 의자를 놓기 전에는 다리 값을 가리지 않게
            side: area.id == 'pond' && !game.isPlaced(widget.area, 5),
            onTap: widget.onGiftBox!,
          ),
        ),
      ));
    }

    for (var i = 0; i < area.decor.length; i++) {
      final d = area.decor[i];
      final sz = unit * GardenScene.decorK * d.scale;
      // 크기를 바꿔도 바닥 자리는 그대로 (D-386)
      final p =
          px(d.x, d.y) -
          Offset(0, unit * GardenScene.decorK * 0.44 * (d.scale - 1));
      if (!game.isPlaced(widget.area, i) || !_bloomed(i)) continue;
      final style = game.styleOf(widget.area, i);
      final tappable = widget.area == game.currentArea || _field;
      final bed = game.bedOf(widget.area, i);
      layers.add((
        // 정렬 기준 = 바닥에 닿는 높이 (그림 아래 여백 6% 반영)
        y: p.dy + sz * 0.44,
        child: _cache('decor-${widget.area}-$i', (
          d.id,
          style,
          sz,
          p,
          tappable,
          bed,
        ), () => _decor(i, d, style, sz, p, tappable, bed)),
      ));
    }

    for (final e in _walkers.entries) {
      final f = Friends.byId(e.key);
      final wk = e.value;
      final p = px(wk.pos.dx, wk.pos.dy);
      final sz = unit * GardenScene.friendK * (widget.party ? partyScale : 1);
      final walking = wk.pauseLeft <= 0 && wk.happyLeft <= 0;
      final inWater =
          !widget.party &&
          area.water.any((w) => w.contains(wk.pos.dx, wk.pos.dy));
      // 물속에서는 통통 뛰지 않고 살랑살랑 떠 있는다
      final bob = inWater
          ? sin(_t * 3 + wk.pos.dx * 10) * sz * 0.025
          : walking
          ? -(sin(_t * 10).abs()) * sz * 0.12
          : 0.0;
      final outfit = game.outfitOf(f.id);
      // 자세 그림(졸기 · 인사)은 입은 의상의 것을 쓴다 (없으면 의상 기본 그림)
      final posed = wk.pose == null || wk.happyLeft > 0
          ? null
          : Art.friendPose(f, wk.pose!, outfit: outfit);
      final art =
          posed ?? Art.friend(f, happy: wk.happyLeft > 0, outfit: outfit);
      final gift =
          widget.onTripClaim != null && game.tripReadySlot(e.key) != null;
      final jump = wk.happyLeft > 0
          ? -sin((0.6 - wk.happyLeft) / 0.6 * pi) * sz * 0.4
          : 0.0;
      layers.add((
        y: p.dy + sz * 0.04, // 발 위치
        child: Positioned(
          key: ValueKey('friend-${e.key}'),
          left: p.dx - sz * 0.6,
          top: p.dy - sz + bob + jump,
          width: sz * 1.2,
          height: sz * 1.2,
          // 자리만 매 프레임 옮기고, 모습은 바뀔 때만 새로 만든다
          child: _cache(
            'friend-${e.key}',
            (art.path, wk.facingRight, sz, inWater, walking, gift, wk),
            () => _friend(
              e.key,
              wk,
              ArtImage(art, size: sz, flipX: wk.facingRight),
              s,
              sz,
              inWater: inWater,
              walking: walking,
              gift: gift,
            ),
          ),
        ),
      ));
    }

    if (game.visitorVisible && _vPos != null) {
      final p = px(_vPos!.dx, _vPos!.dy);
      final sz = unit * GardenScene.friendK;
      // 걸을 때만 종종걸음으로 살짝 들썩, 멈추면 숨쉬듯 아주 작게
      final bounce = _vWalking
          ? sin(_t * 9).abs() * sz * 0.05
          : (sin(_t * 2) + 1) * sz * 0.008;
      layers.add((
        y: p.dy, // 발 위치
        child: Positioned(
          key: const ValueKey('visitor'),
          left: p.dx - sz,
          top: p.dy - sz * 1.6 - bounce,
          width: sz * 2,
          height: sz * 1.9,
          child: _cache(
            'visitor',
            (_vLeft, _vWalking, _vPose, sz, game.guestId, game.guestTale),
            () => GestureDetector(
              onTap: () => widget.onVisitorTap(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 들려줄 이야기가 있으면 편지, 아니면 선물
                  ArtImage(
                    game.guestTale == null ? Art.gift : Art.icon('letter'),
                    size: sz * 0.55,
                  ),
                  Transform.flip(
                    flipX: !_vLeft,
                    child: ArtImage(
                      Art.guest(game.guestId, _vWalking ? 'walk' : _vPose),
                      size: sz,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ));
    }

    layers.sort((a, b) => a.y.compareTo(b.y));
    return [for (final l in layers) l.child];
  }

  Widget _friend(
    String id,
    _Walker wk,
    Widget image,
    Size s,
    double sz, {
    required bool inWater,
    required bool walking,
    required bool gift,
  }) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () {
      final slot = widget.onTripClaim == null ? null : game.tripReadySlot(id);
      if (slot != null) {
        widget.onTripClaim!(slot);
      } else {
        _tapFriend(
          id,
          Offset(gx(wk.pos.dx, s.width), wk.pos.dy * s.height - sz),
        );
      }
    },
    child: Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        ...inWater
            ? [
                // 물결 뒤쪽 반: 몸 뒤
                _splash(sz, wk, walking, front: false),
                // 물에 잠긴 모습: 몸 아래 28%를 수면에서 자른다
                SizedBox(
                  width: sz,
                  height: sz,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ClipRect(
                      child: Align(
                        alignment: Alignment.topCenter,
                        heightFactor: 0.72,
                        child: image,
                      ),
                    ),
                  ),
                ),
                // 물결 앞쪽 반 + 물방울: 몸 앞
                _splash(sz, wk, walking, front: true),
              ]
            : [
                Positioned(
                  // 그림자는 발 밑에 (그림 아래 여백 · 칸 여백만큼 올림)
                  bottom: sz * 0.12,
                  child: _Shadow(width: sz * 0.62),
                ),
                image,
              ],
        if (gift)
          Positioned(
            top: -sz * 0.42,
            child: ListenableBuilder(
              listenable: _clock,
              builder: (_, child) => Transform.translate(
                offset: Offset(0, sin(_clock.t * 3) * sz * 0.04),
                child: child,
              ),
              child: _TripGift(size: sz * 0.5),
            ),
          ),
      ],
    ),
  );

  Widget _decor(
    int i,
    DecorDef d,
    int style,
    double sz,
    Offset p,
    bool tappable,
    int bed,
  ) =>
      // 고정 키: 친구가 앞뒤로 지나가 그리는 순서가 바뀌어도 장식이 새로 '퐁' 튀어나오지 않게
      Positioned(
        key: ValueKey('decor-${widget.area}-$i'),
        left: p.dx - sz * 0.6,
        top: p.dy - sz * 0.6,
        width: sz * 1.2,
        height: sz * 1.2,
        // 놓은 장식을 누르면 디자인 화면 (D-063). 앞에 선 친구가 먼저 눌린다 (깊이 순서)
        child: BedRing(
          stage: bed,
          width: sz * 1.12,
          left: sz * 0.04,
          top: sz * 0.6528,
          child: GestureDetector(
            behavior: HitTestBehavior.deferToChild,
            onTap: tappable ? () => widget.onSlotTap(i) : null,
            child: Center(
              child: TweenAnimationBuilder<double>(
                key: ValueKey('decor-${widget.area}-$i'),
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 500),
                curve: Curves.elasticOut,
                builder: (_, v, ch) => Transform.scale(
                  scale: v,
                  alignment: Alignment.bottomCenter,
                  child: ch,
                ),
                child: ArtImage(Art.decor(d, style: style), size: sz),
              ),
            ),
          ),
        ),
      );

  Widget _lamp(int lamp, Offset p, double h) => Positioned(
    key: const ValueKey('pass-lamp'),
    left: p.dx - h,
    top: p.dy - h * 1.32,
    width: h * 2,
    height: h * 1.4,
    child: IgnorePointer(
      child: Stack(
        alignment: Alignment.bottomCenter,
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: -h * 0.3,
            height: h * 1.4,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [
                    Color(0x55FFF0A8),
                    Color(0x22FFE58A),
                    Color(0x00FFE58A),
                  ],
                  stops: [0, 0.45, 1],
                ),
              ),
            ),
          ),
          Image.asset(
            PassLamp.art(lamp),
            height: h * 1.12,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        ],
      ),
    ),
  );

  /// 수면 물결: 뒤쪽 반은 캐릭터 뒤, 앞쪽 반은 캐릭터 앞에 그려 물속에 선 것처럼 보이게 한다.
  Widget _splash(double sz, _Walker wk, bool walking, {required bool front}) =>
      Positioned(
        left: 0,
        right: 0,
        top: sz * 0.1 + sz * 0.72 - sz * 0.3,
        height: sz * 0.6,
        child: CustomPaint(
          painter: _SplashPainter(
            clock: _clock,
            wk: wk,
            moving: walking,
            front: front,
          ),
        ),
      );

  // ---------------------------------------------------------------- 빈 장식 자리
  // 장식이 놓일 바닥에 납작한 점선 타원 + 작은 비용 표 (땅 그림, 월드 아래).
  // 누르는 영역은 _markerHits 가 월드 위에 투명하게 따로 둔다.

  ({Offset c, double w}) _slotGeom(AreaDef area, int i, Size s) {
    final unit = min(s.width, s.height * 1.6);
    final d = area.decor[i];
    final sz = unit * GardenScene.decorK;
    // 장식 그림의 바닥 (월드 정렬 기준과 같은 높이)
    final w = sz * 0.95 * widget.markerScale;
    // 캔버스 아래 끝에 걸린 자리는 표가 잘리지 않게 안쪽으로 올린다
    final y = min(d.y * s.height + sz * 0.36, s.height - w * 0.2);
    return (c: Offset(gx(d.x, s.width), y), w: w);
  }

  /// 랜드마크 빈자리 (장식 빈자리와 같은 모양, 조금 크게).
  ({Offset c, double w})? _landmarkSlot(AreaDef area, Size s) {
    if (!_landmarkGhost) return null;
    final unit = min(s.width, s.height * 1.6);
    final w = unit * GardenScene.decorK * 1.5 * widget.markerScale;
    return (
      c: Offset(gx(area.landmarkX, s.width), area.landmarkY * s.height),
      w: w,
    );
  }

  /// 창 아래 모서리의 둥근 칸에 걸린 자리: 값 표를 그 칸 위까지 올릴 높이 (아니면 0).
  double _tagLift(({Offset c, double w}) g, Rect seen) {
    final k = widget.corners;
    if (k.isEmpty) return 0;
    // 값 표의 폭은 글자 수에 따라 달라 넉넉하게 잡는다
    final half = g.w * 0.62;
    if (g.c.dx - half >= seen.left + k.width &&
        g.c.dx + half <= seen.right - k.width) {
      return 0;
    }
    return max(0.0, g.c.dy + g.w * 0.08 - (seen.bottom - k.height));
  }

  List<Widget> _markerLayer(AreaDef area, Size s, Rect seen) {
    final out = <Widget>[];
    final ls = _landmarkSlot(area, s);
    if (ls != null) {
      final ok = game.canBuildLandmark(widget.area);
      out.add(
        Positioned(
          left: ls.c.dx - ls.w / 2,
          top: ls.c.dy - ls.w * 0.62,
          width: ls.w,
          height: ls.w * 0.8,
          child: Stack(
            // 비용표가 빈자리보다 넓으면 양 끝이 잘리던 것 (D-161)
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: ls.w * 0.36,
                child: CustomPaint(
                  painter: _PlotPainter(affordable: ok, clock: _clock),
                ),
              ),
              Positioned(
                bottom: ls.w * 0.1,
                child: _CostTag(
                  locked: false,
                  affordable: ok,
                  cost: game.landmarkBuildStars(widget.area),
                  size: ls.w * 0.18,
                  art: Art.landmark(widget.area, 1),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (!game.editable(widget.area)) return out;
    for (var i = 0; i < area.decor.length; i++) {
      if (game.isPlaced(widget.area, i)) continue;
      final g = _slotGeom(area, i, s);
      final affordable =
          game.canPlaceAt(widget.area, i) && !game.lockedAt(widget.area);
      out.add(
        Positioned(
          left: g.c.dx - g.w / 2,
          top: g.c.dy - g.w * 0.62,
          width: g.w,
          height: g.w * 0.8,
          child: Stack(
            // 비용표가 빈자리보다 넓으면 양 끝이 잘리던 것 (D-161)
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: g.w * 0.36,
                child: CustomPaint(
                  painter: _PlotPainter(affordable: affordable, clock: _clock),
                ),
              ),
              Positioned(
                bottom: g.w * 0.1 + _tagLift(g, seen),
                child: _CostTag(
                  locked: game.lockedAt(widget.area),
                  affordable: affordable,
                  cost: game.slotCost(widget.area, i),
                  size: g.w * 0.24,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return out;
  }

  List<Widget> _markerHits(AreaDef area, Size s, Rect seen) {
    final ls = _landmarkSlot(area, s);
    return [
      // 랜드마크 빈자리: 누르면 랜드마크 창 (그림 · 효과 · 별 값)
      if (ls != null)
        Positioned(
          left: ls.c.dx - ls.w / 2,
          top: ls.c.dy - ls.w * 0.45,
          width: ls.w,
          height: ls.w * 0.6,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () {
              // 바로 세우지 않고 무엇인지 먼저 보여 준다 (D-323: 이름도 모른 채 별 7개를 썼다)
              widget.onLandmarkTap?.call(widget.area);
            },
          ),
        ),
      if (game.editable(widget.area)) ..._decorHits(area, s, seen),
    ];
  }

  List<Widget> _decorHits(AreaDef area, Size s, Rect seen) {
    return [
      for (var i = 0; i < area.decor.length; i++)
        if (!game.isPlaced(widget.area, i))
          Builder(
            builder: (_) {
              final g = _slotGeom(area, i, s);
              // 비켜 올린 값 표를 눌러도 되게 위로 그만큼 늘린다
              final lift = _tagLift(g, seen);
              return Positioned(
                left: g.c.dx - g.w / 2,
                top: g.c.dy - g.w * 0.45 - lift,
                width: g.w,
                height: g.w * 0.6 + lift,
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () => widget.onSlotTap(i),
                ),
              );
            },
          ),
    ];
  }

  // ---------------------------------------------------------------- 부탁 말풍선

  List<Widget> _orderLayer(Size s, Rect visible) {
    _canvas = s;
    for (final o in game.orders) {
      _orderBorn.putIfAbsent(o.id, () => _t);
    }
    final unit = min(s.width, s.height * 1.6);
    final sz = unit * GardenScene.friendK;
    final multi = game.openBaskets.length > 1;
    // 높이는 그대로, 폭만 넓혀 보상 글씨(별 · 코인)가 작아지지 않게 (D-161)
    final bh = max(multi ? 74.0 : 66.0, unit * (multi ? 0.21 : 0.19)) * 0.6;
    final bw = bh / 0.6 * 1.3;
    // 1) 친구 머리 위 자리
    final items = <({int i, double fx, double cx, double top, bool below})>[];
    for (var i = 0; i < game.orders.length; i++) {
      // 여행 다녀온 친구는 선물만 (부탁은 곧 다른 친구에게 넘어간다, D-309)
      if (game.tripAway(game.orders[i].friendId)) continue;
      final wk = _walkers[game.orders[i].friendId];
      if (wk == null) continue;
      final p = Offset(gx(wk.pos.dx, s.width), wk.pos.dy * s.height);
      // 머리 위에 자리가 없으면(작은 홈 정원 창 윗가장자리) 아래로 밀어 친구를 덮지 말고
      // 발밑에 꼬리를 위로 달아 띄운다 (D-270, 첫 부탁 때 민트가 말풍선에 가려 안 보이던 것)
      final above = p.dy - sz - bh - 2;
      final minTop = visible.top + widget.orderTopInset + 2;
      final below = above < minTop && p.dy + 2 + bh * 1.22 <= visible.bottom;
      items.add((
        i: i,
        fx: p.dx,
        cx: p.dx,
        top: below
            ? p.dy + 2
            : above.clamp(minTop, max(minTop, visible.bottom - bh)),
        below: below,
      ));
    }
    // 2) 말풍선은 언제나 친구 머리 바로 위 (피하려고 옆으로 밀면 꼬리가 비틀려 어색하다).
    //    친구들이 서는 자리를 떨어뜨려 두어 거의 겹치지 않고, 조금 겹쳐도 그대로 둔다. 화면 밖으로만 안 나가게.
    final lo = visible.left + bw / 2 + 2, hi = visible.right - bw / 2 - 2;
    final cx = [for (final it in items) it.cx.clamp(lo, hi).toDouble()];
    final top = [for (final it in items) it.top.toDouble()];
    final out = <Widget>[];
    for (var k = 0; k < items.length; k++) {
      final i = items[k].i;
      final o = game.orders[i];
      final ready = game.canDeliver(i);
      final stars = game.orderGivesStars(o);
      final born = _t - (_orderBorn[o.id] ?? 0);
      if (born < 0) continue;
      final basket = multi ? Chains.basketIcon[game.basketOf(o.chain)] : null;
      final label = ready
          ? tr('order.deliverShort')
          : stars
          ? '[[star]]${game.orderShownStars(o)}'
          : '[[coin]]${fmt(game.orderCoins(o))}';
      // 걸을 때 소수점 끝자리가 흔들려도 같은 말풍선으로 본다
      final tailX =
          ((items[k].fx - (cx[k] - bw / 2)) / bw * 200).roundToDouble() / 200;
      final below = items[k].below;
      out.add(
        Positioned(
          key: ValueKey('order-$i'),
          left: cx[k] - bw / 2,
          top: top[k],
          width: bw,
          height: bh * 1.22,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => widget.onOrderTap!(i),
            child: Transform.scale(
              scale: Curves.easeOutBack.transform((born / 0.3).clamp(0.0, 1.0)),
              child: _cache(
                'order-$i',
                (
                  o.chain,
                  o.level,
                  basket,
                  label,
                  ready,
                  stars,
                  tailX,
                  below,
                  bh,
                ),
                () => _OrderBubble(
                  item: Art.item(o.chain, o.level),
                  // 바구니가 여럿이면 어느 바구니에서 나오는지
                  basket: basket == null ? null : Art.icon(basket),
                  label: label,
                  ready: ready,
                  dim: !stars && !ready,
                  tailX: tailX,
                  below: below,
                ),
              ),
            ),
          ),
        ),
      );
      if (ready && widget.onOrderSwap != null && game.canRaise(i)) {
        // 바로 전달하면 '더 많이!' 를 고를 수가 없다: 오른쪽 위 모서리에 작은 단추 (누르는 자리는 넉넉히)
        const hit = 42.0;
        out.add(
          Positioned(
            key: ValueKey('order-swap-$i'),
            left: cx[k] + bw / 2 - 14 - hit / 2,
            top: top[k] + (below ? bh * 0.22 : 0) - 4 - hit / 2,
            width: hit,
            height: hit,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => widget.onOrderSwap!(i),
              child: Center(child: _MoreBadge(beat: (sin(_t * 3.2) + 1) / 2)),
            ),
          ),
        );
      }
    }
    out.addAll(_thanksLayer(s, visible));
    // 첫 안내: 전달할 말풍선을 손장갑이 톡톡 (D-323). 말풍선 한가운데 아래를 가리킨다
    final hand = widget.coachOrder
        ? items.indexWhere((it) => game.canDeliver(it.i))
        : -1;
    if (hand >= 0) {
      final bob = (sin(_t * 5) + 1) / 2;
      final tip = CoachGlove.tip(false);
      out.add(
        Positioned(
          left: cx[hand] + bw * 0.4 - CoachGlove.size * tip.dx,
          top: top[hand] + bh * 0.6 + 8 * bob - CoachGlove.size * tip.dy,
          width: CoachGlove.size,
          height: CoachGlove.size,
          child: IgnorePointer(child: CoachGlove(pressed: bob < 0.3)),
        ),
      );
    }
    return out;
  }

  /// 부탁을 받은 친구의 짧은 인사 (D-344): 머리 위 말풍선 + 받은 코인이 떠오른다.
  List<Widget> _thanksLayer(Size s, Rect visible) {
    final unit = min(s.width, s.height * 1.6);
    final out = <Widget>[];
    for (final e in _thanks.entries) {
      final wk = _walkers[e.key];
      final k = _t - e.value.from;
      if (wk == null || k < 0) continue;
      final p = Offset(gx(wk.pos.dx, s.width), wk.pos.dy * s.height);
      final head = p.dy - unit * GardenScene.friendK * 1.05;
      const w = 168.0;
      final left = (p.dx - w / 2)
          .clamp(visible.left + 4, max(visible.left + 4, visible.right - w - 4))
          .toDouble();
      final bottom = head.clamp(
        visible.top + widget.orderTopInset + 40,
        visible.bottom - 8,
      );
      final show = Curves.easeOutBack.transform((k / 0.22).clamp(0.0, 1.0));
      final fade = ((thanksFor - k) / 0.2).clamp(0.0, 1.0);
      out.add(
        Positioned(
          left: left,
          bottom: s.height - bottom.toDouble(),
          width: w,
          child: Opacity(
            opacity: fade,
            child: Transform.scale(
              scale: show,
              alignment: Alignment((p.dx - left) / w * 2 - 1, 1),
              child: Align(
                alignment: Alignment(
                  ((p.dx - left) / w * 2 - 1).clamp(-1.0, 1.0).toDouble(),
                  1,
                ),
                heightFactor: 1,
                child: GardenBubble(text: wk.say, oneLine: true),
              ),
            ),
          ),
        ),
      );
      // 받은 코인 · 하트: 친구 옆에서 떠오른다
      out.add(
        Positioned(
          left: p.dx - 70,
          top: p.dy - 6 - 16 * Curves.easeOut.transform((k / 0.8).clamp(0, 1)),
          width: 140,
          child: Opacity(
            opacity: fade,
            child: IconText(
              e.value.gain,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                color: Colors.white,
                shadows: [
                  Shadow(color: Color(0xFF5A3A1E), blurRadius: 3),
                  Shadow(color: Color(0xFF5A3A1E), blurRadius: 3),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return out;
  }

  // ---------------------------------------------------------------- L3 이펙트

  /// [visible] = 캔버스 좌표로 본 실제 화면에 보이는 영역 (창이 캔버스 일부만 보여 줄 때 말풍선이 잘리지 않게).
  List<Widget> _fxLayer(Size s, Rect visible) {
    final out = <Widget>[];
    final unit = min(s.width, s.height * 1.6);
    for (final e in _walkers.entries) {
      final wk = e.value;
      if (wk.speechLeft <= 0) continue;
      // 홈 화면 정원 창(부탁 말풍선이 뜨는 곳)과 완성 사진에서는 잡담 말풍선을 띄우지 않는다
      if (widget.onOrderTap != null || widget.bloom != null) continue;
      final p = Offset(gx(wk.pos.dx, s.width), wk.pos.dy * s.height);
      // 창 테두리 · 둥근 모서리에 잘리지 않게 안쪽으로 여유를 둔다 (D-077)
      final left = (p.dx - 90)
          .clamp(visible.left + 16, max(visible.left + 16, visible.right - 196))
          .toDouble();
      // 말풍선 아래 끝(꼬리 끝)을 친구 머리 바로 위에 (D-135: 예전엔 머리보다 한참 위에 떴다).
      // 위에 자리가 없으면(화면 맨 위) 친구 발 아래로 뒤집어 꼬리가 위를 가리킨다.
      final head = p.dy - unit * GardenScene.friendK * 0.98;
      const room = 70.0;
      final below = head - room < visible.top + 8;
      final text = '${friendName(e.key)}: ${wk.say}';
      final bubble = GardenBubble(
        text: text,
        // 말풍선이 가장자리에서 밀려도 꼬리는 말하는 친구를 가리킨다
        tailX: p.dx - left,
        down: below,
      );
      out.add(
        below
            ? Positioned(
                left: left,
                top: min(p.dy + 2, max(visible.top + 8, visible.bottom - room)),
                width: 180,
                child: bubble,
              )
            : Positioned(
                left: left,
                bottom:
                    s.height -
                    head
                        .clamp(visible.top + room, visible.bottom - 8)
                        .toDouble(),
                width: 180,
                child: bubble,
              ),
      );
    }
    final one = _justPlaced.length == 1;
    for (final MapEntry(key: i, value: at) in _justPlaced.entries) {
      if (i >= _def.decor.length) continue;
      final d = _def.decor[i];
      final sz = unit * GardenScene.decorK;
      final c = Offset(gx(d.x, s.width), d.y * s.height);
      final k = ((_t - at) / placedShow).clamp(0.0, 1.0);
      out.add(
        Positioned(
          left: c.dx - sz,
          top: c.dy - sz,
          width: sz * 2,
          height: sz * 2,
          child: CustomPaint(painter: _PlacedPainter(k)),
        ),
      );
      if (!one || widget.party) continue;
      // 이름표: 장식 아래 (화면 밖으로 나가지 않게)
      const w = 170.0;
      out.add(
        Positioned(
          left: (c.dx - w / 2)
              .clamp(
                visible.left + 8,
                max(visible.left + 8, visible.right - w - 8),
              )
              .toDouble(),
          top: min(c.dy + sz * 0.5, visible.bottom - 54),
          width: w,
          child: Opacity(
            opacity: (k < 0.12 ? k / 0.12 : (1 - k) / 0.15).clamp(0.0, 1.0),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEF),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFF2B33D), width: 2),
                ),
                child: IconText(
                  tr('decorDone.sub', {
                    'name': decorName(d),
                    'n': EventGardens.isView(widget.area)
                        ? '${EventGardens.charm * 100}'
                        : (GameConfig.decorIncomeBonus * 100).round(),
                  }),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, height: 1.3),
                ),
              ),
            ),
          ),
        ),
      );
    }
    for (final f in _floats) {
      out.add(
        Positioned(
          left: f.pos.dx - 60,
          top: f.pos.dy - f.age * 40,
          width: 120,
          child: Opacity(
            opacity: (1.2 - f.age).clamp(0.0, 1.0),
            child: IconText(
              f.text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                color: Colors.white,
                shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
              ),
            ),
          ),
        ),
      );
    }
    return out;
  }
}

// ---------------------------------------------------------------- L0 배경

class _BackgroundLayer extends StatelessWidget {
  const _BackgroundLayer({required this.area, required this.t});
  final AreaDef area;
  final double t;

  @override
  Widget build(BuildContext context) {
    final bg = Art.areaBackground(area);
    if (bg.available) {
      return Image.asset(
        bg.path,
        fit: BoxFit.fill,
        filterQuality: FilterQuality.medium,
      );
    }
    final night = Color(area.sky).computeLuminance() < 0.2;
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth, h = c.maxHeight;
        return Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: Color(area.sky))),
            if (night)
              for (var i = 0; i < 12; i++)
                Positioned(
                  left: (i * 0.083 + 0.03) * w,
                  top: ((i * 37) % 23) / 100 * h,
                  child: Opacity(
                    opacity: 0.5 + 0.5 * sin(t + i).abs(),
                    child: const Text(
                      '✦',
                      style: TextStyle(color: Colors.white, fontSize: 10),
                    ),
                  ),
                ),
            Positioned(
              left: -w * 0.1,
              right: -w * 0.1,
              top: h * _GardenSceneState.groundTop,
              bottom: 0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Color(area.ground),
                  borderRadius: BorderRadius.vertical(
                    top: Radius.elliptical(w, h * 0.12),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 첨벙첨벙: 물결 2겹 + 걸을 때 튀는 물방울.
/// [front] 가 false 면 타원의 위쪽(먼 쪽) 반만, true 면 아래쪽(가까운 쪽) 반과 물방울만 그린다.
class _SplashPainter extends CustomPainter {
  _SplashPainter({
    required this.clock,
    required this.wk,
    required this.moving,
    required this.front,
  }) : super(repaint: clock);
  final _GardenClock clock;
  final _Walker wk;
  final bool moving;
  final bool front;

  @override
  void paint(Canvas canvas, Size size) {
    final t = clock.t + wk.pos.dx * 7;
    final c = Offset(size.width / 2, size.height / 2);
    final w = size.width;
    canvas.save();
    canvas.clipRect(
      front
          ? Rect.fromLTRB(-w, c.dy, w * 2, size.height * 2)
          : Rect.fromLTRB(-w, -size.height, w * 2, c.dy),
    );
    // 수면 테두리 (몸이 잘린 선을 부드럽게): 앞쪽만, 얇게
    if (front) {
      canvas.drawOval(
        Rect.fromCenter(center: c, width: w * 0.62, height: w * 0.13),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = const Color(0xCCE8F7FF),
      );
    }
    for (var k = 0; k < 2; k++) {
      final phase = (t * 0.7 + k * 0.5) % 1.0;
      final rw = w * (0.5 + 0.45 * phase);
      canvas.drawOval(
        Rect.fromCenter(center: c, width: rw, height: rw * 0.26),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Colors.white.withValues(alpha: 0.8 * (1 - phase)),
      );
    }
    canvas.restore();
    if (front && moving) {
      final drop = Paint()..color = const Color(0xCCBFE8FF);
      for (var i = 0; i < 3; i++) {
        final ph = (t * 2.2 + i / 3) % 1.0;
        final dx = (i - 1) * w * 0.22 + (i - 1) * w * 0.08 * ph;
        final dy = -sin(ph * pi) * size.height * 0.45;
        canvas.drawCircle(c + Offset(dx, dy), w * 0.025 * (1 - ph * 0.5), drop);
      }
    }
  }

  @override
  bool shouldRepaint(_SplashPainter old) =>
      old.wk != wk || old.moving != moving || old.front != front;
}

class _Shadow extends StatelessWidget {
  const _Shadow({required this.width});
  final double width;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: width * 0.22,
    decoration: BoxDecoration(
      color: Colors.black.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(width),
    ),
  );
}

class GardenBubble extends StatelessWidget {
  const GardenBubble({
    super.key,
    required this.text,
    this.tailX,
    this.down = false,
    this.oneLine = false,
    this.compact = false,
    this.size = 13,
  });
  final String text;

  /// 글자 크기 (정원 공개 장면은 조금 크게, D-359).
  final double size;

  /// 짧은 인사: 줄을 나누지 않는다 (길면 글씨를 조금 줄인다).
  final bool oneLine;

  /// 짧은 한마디: 문장마다 나누지 않고 넘칠 때만 두 줄로 (쪽지 창, D-369).
  final bool compact;

  /// 꼬리가 위로 (말풍선이 친구 아래에 있을 때).
  final bool down;

  /// 꼬리 끝의 가로 위치 (말풍선 왼쪽에서 px). 없으면 가운데.
  final double? tailX;

  static const double _tail = 9;

  // 몸통과 꼬리를 한 덩어리로 그린다 (D-134: 꼬리 그림을 따로 붙이면 작은 크기에서
  // 외곽선 굵기 · 회색 띠가 몸통과 어긋나 꼬리가 떨어져 보였다)
  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontSize: size, color: const Color(0xFF3A3A3A));
    return CustomPaint(
      painter: _SpeechPainter(tail: _tail, tailX: tailX, up: down),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          14,
          down ? 9 + _tail : 9,
          14,
          down ? 9 : 9 + _tail,
        ),
        // 말풍선 안도 같은 줄바꿈 규칙 (꾸미는 말로 줄이 끝나지 않게 · 고르게)
        child: oneLine
            ? FitLine.oneLine(text, textAlign: TextAlign.center, style: style)
            : ProseText(
                text,
                textAlign: TextAlign.center,
                style: style,
                compact: compact,
              ),
      ),
    );
  }
}

/// 친구 말풍선: 둥근 몸통 + 아래 가운데 꼬리, 갈색 외곽선 하나로 이어진다. 아래쪽에 옅은 그늘 띠.
class _SpeechPainter extends CustomPainter {
  const _SpeechPainter({required this.tail, this.tailX, this.up = false});
  final double tail;
  final double? tailX;

  /// 꼬리가 위쪽 (말풍선이 친구 아래).
  final bool up;

  @override
  void paint(Canvas canvas, Size size) {
    if (up) {
      // 위아래를 뒤집어 같은 모양으로 (그늘 띠는 아래에 남도록 뒤집은 뒤 다시 그린다)
      canvas.save();
      canvas.translate(0, size.height);
      canvas.scale(1, -1);
    }
    _paint(canvas, size);
    if (up) canvas.restore();
  }

  void _paint(Canvas canvas, Size size) {
    const inset = 1.6;
    final h = size.height - tail;
    final body = RRect.fromLTRBR(
      inset,
      inset,
      size.width - inset,
      h,
      const Radius.circular(13),
    );
    final tw = tail * 0.95;
    // 꼬리 밑동은 둥근 모서리 안쪽에서만, 꼬리 끝은 말하는 친구 쪽으로 기운다 (가장자리에서도 친구를 가리키게)
    final want = tailX ?? size.width / 2;
    final cx = want.clamp(14 + tw, size.width - 14 - tw).toDouble();
    final tip = want.clamp(6.0, size.width - 6).toDouble();
    final tailPath = Path()
      ..moveTo(cx - tw, h - 2)
      ..quadraticBezierTo(
        (cx - tw * 0.25 + tip) / 2,
        h + tail * 0.35,
        tip,
        size.height - inset,
      )
      ..quadraticBezierTo(
        (cx + tw * 0.25 + tip) / 2,
        h + tail * 0.35,
        cx + tw,
        h - 2,
      )
      ..close();
    final shape = Path.combine(
      PathOperation.union,
      Path()..addRRect(body),
      tailPath,
    );
    // 뒤집혀 있으면(꼬리가 위) 그림자 · 그늘 띠는 화면 기준 아래 = 이 좌표의 위쪽
    canvas.drawPath(
      shape.shift(Offset(0, up ? -2 : 2)),
      Paint()..color = const Color(0x2A000000),
    );
    canvas.drawPath(shape, Paint()..color = const Color(0xFFFFFDF8));
    final band = (h * 0.2).clamp(4.0, 8.0);
    canvas.save();
    canvas.clipPath(shape);
    canvas.drawRect(
      up
          ? Rect.fromLTRB(0, 0, size.width, inset + band)
          : Rect.fromLTRB(0, h - band, size.width, size.height),
      Paint()..color = const Color(0xFFECE9E3),
    );
    canvas.restore();
    canvas.drawPath(
      shape,
      Paint()
        ..color = const Color(0xFF5A3A22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_SpeechPainter o) =>
      o.tail != tail || o.tailX != tailX || o.up != up;
}

/// L3 오버레이에서 쓰는 구역 이름표.
String areaLabel(GameState game, int areaIndex) {
  final a = Garden.areaAt(areaIndex);
  final name = areaName(a);
  final icon = '[[area_${a.id}]]';
  if (areaIndex < game.currentArea) return '$icon $name [[check]]';
  if (game.areaLocked)
    return '$icon $name  ${tr('common.lockedLevel', {'n': game.areaRequiredLevel})}';
  return '$icon $name  ${game.areaBuilt(areaIndex)}/${game.areaTotal(areaIndex)}';
}

/// 빈 장식 자리의 땅 표식: 납작한 점선 타원 (살 수 있으면 금빛으로 은은히 빛난다).
class _PlotPainter extends CustomPainter {
  _PlotPainter({required this.affordable, required this.clock})
    : super(repaint: affordable ? clock : null);
  final bool affordable;
  final _GardenClock clock;

  /// 점선 타원: 크기마다 한 번만 재어 하나의 길로 둔다 (전에는 프레임마다 수십 조각을 다시 쟀다).
  static final Map<Size, Path> _dashes = {};
  static Path _dash(Size size) {
    if (_dashes.length > 24) _dashes.clear();
    return _dashes.putIfAbsent(size, () {
      final path = Path()..addOval((Offset.zero & size).deflate(1.5));
      final out = Path();
      for (final m in path.computeMetrics()) {
        const on = 7.0, off = 5.0;
        for (var d = 0.0; d < m.length; d += on + off) {
          out.addPath(m.extractPath(d, d + on), Offset.zero);
        }
      }
      return out;
    });
  }

  @override
  void paint(Canvas canvas, Size size) {
    final glow = affordable ? 0.5 + 0.5 * sin(clock.t * 4) : 0.0;
    canvas.drawOval(
      Offset.zero & size,
      Paint()
        ..color = (affordable ? const Color(0xFFFFE27A) : Colors.white)
            .withValues(alpha: affordable ? 0.25 + 0.25 * glow : 0.22),
    );
    canvas.drawPath(
      _dash(size),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..color = affordable
            ? const Color(0xFFF2B33D)
            : const Color(0xCCFFFFFF),
    );
  }

  @override
  bool shouldRepaint(_PlotPainter o) =>
      o.affordable != affordable || o.clock != clock;
}

/// 빈 자리 위 작은 표: 자물쇠 또는 망치 + 별 비용.
class _CostTag extends StatelessWidget {
  const _CostTag({
    required this.locked,
    required this.affordable,
    required this.cost,
    required this.size,
    this.art,
  });

  /// 망치 대신 보여 줄 그림 (랜드마크: 장식이 아니라 풍차 자리라는 표시).
  final ArtRef? art;
  final bool locked;
  final bool affordable;
  final int cost;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: size * 0.4,
        vertical: size * 0.14,
      ),
      decoration: BoxDecoration(
        color: affordable
            ? const Color(0xFFFFF3C4)
            : Colors.white.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(size),
        border: Border.all(
          color: affordable ? const Color(0xFFF2B33D) : const Color(0xFFBBA98A),
          width: 1.5,
        ),
      ),
      child: locked
          ? ArtImage(Art.lock, size: size * 0.9)
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (art != null) ...[
                  ArtImage(art!, size: size * 1.25),
                  const SizedBox(width: 2),
                ],
                IconText(
                  art == null ? '[[decorate]][[star]]$cost' : '[[star]]$cost',
                  iconScale: 1.0,
                  style: TextStyle(
                    fontSize: size * 0.8,
                    height: 1.0,
                    color: const Color(0xFF4A5A3A),
                  ),
                ),
              ],
            ),
    );
  }
}

/// 줄 수 있는 부탁 말풍선 모서리의 '별 더' 단추 (D-477). 말풍선과 같은 금빛에 별 하나, 살짝 숨쉰다.
class _MoreBadge extends StatelessWidget {
  const _MoreBadge({required this.beat});
  final double beat;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 36,
      height: 34,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Container(
            width: 31,
            height: 31,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFFFDF2), Color(0xFFFFE9A6)],
              ),
              border: Border.all(color: const Color(0xFFE0A21B), width: 2),
              boxShadow: const [
                BoxShadow(color: Color(0x33000000), offset: Offset(0, 2)),
              ],
            ),
          ),
          Transform.scale(
            scale: 0.96 + 0.1 * beat,
            child: ArtImage(Art.icon('star'), size: 22),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: 15,
              height: 15,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFF6BAE2E),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: CustomPaint(
                size: const Size(7, 7),
                painter: _PlusPainter(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlusPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(size.width / 2, 0),
      Offset(size.width / 2, size.height),
      p,
    );
    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      p,
    );
  }

  @override
  bool shouldRepaint(_PlusPainter o) => false;
}

/// 부탁 말풍선: 아이템 + 별(또는 전달!). 꼬리는 말풍선과 한 몸으로 그린다.
class _OrderBubble extends StatelessWidget {
  const _OrderBubble({
    required this.item,
    required this.label,
    required this.ready,
    required this.dim,
    required this.tailX,
    this.basket,
    this.below = false,
  });
  final ArtRef item;
  // 친구 발밑에 뜬 말풍선: 꼬리가 위로
  final bool below;
  final ArtRef? basket;
  final String label;
  final bool ready;
  final bool dim;
  final double tailX;

  @override
  Widget build(BuildContext context) {
    final fill = ready
        ? const Color(0xFFFFF0B8)
        : dim
        ? const Color(0xFFEDE7DA)
        : const Color(0xFFFFFBF0);
    final line = ready ? const Color(0xFFE0A21B) : const Color(0xFF7A5230);
    return CustomPaint(
      painter: _BubblePainter(
        fill: fill,
        line: line,
        tailX: tailX.clamp(0.18, 0.82),
        glow: ready,
        up: below,
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final h = c.maxHeight / 1.22;
          return Padding(
            padding: EdgeInsets.fromLTRB(
              h * 0.2,
              h * 0.1 + (below ? c.maxHeight - h : 0),
              h * 0.2,
              h * 0.1 + (below ? 0 : c.maxHeight - h),
            ),
            // 바구니 · 아이템 · 별 묶음을 말풍선 한가운데에
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // 바구니는 아이템 왼쪽 위에 작은 딱지로 겹쳐 (묶음이 한가운데 오게)
                // 전달할 때는 글자('전달!')에 자리를 더 준다 (좁은 폰에서 글씨가 너무 작아지던 것, D-139)
                SizedBox(
                  width: h * (ready ? 0.56 : (basket != null ? 0.8 : 0.68)),
                  height: h * 0.8,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: ArtImage(item, size: h * (ready ? 0.56 : 0.68)),
                      ),
                      if (basket != null && !ready)
                        Positioned(
                          left: 0,
                          top: 0,
                          child: ArtImage(basket!, size: h * 0.4),
                        ),
                    ],
                  ),
                ),
                SizedBox(width: h * 0.04),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: IconText(
                      label,
                      iconScale: 1.0,
                      style: TextStyle(
                        fontSize: h * 0.44,
                        height: 1,
                        color: ready
                            ? const Color(0xFFB0640A)
                            : dim
                            ? const Color(0xFF7A6A52)
                            : const Color(0xFF4A3A22),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  _BubblePainter({
    required this.fill,
    required this.line,
    required this.tailX,
    required this.glow,
    this.up = false,
  });
  final Color fill;
  final Color line;
  final double tailX;
  final bool glow;
  final bool up;
  static const _glowRings = [
    (15.0, 0.03),
    (12.5, 0.05),
    (10.0, 0.09),
    (7.5, 0.14),
    (5.0, 0.18),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (up) {
      // 위아래만 뒤집어 그린다 (그림자는 아래 그대로 보이게 shift 도 뒤집힘을 감안)
      canvas.save();
      canvas.translate(0, size.height);
      canvas.scale(1, -1);
    }
    final h = size.height / 1.22;
    final r = h * 0.42;
    final body = RRect.fromLTRBR(
      1.5,
      1.5,
      size.width - 1.5,
      h,
      Radius.circular(r),
    );
    final tx = size.width * tailX;
    final tw = h * 0.22;
    final tail = Path()
      ..moveTo(tx - tw, h - 1)
      ..quadraticBezierTo(tx - tw * 0.2, h + tw * 0.4, tx, size.height - 1.5)
      ..quadraticBezierTo(tx + tw * 0.2, h + tw * 0.4, tx + tw, h - 1)
      ..close();
    final shape = Path.combine(
      PathOperation.union,
      Path()..addRRect(body),
      tail,
    );
    if (glow) {
      // 흐림 효과(블러)는 매 프레임 다시 계산된다: 옅은 테두리를 겹쳐 같은 빛을 낸다 (D-403)
      for (final (width, alpha) in _glowRings) {
        canvas.drawPath(
          shape,
          Paint()
            ..color = const Color(0xFFFFD54A).withValues(alpha: alpha)
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = width,
        );
      }
    }
    canvas.drawPath(
      shape.shift(Offset(0, up ? -2 : 2)),
      Paint()..color = const Color(0x33000000),
    );
    canvas.drawPath(shape, Paint()..color = fill);
    canvas.drawPath(
      shape,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
    if (up) canvas.restore();
  }

  @override
  bool shouldRepaint(_BubblePainter o) =>
      o.fill != fill ||
      o.line != line ||
      o.tailX != tailX ||
      o.glow != glow ||
      o.up != up;
}

/// 방금 놓은 장식 둘레로 퍼지는 고리와 반짝임 (D-323). [k] 0 → 1.
class _PlacedPainter extends CustomPainter {
  const _PlacedPainter(this.k);
  final double k;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final e = Curves.easeOutCubic.transform((k / 0.6).clamp(0.0, 1.0));
    final a = (1 - k / 0.7).clamp(0.0, 1.0);
    canvas.drawOval(
      Rect.fromCenter(
        center: c + Offset(0, r * 0.4),
        width: r * 1.9 * e,
        height: r * 0.8 * e,
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4 * a
        ..color = const Color(0xFFFFE066).withValues(alpha: a),
    );
    for (var i = 0; i < 8; i++) {
      final th = i * pi / 4 + 0.3;
      final p = c + Offset(cos(th), sin(th) * 0.85) * r * (0.35 + 0.6 * e);
      final z = r * (i.isEven ? 0.26 : 0.18) * (0.4 + 0.6 * a);
      if (!FxSprites.draw(canvas, 'sun_sparkle', p, z, opacity: a)) {
        canvas.drawCircle(
          p,
          z * 0.3,
          Paint()..color = const Color(0xFFFFE066).withValues(alpha: a),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_PlacedPainter old) => old.k != k;
}

/// 정원 효과 입자 그림 (assets/art/fx). 없으면 코드로 그린 도형을 쓴다.
class FxSprites {
  static final Map<String, ui.Image> _img = {};
  static Future<void>? _loading;

  static Future<void> load() => _loading ??= () async {
    for (final id in const [
      'cherry_petal',
      'butterfly_open',
      'butterfly_closed',
      'maple_leaf',
      'ginkgo_leaf',
      'snowflake',
      'sun_sparkle',
      'firefly',
    ]) {
      try {
        final data = await rootBundle.load('assets/art/fx/$id.webp');
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        _img[id] = (await codec.getNextFrame()).image;
      } catch (_) {}
    }
  }();

  /// 그림을 [c] 중심, 한 변 [size] 로 그린다. 그림이 없으면 false.
  static bool draw(
    Canvas canvas,
    String id,
    Offset c,
    double size, {
    double opacity = 1,
    double rot = 0,
  }) {
    final im = _img[id];
    if (im == null) return false;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    if (rot != 0) canvas.rotate(rot);
    canvas.drawImageRect(
      im,
      Rect.fromLTWH(0, 0, im.width.toDouble(), im.height.toDouble()),
      Rect.fromCenter(center: Offset.zero, width: size, height: size),
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(255, 255, 255, opacity.clamp(0.0, 1.0)),
    );
    canvas.restore();
    return true;
  }
}

/// 계절 정원 효과. [season] 0 봄 · 1 여름 · 2 가을 · 3 겨울.
/// 기본(새싹 정원 패키지): 옅은 입자. [intense](계절 세트 완성 풍경): 입자 2배 + 색조 + 계절 연출.
class _SeasonPainter extends CustomPainter {
  _SeasonPainter({
    required this.clock,
    required this.season,
    this.intense = false,
    this.night = false,
    this.particles = 1,
    this.mapleOnly = false,
  }) : super(repaint: clock);
  final _GardenClock clock;
  double get t => clock.t;
  final int season;
  final bool intense;
  final bool night;

  /// 날리는 것 배수 (D-274: 비 · 눈이 오면 0, 겨울 풍경에 눈이 오면 1.5).
  final double particles;

  /// 은행잎은 정원 배경 효과가 맡는다 (과수원, D-435).
  final bool mapleOnly;

  static int seasonOfMonth(int m) => switch (m) {
    3 || 4 || 5 => 0,
    6 || 7 || 8 => 1,
    9 || 10 || 11 => 2,
    _ => 3,
  };

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final unit = w / 60;
    if (intense) _backdrop(canvas, size, unit);
    final n = ((intense ? 18 : 8) * particles).round();
    for (var i = 0; i < n; i++) {
      // 입자마다 고정된 씨앗 값 (매 프레임 같은 궤적)
      final a = (i * 0.618034) % 1.0;
      final b = (i * 0.414214 + 0.3) % 1.0;
      final speed = 0.04 + 0.05 * b;
      if (season == 1 && (night || !intense)) {
        _firefly(canvas, i, a, b, w, h, unit);
        continue;
      }
      if (season == 1) {
        // 여름 낮: 반짝이 (제자리에서 깜빡)
        final x = (a + 0.02 * sin(t * 0.5 + i)) * w;
        final y = (0.4 + 0.58 * b) * h;
        final tw = (0.5 + 0.5 * sin(t * 3 + i * 2.3)).clamp(0.0, 1.0);
        final r = unit * 0.5 * tw;
        if (FxSprites.draw(
          canvas,
          'sun_sparkle',
          Offset(x, y),
          unit * 1.6 * tw,
          opacity: tw,
        )) {
          continue;
        }
        final paint = Paint()..color = Colors.white.withValues(alpha: 0.9 * tw);
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(x, y),
            width: r * 0.35,
            height: r * 2.2,
          ),
          paint,
        );
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(x, y),
            width: r * 2.2,
            height: r * 0.35,
          ),
          paint,
        );
        continue;
      }
      // 떨어지는 입자: 위에서 아래로, 좌우로 살랑
      final p = (t * speed + a) % 1.0;
      final x = ((b + 0.15 * sin(t * 0.8 + i)) % 1.0) * w;
      final y = (p * 1.1 - 0.05) * h;
      final rot = t * (0.8 + b) + i;
      final sprite = switch (season) {
        0 => 'cherry_petal',
        2 => i % 3 == 0 && !mapleOnly ? 'ginkgo_leaf' : 'maple_leaf',
        _ => 'snowflake',
      };
      final sz = switch (season) {
        0 => unit * 1.6,
        2 => unit * 2.0,
        _ => unit * (0.9 + 0.6 * b) * (intense ? 1.2 : 1),
      };
      if (FxSprites.draw(
        canvas,
        sprite,
        Offset(x, y),
        sz,
        rot: season == 3 ? 0 : rot,
      )) {
        continue;
      }
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(rot);
      switch (season) {
        case 0: // 꽃잎
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset.zero,
              width: unit * 1.5,
              height: unit * 0.9,
            ),
            Paint()..color = const Color(0xFFFFB7CE).withValues(alpha: 0.9),
          );
        case 2: // 낙엽
          final path = Path()
            ..moveTo(0, -unit)
            ..quadraticBezierTo(unit, 0, 0, unit)
            ..quadraticBezierTo(-unit, 0, 0, -unit);
          canvas.drawPath(
            path,
            Paint()
              ..color =
                  (i % 3 == 0
                          ? const Color(0xFFF2C14E)
                          : i.isEven
                          ? const Color(0xFFE8823A)
                          : const Color(0xFFD9543A))
                      .withValues(alpha: 0.92),
          );
        default: // 눈 (밝은 배경에서도 보이게 옅은 테두리)
          final r = unit * (0.45 + 0.3 * b) * (intense ? 1.2 : 1);
          canvas.drawCircle(
            Offset.zero,
            r + 1,
            Paint()..color = const Color(0x339DB6CC),
          );
          canvas.drawCircle(
            Offset.zero,
            r,
            Paint()..color = Colors.white.withValues(alpha: 0.95),
          );
      }
      canvas.restore();
    }
    if (intense && season == 0) _butterflies(canvas, w, h, unit);
  }

  void _firefly(
    Canvas canvas,
    int i,
    double a,
    double b,
    double w,
    double h,
    double unit,
  ) {
    final x = (a + 0.04 * sin(t * 0.7 + i)) * w;
    final y = (0.35 + 0.6 * b + 0.03 * sin(t * 0.9 + i * 2)) * h;
    final glow = 0.5 + 0.5 * sin(t * 2.2 + i * 1.7);
    if (FxSprites.draw(
      canvas,
      'firefly',
      Offset(x, y),
      unit * 2.2,
      opacity: glow,
    )) {
      return;
    }
    canvas.drawCircle(
      Offset(x, y),
      unit * 0.9,
      Paint()
        ..color = const Color(0xFFFFF59D).withValues(alpha: 0.35 * glow)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawCircle(
      Offset(x, y),
      unit * 0.28,
      Paint()..color = const Color(0xFFFFFDE7).withValues(alpha: glow),
    );
  }

  /// 세트 풍경의 색조 · 빛 (하늘 쪽을 진하게, 땅은 밝게).
  void _backdrop(Canvas canvas, Size size, double unit) {
    final rect = Offset.zero & size;
    final (top, bottom) = switch (season) {
      0 => (const Color(0x30FFB0C8), const Color(0x08FFE0EC)),
      1 => (const Color(0x30FFF0A0), const Color(0x00FFFFFF)),
      2 => (const Color(0x40FF9A50), const Color(0x10D8642E)),
      _ => (const Color(0x504A64B4), const Color(0x00FFFFFF)),
    };
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, bottom],
          stops: const [0, 0.55],
        ).createShader(rect),
    );
    if (season == 1 && !night) {
      // 여름 햇살 줄기 (오른쪽 위에서 비스듬히, 천천히 숨쉬듯)
      final o = Offset(size.width * 0.88, -size.height * 0.05);
      final k = 0.75 + 0.25 * sin(t * 0.6);
      final ray = Paint()
        ..color = const Color(0xFFFFFAD2).withValues(alpha: 0.22 * k)
        ..strokeWidth = unit * 2.4
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
      for (var j = 0; j < 3; j++) {
        canvas.drawLine(
          o,
          Offset(o.dx - size.width * (0.35 + j * 0.15), size.height),
          ray,
        );
      }
    }
    if (season == 3) {
      // 겨울: 땅에 쌓인 눈
      final snow = Paint()..color = Colors.white.withValues(alpha: 0.7);
      for (var j = 0; j < 9; j++) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(size.width * (j / 8), size.height * 0.99),
            width: size.width * 0.18,
            height: size.height * 0.05,
          ),
          snow,
        );
      }
    }
  }

  void _butterflies(Canvas canvas, double w, double h, double unit) {
    final fill = Paint()..color = const Color(0xFFFFE07A);
    final line = Paint()
      ..color = const Color(0xFF7A5230)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (var i = 0; i < 2; i++) {
      final ph = t * 0.35 + i * 1.3;
      final x = (0.15 + 0.7 * (0.5 + 0.5 * sin(ph))) * w;
      final y = (0.35 + 0.35 * (0.5 + 0.5 * sin(ph * 1.7 + i))) * h;
      final flap = 0.35 + 0.65 * (0.5 + 0.5 * sin(t * 14 + i)).abs();
      if (FxSprites.draw(
        canvas,
        sin(t * 14 + i) > 0 ? 'butterfly_open' : 'butterfly_closed',
        Offset(x, y),
        unit * 2.0,
      )) {
        continue;
      }
      for (final sgn in [-1.0, 1.0]) {
        final r = Rect.fromCenter(
          center: Offset(x + sgn * unit * 0.55 * flap, y),
          width: unit * 1.1 * flap,
          height: unit * 1.3,
        );
        canvas.drawOval(r, fill);
        canvas.drawOval(r, line);
      }
    }
  }

  @override
  bool shouldRepaint(_SeasonPainter o) =>
      o.season != season ||
      o.intense != intense ||
      o.night != night ||
      o.particles != particles;
}

/// 다녀온 친구 머리 위 선물 (D-309).
class _TripGift extends StatelessWidget {
  const _TripGift({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(size * 0.12),
    decoration: BoxDecoration(
      color: const Color(0xF2FFFFFF),
      shape: BoxShape.circle,
      border: Border.all(color: const Color(0xFF6AB04C), width: 2),
      boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 3)],
    ),
    child: ArtTint(color: null, child: ArtImage(Art.gift, size: size * 0.76)),
  );
}

/// 이벤트 정원 [areaId] 에서 이달 이야기를 두고 하는 말 (D-412): 첫 장면을 본 뒤와 세 번째 장면을 본 뒤가
/// 다르고, 수수께끼가 풀린 마지막 장면 뒤에는 하지 않는다.
String? eventBubble(String areaId, String friend, Set<String> seen) {
  if (!areaId.startsWith('ev_')) return null;
  final ev = areaId.substring(3);
  if (!seen.contains('$ev:0') || seen.contains('$ev:2')) return null;
  final key = 'evb.$ev.$friend.${seen.contains('$ev:1') ? 1 : 0}';
  final t = tr(key);
  return t == key ? null : t;
}

/// 이벤트로 받는 정원 효과: 봄비 물방울(rain) · 무지개 비눗방울(rainbow). 코드로만 그린다.
class EventFxPainter extends CustomPainter {
  EventFxPainter(Listenable clock, this.now, this.kind) : super(repaint: clock);
  final double Function() now;
  final String kind;

  @override
  void paint(Canvas canvas, Size size) => switch (kind) {
    'rain' => _drops(canvas, size),
    'meteor' => paintMeteors(canvas, now(), size, .75, band: .9),
    _ => _bubbles(canvas, size),
  };

  void _drops(Canvas c, Size s) {
    final u = s.width / 60, t = now();
    for (var i = 0; i < 14; i++) {
      final a = (i * 0.618034 + 0.07) % 1.0, b = (i * 0.414214 + 0.3) % 1.0;
      final p = (t / (3.2 + b) + a) % 1.0;
      final n = (t / (3.2 + b) + a).floor();
      final x = ((b + n * 0.37) % 1.0) * s.width;
      final ground = (0.52 + 0.44 * ((a * 3 + n * 0.29) % 1.0)) * s.height;
      if (p < .6) {
        final q = p / .6,
            y = -u * 3 + (ground + u * 3) * q * (0.55 + 0.45 * q),
            r = u * (0.75 + 0.35 * b);
        final path = Path()
          ..moveTo(x, y - r * 2.1)
          ..cubicTo(x + r * .35, y - r * 1.2, x + r, y - r * .6, x + r, y)
          ..arcToPoint(Offset(x - r, y), radius: Radius.circular(r))
          ..cubicTo(
            x - r,
            y - r * .6,
            x - r * .35,
            y - r * 1.2,
            x,
            y - r * 2.1,
          );
        c.drawPath(path, Paint()..color = const Color(0xE68FD3F5));
        c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = u * .16
            ..color = const Color(0xCC4C9CCB),
        );
        c.drawOval(
          Rect.fromCenter(
            center: Offset(x - r * .35, y - r * .05),
            width: r * .45,
            height: r * .8,
          ),
          Paint()..color = const Color(0xF2FFFFFF),
        );
      } else {
        final q = (p - .6) / .4;
        for (final (k, d) in const [(1.0, 0.0), (0.62, 0.25)]) {
          final v = ((q - d) / (1 - d)).clamp(0.0, 1.0);
          if (v <= 0) continue;
          c.drawOval(
            Rect.fromCenter(
              center: Offset(x, ground),
              width: u * 9 * v * k,
              height: u * 3.4 * v * k,
            ),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = u * .32
              ..color = Color.fromRGBO(255, 255, 255, .85 * (1 - v)),
          );
        }
        if (q < .3) {
          final v = q / .3;
          for (final dx in const [-1.0, 0.0, 1.0]) {
            c.drawCircle(
              Offset(
                x + dx * u * 1.8 * v,
                ground - u * (dx == 0 ? 2.6 : 1.8) * sin(v * pi),
              ),
              u * .34,
              Paint()..color = const Color(0xE6A9DDF7),
            );
          }
        }
      }
    }
  }

  void _bubbles(Canvas c, Size s) {
    final u = s.width / 60, t = now();
    for (var i = 0; i < 11; i++) {
      final a = (i * 0.618034 + 0.11) % 1.0, b = (i * 0.414214 + 0.3) % 1.0;
      final life = 7.0 + 4 * b, p = (t / life + a) % 1.0;
      final n = (t / life + a).floor();
      final x =
          ((b + n * 0.41) % 1.0) * s.width + sin(t * .9 + i * 1.7) * u * 2;
      final y = s.height * (1.05 - .95 * p),
          r = u * (1.5 + 1.7 * a) * (.5 + .5 * min(1, p * 5));
      final o = Offset(x, y);
      if (p > .96) {
        final v = (p - .96) / .04;
        for (var k = 0; k < 6; k++) {
          final d = Offset(cos(k * pi / 3), sin(k * pi / 3));
          c.drawLine(
            o + d * r * (.9 + .3 * v),
            o + d * r * (1.1 + .5 * v),
            Paint()
              ..strokeWidth = u * .22
              ..strokeCap = StrokeCap.round
              ..color = Color.fromRGBO(255, 255, 255, 1 - v),
          );
        }
        continue;
      }
      final film = _film ??= _makeFilm();
      c.save();
      c.translate(x, y);
      c.rotate(t * .5 + i);
      c.drawImageRect(
        film,
        const Rect.fromLTWH(0, 0, _filmPx, _filmPx),
        Rect.fromCircle(center: Offset.zero, radius: r * _filmPx / 2 / _filmR),
        Paint()..filterQuality = FilterQuality.medium,
      );
      c.restore();
      c.drawCircle(
        o,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = u * .14
          ..color = const Color(0xCCFFFFFF),
      );
      c.drawArc(
        Rect.fromCircle(center: o, radius: r * .66),
        -2.7,
        .9,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = r * .17
          ..color = const Color(0xF2FFFFFF),
      );
      c.drawCircle(
        o + Offset(r * .42, r * .42),
        r * .09,
        Paint()..color = const Color(0xE6FFFFFF),
      );
    }
  }

  /// 비눗방울의 무지개 막: 한 장만 그려 두고 돌리고 줄여 쓴다 (매 프레임 색 번짐을 새로 계산하지 않게).
  static ui.Image? _film;
  static const double _filmPx = 128, _filmR = 60;

  static ui.Image _makeFilm() {
    const o = Offset(_filmPx / 2, _filmPx / 2), r = _filmR;
    final box = Rect.fromCircle(center: o, radius: r);
    final rec = ui.PictureRecorder();
    Canvas(rec)
      ..drawCircle(
        o,
        r,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0x10FFFFFF), Color(0x26FFFFFF), Color(0x73FFFFFF)],
            stops: [0, .7, 1],
          ).createShader(box),
      )
      ..drawCircle(
        o,
        r * .93,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .17
          ..shader = const SweepGradient(
            colors: [
              Color(0xB3FF9EC4),
              Color(0xB3FFE08A),
              Color(0xB39BE7A6),
              Color(0xB38CCBFF),
              Color(0xB3C9A2FF),
              Color(0xB3FF9EC4),
            ],
          ).createShader(box),
      );
    final pic = rec.endRecording();
    final img = pic.toImageSync(_filmPx.toInt(), _filmPx.toInt());
    pic.dispose();
    return img;
  }

  @override
  bool shouldRepaint(EventFxPainter old) => old.kind != kind;
}
