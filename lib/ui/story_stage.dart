import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';

/// 장면에 세우는 것의 연기 (D-317 → D-319).
/// 가만히 · 둥실 · 덜덜 · 폴짝폴짝 · 깜짝 · 시무룩 · 꾸벅꾸벅 · 깔깔 · 끄덕 · 두리번 · 으쓱.
enum StageMove {
  still,
  float,
  shy,
  hop,
  jump,
  sad,
  sleepy,
  laugh,
  nod,
  look,
  proud,
}

/// 친구가 아닌 것들의 [StageItem.id]. 그 밖에 'd:장식' · 'i:아이템_단계' · 'k:아이콘' · 'u:화면 그림'.
abstract final class StageArt {
  static const String page = '*page', leaf = '*leaf';
}

/// 장면 그림 위에 세우는 것 하나 (D-317). 자리 · 크기는 그림 영역에 대한 비율, [x] · [y] 는 가운데.
class StageItem {
  const StageItem(
    this.id,
    this.x,
    this.y,
    this.w, {
    this.pose = 'idle',
    this.move = StageMove.still,
    this.ripple = false,
    this.face = 'to',
    this.look,
  });

  /// 입은 옷 (의상 id). 없으면 평소 옷.
  final String? look;

  /// 친구 id 또는 [StageArt].
  final String id;
  final double x, y, w;

  /// 친구 자세: idle · happy · wave · sleep. 'idle>wave' 처럼 쓰면 말하는 동안 차례로 바뀐다.
  final String pose;
  final StageMove move;

  /// 보는 쪽: to = 말하는 친구(혼자면 소품), away = 등 돌림. 'away>to' 처럼 쓰면 차례로 돌아선다.
  final String face;

  /// 아래에 물결 고리를 그린다.
  final bool ripple;

  bool get isFriend => !id.startsWith('*') && !id.contains(':');
  List<String> get poses => isFriend ? pose.split('>') : const [''];

  ArtRef artOf(String pose) => switch (id) {
    StageArt.page => Art.icon('diary_page'),
    StageArt.leaf => Art.item(Chain.flower, 4),
    _ when id.contains(':') => ArtRef(
      'assets/art/${switch (id[0]) {
        'd' => 'decor',
        'i' => 'items',
        'k' => 'icons',
        _ => 'ui',
      }}/${id.substring(2)}.webp',
      '',
    ),
    _ =>
      (pose == 'happy'
              ? null
              : Art.friendPose(Friends.byId(id), pose, outfit: look)) ??
          Art.friend(Friends.byId(id), happy: pose == 'happy', outfit: look),
  };
}

/// 정원마다 날리는 것 (이미 있는 assets/art/fx 그림).
enum StageAir {
  none(''),
  petal('cherry_petal'),
  snow('snowflake'),
  glow('firefly'),
  sparkle('sun_sparkle'),
  butterfly('butterfly_open');

  const StageAir(this.art);
  final String art;

  static StageAir of(String area) => switch (area) {
    'yard' || 'orchard' || 'candy_village' || 'bamboo_garden' => petal,
    'greenhouse' => butterfly,
    'snow_village' || 'hot_spring' || 'ev_onsen' || 'ev_cocoa' => snow,
    'starry_hill' || 'mushroom_forest' => glow,
    _ => sparkle,
  };
}

/// 무대 (D-319): 친구들이 뛰어 들어오고, 자리를 옮길 때 폴짝 건너가고, 대사에 맞춰 연기한다.
/// 같은 친구는 컷이 바뀌어도 이어진다 ([cut] 이 바뀔 때만 새 연기를 시작한다).
class StoryStage extends StatefulWidget {
  const StoryStage({
    super.key,
    required this.back,
    required this.items,
    required this.cut,
    required this.who,
    required this.air,
    required this.size,
    this.ready = true,
  });

  /// 배경 (그림이 바뀌면 새 key 로 준다: 서로 녹아들며 바뀐다).
  final Widget back;
  final List<StageItem> items;
  final int cut;

  /// 지금 말하는 친구.
  final String who;
  final StageAir air;
  final Size size;

  /// 그림을 다 읽었는지. 아직이면 등장을 잠깐 미룬다 (길어도 1.5초).
  final bool ready;

  @override
  State<StoryStage> createState() => StoryStageState();
}

/// 몸의 모양 하나 (컷이 바뀔 때 앞 모양에서 이어 가려고 기억한다).
typedef _Body = ({
  double dx,
  double dy,
  double rot,
  double sx,
  double sy,
  double op,
});

/// 무대 위의 배우 하나. 한 컷 동안의 연기: [begin] 에 떠나 [dur] 동안 걸어와 서고, 그 뒤 연기한다.
class _Actor {
  _Actor(this.key, this.item, this.start);
  final String key;
  final StageItem item;
  final double start;

  /// 떠나는 자리 · 닿는 자리 (x, y, w).
  late (double, double, double) from, to;
  double begin = 0, dur = 0;

  /// 폴짝폴짝 (아니면 뒤뚱뒤뚱).
  bool hops = false;

  /// 처음부터 그 자리에 있던 것처럼 스르르 나타난다 · 소품이 톡 튀어나온다.
  bool fadeIn = false, pop = false;
  bool leaving = false, fadeOut = false;
  bool speaking = false;
  double emphFrom = 0;

  /// (때, 보는 쪽 -1 왼쪽 · 1 오른쪽). 때가 되면 그쪽으로 돌아선다.
  final List<(double, int)> faces = [];

  /// 앞 컷에서 하던 자세 · 모양.
  String? poseFrom;
  _Body? bodyFrom;
  _Body? body;

  double get arrive => begin + dur;
}

class StoryStageState extends State<StoryStage>
    with SingleTickerProviderStateMixin {
  static const double _turnT = .2, _blendT = .16;

  /// 걸을 때도 폴짝거리는 친구.
  static const Set<String> _hoppers = {'bori', 'dotori', 'bangul'};

  /// 오른쪽을 보고 그려진 자세 (나머지는 모두 왼쪽).
  static const Set<String> _facesRight = {'monggeul_wave', 'porong_wave'};

  late final Ticker _ticker;
  final ValueNotifier<double> _clock = ValueNotifier(0);
  final List<_Actor> _cast = [];
  double _cutAt = 0;

  /// 화면이 다가가는 자리 · 크기: 앞 컷 → 이번 컷.
  double _fx0 = .5, _fx1 = .5, _z0 = 1, _z1 = 1;
  bool _shake = false, _open = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) {
      _clock.value = d.inMicroseconds / 1e6;
      if (!_open && (widget.ready || _clock.value > 1.5)) {
        setState(() => _direct(first: true));
      }
    })..start();
  }

  @override
  void didUpdateWidget(StoryStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cut != widget.cut) _direct(first: !_open);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  /// 이번 컷의 배우를 정한다: 남은 배우는 지금 있는 데서 새 자리로 가고, 새 배우는 가까운 쪽에서 걸어 들어오고,
  /// 빠진 배우는 돌아서서 걸어 나간다. 대사를 빨리 넘겨도 하던 동작에서 이어진다.
  void _direct({bool first = false}) {
    _open = true;
    final now = _clock.value;
    final z = _zoom(now);
    final items = widget.items;
    final friends = items.where((i) => i.isFriend).toList();
    _cast.removeWhere((a) => a.leaving && now > a.arrive);
    final count = <String, int>{};
    final next = <_Actor>[];
    final ids = {for (final i in items) i.id};
    final swap = _cast.any((a) => a.item.isFriend && !ids.contains(a.item.id));
    var news = 0;

    for (final it in items) {
      final n = count[it.id] = (count[it.id] ?? 0) + 1;
      final key = '${it.id}#$n';
      var was = _cast.where((a) => a.key == key).firstOrNull;
      // 아직 무대에 안 나온 배우는 처음부터 다시 들어온다
      if (was != null && now < was.begin && was.bodyFrom == null) was = null;
      final a = _Actor(key, it, now)
        ..to = (it.x, it.y, it.w)
        ..speaking = it.id == widget.who
        ..hops =
            _hoppers.contains(it.id) ||
            it.move == StageMove.hop ||
            it.move == StageMove.jump;
      final to = _target(it, friends);
      if (was != null) {
        a
          ..from = _placeOf(was, now)
          ..begin = now
          ..emphFrom = _emph(was, now)
          ..poseFrom = _poseOf(was, now)
          ..bodyFrom = was.body;
        final d = it.x - a.from.$1, far = d.abs();
        a.dur = far > .02 || (it.w - a.from.$3).abs() > .02
            ? (.24 + far * 1.1).clamp(.3, .8)
            : 0;
        final facing = _faceOf(was, now);
        a.faces.add((now - 1, facing));
        if (it.isFriend) {
          // 멀리 갈 때만 가는 쪽으로 돌아선다 (조금 비킬 때는 보던 채로)
          if (far > .2) a.faces.add((now, d > 0 ? 1 : -1));
          _look(a, to, a.dur > 0 ? a.arrive - .06 : now + .1);
        }
      } else if (!it.isFriend) {
        a
          ..from = a.to
          ..pop = true
          ..begin = now + (first ? .35 : .12) + .09 * news++;
      } else if (first &&
          const {
            StageMove.still,
            StageMove.sad,
            StageMove.sleepy,
            StageMove.shy,
          }.contains(it.move)) {
        // 조용히 시작하는 장면: 이미 그 자리에 있다
        a
          ..from = a.to
          ..fadeIn = true
          ..begin = now;
        a.faces.add((now - 1, to));
        _look(a, to, now + .1);
      } else {
        final side = _side(it.id, it.x, it.x < .5 ? -1 : 1, friends);
        final x = side < 0 ? -it.w * .6 : 1 + it.w * .6;
        a
          ..from = (x, it.y, it.w)
          ..begin =
              now +
              (first
                  ? .2
                  : swap
                  ? .16
                  : .04) +
              .14 * news++
          ..dur = (.3 + (it.x - x).abs() * .62).clamp(.45, .85);
        a.faces.add((now - 1, -side));
        _look(a, to, a.arrive - .02);
      }
      next.add(a);
    }

    final scenery = friends.isEmpty;
    for (final was in _cast) {
      if (next.any((b) => b.key == was.key)) continue;
      if (was.leaving) {
        next.insert(0, was);
        continue;
      }
      if (now < was.begin && was.bodyFrom == null) continue;
      final it = was.item, p = _placeOf(was, now);
      final a = _Actor(was.key, it, now)
        ..leaving = true
        ..from = p
        ..to = p
        ..hops = was.hops
        ..emphFrom = _emph(was, now)
        ..poseFrom = _poseOf(was, now)
        ..bodyFrom = was.body
        ..begin = now;
      a.faces.add((now - 1, _faceOf(was, now)));
      if (!it.isFriend || scenery) {
        a
          ..fadeOut = true
          ..dur = .28;
      } else {
        // 돌아선 다음 걸어 나간다
        final side = _side(it.id, p.$1, p.$1 <= .5 ? -1 : 1, friends);
        final x = side < 0 ? -p.$3 * .6 : 1 + p.$3 * .6;
        a
          ..to = (x, p.$2, p.$3)
          ..begin = now + (_faceOf(was, now) == side ? 0 : .1)
          ..dur = (.28 + (x - p.$1).abs() * .55).clamp(.4, .8);
        a.faces.add((now, side));
      }
      next.insert(0, a);
    }
    _cast
      ..clear()
      ..addAll(next);

    final talker = items.where((i) => i.id == widget.who).firstOrNull;
    _cutAt = now;
    _fx0 = z.$1;
    _z0 = z.$2;
    _fx1 = talker?.x ?? .5;
    _z1 = talker == null
        ? 1
        : friends.length > 1
        ? 1.05
        : 1.075;
    _shake = friends.any((i) => i.move == StageMove.jump);
  }

  /// 드나들 쪽: 가까운 쪽 [near]. 그 길에 다른 친구가 서 있고 반대쪽이 비었으면 반대쪽 (몸을 뚫고 지나가지 않게).
  static int _side(String id, double x, int near, List<StageItem> friends) {
    bool blocked(int side) =>
        friends.any((f) => f.id != id && (f.x - x) * side > 0);
    return blocked(near) && !blocked(-near) ? -near : near;
  }

  /// 볼 쪽: 듣는 친구는 말하는 친구를, 말하는 친구는 가장 가까운 친구를, 혼자면 소품을 본다.
  int _target(StageItem it, List<StageItem> friends) {
    final others = [
      for (final f in friends)
        if (f.id != it.id) f,
    ];
    double? x = others.where((f) => f.id == widget.who).firstOrNull?.x;
    final pool = others.isNotEmpty
        ? others
        : [
            for (final i in widget.items)
              if (!i.isFriend) i,
          ];
    if (x == null && pool.isNotEmpty) {
      pool.sort((a, b) => (a.x - it.x).abs().compareTo((b.x - it.x).abs()));
      x = pool.first.x;
    }
    return x != null && x > it.x + .08 ? 1 : -1;
  }

  /// [at] 부터 [StageItem.face] 차례대로 돌아본다. 혼자 두리번거릴 때는 뒤도 한 번 본다.
  void _look(_Actor a, int to, double at) {
    final it = a.item;
    final seq = it.face.split('>');
    final alone = widget.items.length == 1;
    final plan = it.move == StageMove.look && alone && it.face == 'to'
        ? const ['to', 'away', 'to']
        : seq;
    for (final (n, f) in plan.indexed) {
      a.faces.add((at + n * .95, f == 'away' ? -to : to));
    }
  }

  /// 검사용: 지금 무대에 있는 친구 → (가운데 가로 자리 0~1, 보는 쪽, 자세, 나가는 중).
  @visibleForTesting
  Map<String, (double, int, String, bool)> get debugFriends {
    final t = _clock.value;
    return {
      for (final a in _cast)
        if (a.item.isFriend && a.body != null && !(a.leaving && t > a.arrive))
          a.key.split('#').first: (
            _placeOf(a, t).$1 + a.body!.dx / widget.size.width,
            _faceOf(a, t),
            _poseOf(a, t),
            a.leaving,
          ),
    };
  }

  static int _faceOf(_Actor a, double t) {
    var f = -1;
    for (final (at, d) in a.faces) {
      if (t >= at) f = d;
    }
    return f;
  }

  /// 돌아서는 중의 가로 배율: 1 → 납작 → -1. 왼쪽을 볼 때가 1.
  static double _turn(_Actor a, double t) {
    var dir = -1, at = -9.0, prev = -1;
    for (final (s, d) in a.faces) {
      if (t < s) break;
      if (d != dir) {
        prev = dir;
        dir = d;
        at = s;
      }
    }
    final p = ((t - at) / _turnT).clamp(0.0, 1.0);
    if (prev == dir || p >= 1) return dir < 0 ? 1 : -1;
    final now = p < .5 ? prev : dir;
    return (now < 0 ? 1 : -1) * (.35 + .65 * (2 * p - 1).abs());
  }

  (double, double) _zoom(double t) {
    final p = Curves.easeOutCubic.transform(((t - _cutAt) / .7).clamp(0, 1));
    return (_fx0 + (_fx1 - _fx0) * p, _z0 + (_z1 - _z0) * p);
  }

  static (double, double, double) _placeOf(_Actor a, double t) {
    final q = a.dur <= 0 ? 1.0 : ((t - a.begin) / a.dur).clamp(0.0, 1.0);
    final p = a.fadeOut
        ? 0.0
        : a.leaving
        ? q
        : (q + Curves.easeOut.transform(q)) / 2;
    double mix(double x, double y) => x + (y - x) * p;
    return (
      mix(a.from.$1, a.to.$1),
      mix(a.from.$2, a.to.$2),
      mix(a.from.$3, a.to.$3),
    );
  }

  static double _emph(_Actor a, double t) {
    final p = ((t - a.start) / .3).clamp(0.0, 1.0);
    return a.emphFrom + ((a.speaking ? 1 : 0) - a.emphFrom) * p;
  }

  static const List<double> _poseAt = [0, .55, 1.5];

  /// 지금 자세. 걷는 동안에는 앉아 자지 않는다.
  static String _poseOf(_Actor a, double t) {
    final poses = a.item.poses;
    if (!a.item.isFriend) return poses.first;
    if (a.leaving) {
      return a.fadeOut ? a.poseFrom ?? 'idle' : 'idle';
    }
    final act = t - a.arrive;
    if (act < 0 && poses.first == 'sleep') return 'idle';
    var n = 0;
    while (n + 1 < poses.length && act >= _poseAt[min(n + 1, 2)]) {
      n++;
    }
    return poses[n];
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final w = widget.size.width, h = widget.size.height;
    // 그림은 미리 만들어 두고, 매 프레임에는 자리와 모양만 바꾼다
    final art = {
      for (final a in _cast)
        a: {
          for (final p in {
            ...a.item.poses,
            ?a.poseFrom,
            if (a.item.isFriend) 'idle',
          })
            p: _fit(a.item, p, ArtImage(a.item.artOf(p), size: w * a.item.w)),
        },
    };
    final air = [
      if (widget.air != StageAir.none)
        for (var i = 0; i < _airCount; i++) _airImage(i),
    ];
    return AnimatedBuilder(
      animation: _clock,
      builder: (_, back) {
        final t = still ? _cutAt + 60 : _clock.value;
        final (fx, z) = _zoom(t);
        final since = t - _cutAt;
        final shake = _shake ? 3.5 * sin(since * 46) * exp(-since * 7) : 0.0;
        return Transform.translate(
          offset: Offset(shake, 0),
          child: Transform.scale(
            scale: z,
            alignment: Alignment(fx * 2 - 1, .3),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(child: back!),
                for (final a in _cast) ..._actor(a, art[a]!, t, w, h),
                if (!still)
                  for (final (i, img) in air.indexed)
                    _airborne(i, img, t, w, h),
              ],
            ),
          ),
        );
      },
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 380),
        // 앞 그림은 그대로 두고 새 그림이 위로 떠오른다 (사이가 어두워지지 않게)
        switchOutCurve: const Threshold(0),
        layoutBuilder: (now, old) =>
            Stack(fit: StackFit.expand, children: [...old, ?now]),
        child: widget.back,
      ),
    );
  }

  /// 착지하거나 자세를 바꾼 뒤의 말랑한 떨림 (0 에서 시작해 잦아든다).
  static double _jelly(double t, [double k = .13]) =>
      t <= 0 ? 0 : k * exp(-t * 6.5) * cos(t * 21);

  List<Widget> _actor(
    _Actor a,
    Map<String, Widget> art,
    double t,
    double w,
    double h,
  ) {
    final it = a.item;
    final (px, py, pw) = _placeOf(a, t);
    final size = w * pw;
    final k = size / 170;
    if (a.leaving && t > a.arrive) return const [];
    if (t < a.begin && a.bodyFrom == null && !a.fadeIn) return const [];

    var dx = 0.0, dy = 0.0, rot = 0.0, sx = 1.0, sy = 1.0, op = 1.0;
    final go = t - a.begin, act = t - a.arrive;

    if (a.pop) {
      final p = (go / .42).clamp(0.0, 1.0);
      sx = sy = max(.01, Curves.easeOutBack.transform(p));
      dy = 22 * k * (1 - p);
    }
    if (a.fadeIn) op = (go / .3).clamp(0, 1);
    if (a.fadeOut) {
      final p = (go / a.dur).clamp(0.0, 1.0);
      op = 1 - p;
      if (!it.isFriend) sx = sy = 1 - .4 * p;
    } else if (it.isFriend && a.dur > 0 && go >= 0 && act < 0) {
      // 가는 중: 폴짝폴짝 또는 뒤뚱뒤뚱. 걸음 수는 거리에 맞춘다
      final far = (a.to.$1 - a.from.$1).abs();
      final way = a.to.$1 > a.from.$1 ? 1 : -1;
      final p = go / a.dur;
      if (a.hops) {
        final n = max(1, (far / .3).round());
        final c = (p * n) % 1, up = sin(c * pi);
        final ground = pow(1 - up, 4).toDouble();
        dy = -(16 + 40 * min(.35, far)) * k * up;
        sy += .06 * up - .1 * ground;
        sx += -.03 * up + .07 * ground;
        rot = way * .07 * (.5 - c) * -1.4;
      } else {
        final n = max(2, (far / .13).round());
        final s = sin(p * n * pi);
        dy = -7 * k * s.abs();
        rot = .075 * s + way * .02;
      }
    }
    if (it.isFriend && act >= 0 && !a.leaving) {
      if (a.dur > 0) {
        final j = _jelly(act, a.hops ? .13 : .06);
        sy -= j;
        sx += j * .7;
      }
      // 자세가 바뀔 때마다 톡
      final poses = it.poses;
      for (var n = 0; n < poses.length; n++) {
        final s = act - _poseAt[min(n, 2)];
        if (s < 0) break;
        if (n == 0 && (a.poseFrom == null || a.poseFrom == poses[0])) continue;
        dy -= 13 * k * sin((s / .24).clamp(0, 1) * pi);
        final j = _jelly(s - .02, .09);
        sy -= j;
        sx += j * .7;
      }
      final m = _play(it, a.speaking, act, k);
      dx += m.dx;
      dy += m.dy;
      rot += m.rot;
      sx *= m.sx;
      sy *= m.sy;
    } else if (!it.isFriend && !a.leaving) {
      final m = _play(it, false, max(0, go - .4), k);
      dy += m.dy;
      rot += m.rot;
    }
    // 앞 컷에서 하던 모양에서 부드럽게 이어진다
    if (a.bodyFrom case final b?) {
      final p = ((t - a.start) / _blendT).clamp(0.0, 1.0);
      double mix(double x, double y) => x + (y - x) * p;
      dx = mix(b.dx, dx);
      dy = mix(b.dy, dy);
      rot = mix(b.rot, rot);
      sx = mix(b.sx, sx);
      sy = mix(b.sy, sy);
      op = mix(b.op, op);
    }
    a.body = (dx: dx, dy: dy, rot: rot, sx: sx, sy: sy, op: op);
    final pose = _poseOf(a, t);
    final turn = it.isFriend ? _turn(a, t) : 1.0;
    final big = 1 + .07 * _emph(a, t);
    final foot = h * py + size * .43;
    return [
      if (it.ripple)
        Positioned(
          left: w * px - size * .6,
          top: h * py + size * .2,
          width: size * 1.2,
          height: size * .42,
          child: Opacity(
            opacity: op * (.65 + .35 * sin(t * 2)),
            child: const DecoratedBox(
              decoration: ShapeDecoration(
                shape: OvalBorder(
                  side: BorderSide(color: Color(0xB3FFFFFF), width: 3),
                ),
              ),
            ),
          ),
        ),
      if (it.isFriend && it.move != StageMove.float)
        Positioned(
          left: w * px + dx - size * .27,
          top: foot - size * .05,
          width: size * .54,
          height: size * .1,
          child: Transform.scale(
            // 뛰어오르면 그림자가 작아진다
            scale: (1 + min(0, dy) / (120 * k)).clamp(.45, 1),
            child: Opacity(
              opacity: op * .2,
              child: const DecoratedBox(
                decoration: ShapeDecoration(
                  shape: OvalBorder(),
                  color: Color(0xFF2B2118),
                ),
              ),
            ),
          ),
        ),
      Positioned(
        key: ValueKey(a.key),
        left: w * px - size / 2 + dx,
        top: h * py - size / 2 + dy,
        width: size,
        height: size,
        child: Opacity(
          opacity: op.clamp(0, 1),
          child: Transform(
            alignment: it.isFriend ? const Alignment(0, .86) : Alignment.center,
            transform: Matrix4.rotationZ(rot)
              ..scaleByDouble(sx * big * turn, sy * big, 1, 1),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // 다음 자세도 미리 그려 둔다 (바뀌는 순간 깜박이지 않게)
                for (final MapEntry(:key, :value) in art.entries)
                  Opacity(
                    opacity: key == pose ? 1 : 0,
                    child: FittedBox(child: value),
                  ),
              ],
            ),
          ),
        ),
      ),
    ];
  }

  /// 앉은 자세는 화면을 꽉 채워 그려져 머리가 커 보인다: 선 자세의 머리 크기에 맞춘다.
  static const Map<String, double> _sit = {
    'dubu': .95,
    'nabi': .9,
    'dotori': .93,
    'mochi': .94,
    'danpung': .93,
    'kongtteok': .95,
    'porong': .88,
    'danbi': .86,
    'malang': .88,
    'dalong': .9,
  };

  /// 모든 자세를 왼쪽을 보게, 같은 몸 크기로 맞춘다 (발은 제자리).
  static Widget _fit(StageItem it, String pose, Widget child) {
    if (_facesRight.contains('${it.id}_$pose')) {
      child = Transform.flip(flipX: true, child: child);
    }
    final s = pose == 'sleep' ? _sit[it.id] : null;
    return s == null
        ? child
        : Transform.scale(
            scale: s,
            alignment: const Alignment(0, .88),
            child: child,
          );
  }

  /// 연기 하나. [t] 는 자리에 선 뒤 지난 시간.
  static ({double dx, double dy, double rot, double sx, double sy}) _play(
    StageItem it,
    bool speaking,
    double t,
    double k,
  ) {
    var dx = 0.0, dy = 0.0, rot = 0.0, sx = 1.0, sy = 1.0;
    t = max(0, t);
    if (!it.isFriend) {
      if (it.move == StageMove.float) {
        dy = 5 * sin(t * 2.2 + it.x * 9);
        rot = .08 * sin(t * 1.7 + it.x * 7);
      }
      if (it.move == StageMove.hop) {
        final p = (t % 1.5) / .45;
        if (p < 1) dy = -11 * sin(p * pi);
        rot = .06 * sin(t * 4);
      }
      return (dx: dx, dy: dy, rot: rot, sx: sx, sy: sy);
    }
    // 숨쉬기는 언제나
    final breath = sin(t * 2.7 + it.x * 5);
    sy += .014 * breath;
    sx -= .009 * breath;
    // 말하는 동안 통통
    final quiet = switch (it.move) {
      StageMove.sad || StageMove.sleepy || StageMove.shy => .35,
      _ => 1.0,
    };
    if (speaking && t < 2) {
      final p = sin(t * 11).abs() * (1 - t / 2) * quiet;
      dy -= 6 * k * p;
      sy += .035 * p;
      sx -= .02 * p;
    }
    switch (it.move) {
      case StageMove.still:
        break;
      case StageMove.float:
        dy += 6 * k * sin(t * 2.2);
        rot += .06 * sin(t * 1.6);
      case StageMove.shy:
        // 덜덜 떨다가 잠깐 멈춘다
        final on = t % 1.9 < 1.25 ? 1.0 : .15;
        dx += 1.8 * k * sin(t * 62) * on;
        sy -= .025;
        sx += .015;
      case StageMove.hop:
        // 세 번 폴짝, 한 숨 쉬고
        final c = t % 2.3;
        if (c < 1.23) {
          final p = (c % .41) / .41, up = sin(p * pi);
          dy -= 24 * k * up;
          final sq = pow(1 - up, 4).toDouble();
          sy += .05 * up - .11 * sq;
          sx += -.03 * up + .08 * sq;
          rot += .05 * sin(c / .41 * pi);
        }
      case StageMove.jump:
        // 움찔 → 껑충 → 착지
        if (t < .1) {
          sy -= .16 * (t / .1);
          sx += .1 * (t / .1);
        } else if (t < .52) {
          final up = sin((t - .1) / .42 * pi);
          dy -= 46 * k * up;
          sy += .1 * up;
          sx -= .06 * up;
        } else {
          final j = _jelly(t - .52, .15);
          sy -= j;
          sx += j * .7;
        }
      case StageMove.sad:
        final p = Curves.easeOut.transform((t / .8).clamp(0, 1));
        sy -= .06 * p;
        sx += .035 * p;
        rot += (it.x < .5 ? -1 : 1) * .035 * p + .012 * sin(t * 1.1);
      case StageMove.sleepy:
        // 꾸벅… 하고 화들짝
        final c = t % 3.2;
        final drop = c < 2.2
            ? Curves.easeIn.transform(c / 2.2)
            : 1 - Curves.easeOutBack.transform(((c - 2.2) / .35).clamp(0, 1));
        rot += .1 * drop;
        sy -= .05 * drop;
      case StageMove.laugh:
        final on = t % 2.2 < 1.3 ? 1.0 : 0.0;
        rot += .07 * sin(t * 19) * on;
        dy -= 8 * k * sin(t * 19).abs() * on;
      case StageMove.nod:
        final c = (t - .15) % 2.8;
        if (t > .15 && c < .72) {
          final p = sin(c / .36 * pi).abs();
          sy -= .075 * p;
          sx += .04 * p;
          dy += 2 * k * p;
        }
      case StageMove.look:
        // 왼쪽 … 오른쪽 … 두리번
        final v = sin(t * 2.4).clamp(-.6, .6) / .6;
        rot += .065 * v;
        dx += 7 * k * v;
      case StageMove.proud:
        final p = Curves.easeOutBack.transform((t / .45).clamp(0, 1));
        sy += .07 * p;
        sx += .07 * p;
        rot += .025 * sin(t * 2);
    }
    return (dx: dx, dy: dy, rot: rot, sx: sx, sy: sy);
  }

  // ---- 날리는 것

  int get _airCount => switch (widget.air) {
    StageAir.none => 0,
    StageAir.butterfly => 2,
    StageAir.snow => 14,
    _ => 9,
  };

  static double _r(int i, int s) {
    final v = sin(i * 127.1 + s * 311.7) * 43758.5453;
    return v - v.floorToDouble();
  }

  double _airSize(int i) => switch (widget.air) {
    StageAir.butterfly => 34,
    StageAir.petal => 13 + 8 * _r(i, 1),
    StageAir.snow => 9 + 10 * _r(i, 1),
    _ => 14 + 12 * _r(i, 1),
  };

  Widget _airImage(int i) => Image.asset(
    'assets/art/fx/${widget.air.art}.webp',
    width: _airSize(i),
    height: _airSize(i),
    errorBuilder: (_, _, _) => const SizedBox.shrink(),
  );

  Widget _airborne(int i, Widget img, double t, double w, double h) {
    final a = _r(i, 2), b = _r(i, 3), c = _r(i, 4);
    double x, y, rot = 0, op = 1, sx = 1;
    switch (widget.air) {
      case StageAir.petal || StageAir.snow:
        final snow = widget.air == StageAir.snow;
        final p = (t / (snow ? 9 + 5 * b : 7 + 4 * b) + a) % 1;
        x = (c + (snow ? .03 : .16) * p + .035 * sin(t * 1.3 + i)) * w;
        y = (-.06 + .92 * p) * h;
        rot = snow ? t * .5 : t * (1 + b) + i;
        op = (p < .85 ? 1 : (1 - p) / .15) * (snow ? .9 : .85);
      case StageAir.butterfly:
        final q = t * (.32 + .1 * b) + i * 2.4;
        x = (.5 + .46 * sin(q)) * w;
        y = (.3 + .1 * sin(q * 2.3 + i) + .02 * sin(t * 6)) * h;
        rot = .22 * cos(q);
        sx = .45 + .55 * sin(t * 15 + i).abs();
      default:
        final glow = widget.air == StageAir.glow;
        x = (c + .04 * sin(t * .7 + i)) * w;
        y = (.12 + .56 * b + .025 * sin(t * .9 + i * 2)) * h;
        op = pow(
          sin(t * (glow ? .9 : 1.5) + i * 1.9).abs(),
          glow ? 1 : 3,
        ).toDouble();
    }
    return Positioned(
      left: x,
      top: y,
      child: IgnorePointer(
        child: Opacity(
          opacity: op.clamp(0, 1),
          child: Transform.rotate(
            angle: rot,
            child: Transform.scale(scaleX: sx, child: img),
          ),
        ),
      ),
    );
  }
}
