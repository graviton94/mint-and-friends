import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../services/audio_service.dart';
import 'story_fx.dart';

/// 장면에 세우는 것의 연기 (D-317 → D-319).
/// 가만히 · 둥실 · 덜덜 · 폴짝폴짝 · 깜짝 · 시무룩 · 꾸벅꾸벅 · 깔깔 · 끄덕 · 두리번 · 으쓱
/// · 숙이기 · 휙 던지기 · 하품 · 살랑살랑(모두 같은 박자).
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
  bow,
  toss,
  yawn,
  sway,
}

/// 물건이 나오는 모양: 톡 튀어나오기 · 옆에서 밀려 들어오기 · 위에서 떨어지기 · 바닥에서 솟기 · 스르르.
enum StageEnter { pop, slide, drop, rise, fade }

/// 한 줄 안에서 이어지는 연기 (행동 → 말 → 반응). [at] 은 줄이 시작된 뒤의 초.
class StageBeat {
  const StageBeat(this.at, {this.move, this.pose, this.face});
  final double at;
  final StageMove? move;
  final String? pose, face;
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
    this.enter = StageEnter.pop,
    this.delay = 0,
    this.beats = const [],
    this.hold,
    this.keys = const [],
    this.loop = 0,
    this.steam = 0,
    this.glow = 0,
    this.shadow,
  });

  /// 스스로 내는 빛 (밤에도 어두워지지 않는다).
  final double glow;

  /// 물건이 나오는 모양 · 줄이 시작되고 나서 나올 때까지의 초 (친구에게도).
  final StageEnter enter;
  final double delay;

  /// 줄 안에서 이어지는 연기 (친구).
  final List<StageBeat> beats;

  /// 이 친구가 들고 오거나 끌고 온다 (들어오는 동안 함께 움직인다).
  final String? hold;

  /// 물건이 지나가는 길 · 되풀이하는 초.
  final List<StageKey> keys;
  final double loop;

  /// 위로 오르는 김의 세기 · 바닥 그림자 (없으면 알아서).
  final double steam;
  final bool? shadow;

  /// 입은 옷 (의상 id). 없으면 평소 옷.
  final String? look;

  /// 친구 id 또는 [StageArt].
  final String id;
  final double x, y, w;

  /// 친구 자세: idle · happy · wave · sleep. 'idle>wave' 처럼 쓰면 말하는 동안 차례로 바뀐다.
  final String pose;
  final StageMove move;

  /// 보는 쪽: to = 말하는 친구(혼자면 소품), away = 등 돌림, left · right. 'away>to' 처럼 쓰면 차례로 돌아선다.
  final String face;

  /// 아래에 물결 고리를 그린다.
  final bool ripple;

  bool get isFriend => !id.startsWith('*') && !id.contains(':');
  List<String> get poses => isFriend ? pose.split('>') : const [''];

  /// 이 줄에서 쓰는 모든 자세 (미리 읽어 둘 그림).
  Set<String> get allPoses => {...poses, for (final b in beats) ?b.pose};

  /// 바닥에 서 있는 것인지 (그림자가 지고, 발을 축으로 움직인다).
  bool get grounded =>
      shadow ??
      (move != StageMove.float &&
          !ripple &&
          (isFriend || const {'d', 's', 'i'}.contains(id[0])));

  ArtRef artOf(String pose) => switch (id) {
    StageArt.page => Art.icon('diary_page'),
    StageArt.leaf => Art.item(Chain.flower, 4),
    _ when id.contains(':') => ArtRef(
      'assets/art/${switch (id[0]) {
        'd' => 'decor',
        'i' => 'items',
        'k' => 'icons',
        's' => 'souvenirs',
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
  butterfly('butterfly_open'),
  leaf('maple_leaf');

  const StageAir(this.art);
  final String art;

  static StageAir of(String area) => switch (area) {
    'yard' ||
    'orchard' ||
    'candy_village' ||
    'bamboo_garden' ||
    'ev_bloom' => petal,
    'greenhouse' || 'ev_leafy' => butterfly,
    'ev_camp' || 'ev_harvest' => leaf,
    'ev_meteor' => none,
    'ev_snowfest' ||
    'snow_village' ||
    'hot_spring' ||
    'ev_onsen' ||
    'ev_cocoa' => snow,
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
    this.pan,
    this.set = const StageSet(),
    this.cues = const [],
    this.drops = const [],
  });
  final List<(double, double, double)> drops;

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

  /// 정원 배경의 가로 자리 (0 ~ 1). 배경이 정원이 아니면 없음.
  final double? pan;

  /// 무대 장치: 불빛 · 김 · 뒤에 서 있는 장식 · 앞쪽 흐린 층 · 저무는 정도.
  final StageSet set;

  /// 이 줄에서 행동에 맞춰 나는 소리.
  final List<StageCue> cues;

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

  /// 옆에서 바닥을 따라 움직이는 소품 (밀려 들어오거나 친구가 끌고 온다).
  bool slide = false;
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
  double _zoomT = 1.15;
  bool _open = false;

  /// 배경의 가로 자리와 저무는 정도: 앞 컷 → 이번 컷.
  double _pan0 = .5, _pan1 = .5, _dusk0 = 0, _dusk1 = 0;
  double _openAt = 0;
  int _cued = 0;

  /// 맨 앞에 걸리는 흐린 장식.
  ui.Image? _front;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) {
      _clock.value = d.inMicroseconds / 1e6;
      if (!_open && (widget.ready || _clock.value > 1.5)) {
        setState(() => _direct(first: true));
      }
      if (_open) _cue();
    })..start();
    _pan0 = _pan1 = widget.pan ?? .5;
    _dusk0 = _dusk1 = widget.set.duskAt(widget.cut);
    final (fx, z) = _aim();
    _fx0 = _fx1 = fx;
    // 첫 컷은 조금 가까이에서 시작해 정원이 눈에 들어온다
    _z0 = _z1 = z + (widget.items.isEmpty ? 0 : .07);
    if (widget.set.front case final f?) {
      softened(f).then((img) {
        if (!mounted) return img?.dispose();
        setState(() => _front = img);
      });
    }
  }

  /// 행동에 맞춘 소리. 줄을 넘기면 남은 소리는 나지 않는다.
  void _cue() {
    final cues = widget.cues;
    while (_cued < cues.length && _clock.value - _cutAt >= cues[_cued].$1) {
      sfx(cues[_cued++].$2);
    }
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
    _front?.dispose();
    super.dispose();
  }

  /// 이번 컷의 배우를 정한다: 남은 배우는 지금 있는 데서 새 자리로 가고, 새 배우는 가까운 쪽에서 걸어 들어오고,
  /// 빠진 배우는 돌아서서 걸어 나간다. 대사를 빨리 넘겨도 하던 동작에서 이어진다.
  void _direct({bool first = false}) {
    if (!_open) _openAt = _clock.value;
    _open = true;
    final now = _clock.value;
    final z = _zoom(now), pan = _panAt(now), dusk = _duskAt(now);
    final rain = _rainAt(now);
    final items = widget.items;
    final friends = items.where((i) => i.isFriend).toList();
    _cast.removeWhere((a) => a.leaving && now > a.arrive);
    final count = <String, int>{};
    final next = <_Actor>[];
    final ids = {for (final i in items) i.id};
    final swap = _cast.any((a) => a.item.isFriend && !ids.contains(a.item.id));
    final early = first && now < .5;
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
            ? (.34 + far * 1.25).clamp(.4, 1.05)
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
          ..begin = now + (first ? .35 : .12) + .09 * news++ + it.delay;
        // 창이 열리는 동안이면 이미 놓여 있던 것처럼
        if (early && it.enter == StageEnter.fade) a.begin = now - 1;
        switch (it.enter) {
          case StageEnter.pop || StageEnter.rise || StageEnter.drop:
            a.pop = true;
          case StageEnter.fade:
            a.fadeIn = true;
          case StageEnter.slide:
            final x = it.x < .5 ? -it.w * .6 : 1 + it.w * .6;
            a
              ..slide = true
              ..from = (x, it.y, it.w)
              ..dur = (.5 + (it.x - x).abs() * .8).clamp(.7, 1.3);
        }
      } else if (it.enter == StageEnter.fade ||
          first &&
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
          ..begin = early ? now - 1 : now;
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
              .14 * news++ +
              it.delay
          ..dur = (.42 + (it.x - x).abs() * .78).clamp(.6, 1.15);
        a.faces.add((now - 1, -side));
        _look(a, to, a.arrive - .02);
      }
      next.add(a);
    }
    // 들고 오거나 끌고 오는 물건은 그 친구와 나란히 움직인다
    for (final a in next) {
      final by = a.item.hold;
      if (by == null) continue;
      final f = next.where((b) => b.item.id == by).firstOrNull;
      if (f == null || f.dur <= 0) continue;
      a
        ..pop = false
        ..fadeIn = false
        ..slide = true
        ..from = (
          f.from.$1 + a.item.x - f.item.x,
          a.item.y,
          a.poseFrom == null ? a.item.w : a.from.$3,
        )
        ..begin = f.begin
        ..dur = f.dur;
    }
    for (final a in next) {
      for (final b in a.item.beats) {
        if (b.face case final f?) {
          a.faces.add((
            max(now + b.at, a.arrive),
            _way(f, _target(a.item, friends)),
          ));
        }
      }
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
          ..dur = (.36 + (x - p.$1).abs() * .7).clamp(.5, 1.0);
        a.faces.add((now, side));
      }
      next.insert(0, a);
    }
    _cast
      ..clear()
      ..addAll(next);

    _cutAt = now;
    _fx0 = z.$1;
    _z0 = z.$2;
    final aim = _aim();
    _fx1 = aim.$1;
    _z1 = aim.$2;
    _zoomT = first ? 1.7 : 1.15;
    _pan0 = pan;
    _pan1 = widget.pan ?? pan;
    _rain0 = rain;
    _rain1 = widget.set.rainAt(widget.cut);
    _dusk0 = dusk;
    _dusk1 = widget.set.duskAt(widget.cut);
    _cued = 0;
  }

  /// 이번 컷에서 화면이 볼 자리 (가로) · 크기.
  (double, double) _aim() {
    final friends = widget.items.where((i) => i.isFriend).toList();
    final talker = friends.where((i) => i.id == widget.who).firstOrNull;
    final zoom = widget.set.zoom;
    final fx = talker?.x ?? .5;
    final want = zoom != null
        ? zoom[min(widget.cut, zoom.length - 1)]
        : talker == null
        ? 1.0
        : friends.length > 1
        ? 1.05
        : 1.075;
    // 다가가도 양쪽 끝에 선 친구와 물건이 화면 밖으로 잘리지 않는 만큼만
    final slide = (fx - .5) * .05;
    var most = 1.12;
    for (final f in widget.items.where((i) => i.grounded)) {
      final half = f.w * (f.isFriend ? .36 : .42);
      for (final side in [f.x - half, f.x + half]) {
        if (side < 0 || side > 1) continue;
        final off = side - fx;
        final room = (off < 0 ? .005 : .995) + slide - fx;
        if (off.abs() > .05) most = min(most, room / off);
      }
    }
    _push = (most - want).clamp(0, .03);
    return (fx, max(1, min(want, most)));
  }

  double _push = .03;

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
      a.faces.add((at + n * .95, _way(f, to)));
    }
  }

  static int _way(String face, int to) => switch (face) {
    'away' => -to,
    'left' => -1,
    'right' => 1,
    _ => to,
  };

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

  /// 말하는 친구에게 천천히 다가가고, 다가간 뒤에도 아주 조금씩 계속 가까워진다.
  (double, double) _zoom(double t) {
    final s = max(0.0, t - _cutAt);
    final p = Curves.easeInOutCubic.transform((s / _zoomT).clamp(0, 1));
    final push = widget.items.isEmpty || !_open ? 0 : _push * (1 - exp(-s / 6));
    return (_fx0 + (_fx1 - _fx0) * p, _z0 + (_z1 - _z0) * p + push);
  }

  double _slow(double t, double sec) => _open
      ? Curves.easeInOutCubic.transform(((t - _cutAt) / sec).clamp(0, 1))
      : 1;
  double _panAt(double t) => _pan0 + (_pan1 - _pan0) * _slow(t, 1.4);
  double _rain0 = 0, _rain1 = 0;
  double _rainAt(double t) => _rain0 + (_rain1 - _rain0) * _slow(t, 1.2);
  double _duskAt(double t) => _dusk0 + (_dusk1 - _dusk0) * _slow(t, 3);

  /// 배경 그림이 놓이는 자리 (무대 [w] × [h] 를 덮는다).
  static Rect backRect(double w, double h, double pan) {
    final k = max(1.0, w / (h * 1.5));
    final bw = h * 1.5 * k, bh = h * k;
    return Rect.fromLTWH(-pan * (bw - w), -(bh - h) / 2, bw, bh);
  }

  /// 층마다 다른 깊이: [depth] 가 작을수록 멀다 (덜 움직인다).
  Matrix4 _layer(double t, double depth) {
    final (fx, z) = _zoom(t);
    final w = widget.size.width, h = widget.size.height;
    final s = 1 + (z - 1) * depth;
    final ox = fx * w, oy = h * .66;
    // 배경은 옆으로 밀지 않는다 (화면 끝이 비지 않게). 배경의 가로 자리는 [_panAt]
    final slide = depth <= .5 ? 0.0 : -(fx - .5) * .05 * depth * w;
    return Matrix4.identity()
      ..translateByDouble(ox + slide, oy, 0, 1)
      ..scaleByDouble(s, s, 1, 1)
      ..translateByDouble(-ox, -oy, 0, 1);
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

  static double _beatAt(_Actor a, StageBeat b) => max(a.start + b.at, a.arrive);

  /// 이 줄에서 자세가 바뀌는 때.
  static List<(double, String)> _poseTimes(_Actor a) {
    final out = [
      for (final (n, p) in a.item.poses.indexed)
        (a.arrive + _poseAt[min(n, 2)], p),
    ];
    for (final b in a.item.beats) {
      if (b.pose case final p?) {
        final at = _beatAt(a, b);
        out
          ..removeWhere((x) => x.$1 >= at)
          ..add((at, p));
      }
    }
    return out;
  }

  /// 지금 자세. 걷는 동안에는 앉아 자지 않는다.
  static String _poseOf(_Actor a, double t) {
    final poses = a.item.poses;
    if (!a.item.isFriend) return poses.first;
    if (a.leaving) {
      return a.fadeOut ? a.poseFrom ?? 'idle' : 'idle';
    }
    if (t < a.arrive && poses.first == 'sleep') return 'idle';
    var pose = poses.first;
    for (final (at, p) in _poseTimes(a)) {
      if (t >= at) pose = p;
    }
    return pose;
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _still = still;
    final w = widget.size.width, h = widget.size.height;
    final set = widget.set, garden = widget.pan != null;
    // 그림은 미리 만들어 두고, 매 프레임에는 자리와 모양만 바꾼다
    final art = {
      for (final a in _cast)
        a: {
          for (final p in {
            ...a.item.allPoses,
            ?a.poseFrom,
            if (a.item.isFriend) 'idle',
          })
            p: _fit(a.item, p, ArtImage(a.item.artOf(p), size: w * a.item.w)),
        },
    };
    final snow = widget.air == StageAir.snow;
    final air = [
      if (widget.air != StageAir.none)
        for (var i = 0; i < _airCount; i++) _airImage(i),
    ];
    final pieces = garden && set.pieces.isNotEmpty
        ? _pieces(w, h)
        : const SizedBox.shrink();
    return AnimatedBuilder(
      animation: _clock,
      builder: (_, back) {
        final t = still ? _cutAt + 60 : _clock.value;
        _shadows.clear();
        _fx.clear();
        _glows.clear();
        final cast = [for (final a in _cast) ..._actor(a, art[a]!, t, w, h)];
        return Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            Transform(transform: _layer(t, .5), child: back),
            if (garden)
              _paint((c, s) {
                c.save();
                c.transform(_layer(t, .5).storage);
                final r = backRect(w, h, _panAt(t));
                if (!still) {
                  for (final m in set.steam) {
                    paintSteam(
                      c,
                      t,
                      r.left + m.x * r.width,
                      r.top + m.y * r.height,
                      m.w * r.width,
                      .5,
                    );
                  }
                }
                c.restore();
                if (snow && !still) paintSnow(c, t, s, near: false);
              }),
            if (garden && set.pieces.isNotEmpty)
              Transform(transform: _layer(t, .8), child: pieces),
            Transform(
              transform: _layer(t, 1),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  _paint((c, _) {
                    for (final f in _shadows) {
                      f(c);
                    }
                  }),
                  ...cast,
                  if (!still)
                    _paint((c, _) {
                      for (final f in _fx) {
                        f(c);
                      }
                    }),
                  if (!still)
                    for (final (i, img) in air.indexed)
                      _airborne(i, img, t, w, h),
                ],
              ),
            ),
            if (garden)
              _paint((c, s) {
                _paintFront(c, t, w, h);
                if (snow && !still) paintSnow(c, t, s, near: true);
                final dusk = _duskAt(t);
                if (dusk > 0) {
                  c.drawRect(
                    (Offset.zero & s).inflate(40),
                    Paint()
                      ..color = Color.lerp(
                        const Color(0xFFFFFFFF),
                        set.dark,
                        dusk,
                      )!
                      ..blendMode = BlendMode.modulate,
                  );
                }
                _paintLights(c, still ? 0 : t, t, w, h, dusk);
                c.save();
                c.transform(_layer(t, 1).storage);
                for (final f in _glows) {
                  f(c);
                }
                c.restore();
                if (still) return;
                final rain = _rainAt(t);
                if (rain > 0) paintRain(c, t, Size(w, h), rain);
                if (widget.set.meteorAt(widget.cut) case final m when m > 0)
                  paintMeteors(c, t, Size(w, h), m);
                if (widget.drops.isNotEmpty) {
                  c.save();
                  c.transform(_layer(t, 1).storage);
                  for (final (at, x, y) in widget.drops) {
                    paintDrop(c, t - _cutAt - at, Offset(w * x, h * y), w);
                  }
                  c.restore();
                }
              }),
          ],
        );
      },
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 600),
        // 앞 그림은 그대로 두고 새 그림이 위로 떠오른다 (사이가 어두워지지 않게)
        switchOutCurve: const Threshold(0),
        layoutBuilder: (now, old) =>
            Stack(fit: StackFit.expand, children: [...old, ?now]),
        child: widget.back,
      ),
    );
  }

  bool _still = false;

  /// 이번 프레임에 그릴 그림자 · 눈가루 · 입김 · 김.
  final List<void Function(Canvas)> _shadows = [], _fx = [], _glows = [];

  static Widget _paint(void Function(Canvas c, Size s) draw) => Positioned.fill(
    child: IgnorePointer(child: CustomPaint(painter: StagePaint(draw))),
  );

  /// 바닥 그림자: 넓고 옅은 것과 발밑의 짙은 것, 가장자리는 부드럽게.
  void _shade(Canvas c, Offset o, double rx, double a) {
    final color = widget.set.frost
        ? const Color(0xFF55609F)
        : const Color(0xFF33240F);
    SoftDot.draw(c, o, rx * 1.5, rx * .34, color, .42 * a);
    SoftDot.draw(c, o, rx * .95, rx * .19, color, .5 * a);
  }

  /// 친구들 뒤에 서 있는 장식.
  Widget _pieces(double w, double h) => Stack(
    clipBehavior: Clip.none,
    children: [
      _paint((c, _) {
        for (final p in widget.set.pieces) {
          _shade(
            c,
            Offset(w * p.x, h * p.y + w * p.w * .41),
            w * p.w * .44,
            .85,
          );
        }
      }),
      for (final p in widget.set.pieces)
        Positioned(
          left: w * (p.x - p.w / 2),
          top: h * p.y - w * p.w / 2,
          child: ArtImage(StageItem(p.id, 0, 0, 0).artOf(''), size: w * p.w),
        ),
    ],
  );

  /// 앞쪽의 흐릿한 풀숲: 양쪽 아래 구석에 걸리고, 장면이 열릴 때 옆으로 비켜난다.
  void _paintFront(Canvas c, double t, double w, double h) {
    final img = _front;
    if (img == null) return;
    final open = _open
        ? 1 - Curves.easeInOutCubic.transform(((t - _openAt) / 2).clamp(0, 1))
        : 1.0;
    c.save();
    c.transform(_layer(t, 1.8).storage);
    final size = w * (.6 + .16 * open);
    final y = h * (.805 + .02 * open);
    final paint = Paint()
      ..filterQuality = FilterQuality.medium
      ..colorFilter = ColorFilter.mode(
        widget.set.frost ? const Color(0xFFD5D3F0) : const Color(0xFFC6CFAE),
        BlendMode.modulate,
      );
    final src = Rect.fromLTWH(
      0,
      0,
      img.width.toDouble(),
      img.height.toDouble(),
    );
    final sway = _still ? 0.0 : sin(t * .8) * w * .004;
    for (final right in const [false, true]) {
      final x = right
          ? w * (.80 - .24 * open) + sway
          : -size + w * (.20 + .24 * open) + sway;
      c.drawImageRect(
        img,
        src,
        Rect.fromLTWH(x, y + (right ? h * .02 : 0), size, size),
        paint,
      );
    }
    c.restore();
  }

  /// 불빛: 저물수록 밝아지고 살짝 일렁인다.
  void _paintLights(
    Canvas c,
    double beat,
    double t,
    double w,
    double h,
    double dusk,
  ) {
    final set = widget.set;
    final r = backRect(w, h, _panAt(t));
    if (set.sun) {
      SoftDot.draw(
        c,
        Offset(w * .06, h * .02),
        w * .95,
        w * .95,
        const Color(0xFFFFE6A0),
        .24 + .03 * sin(beat * .6),
        light: true,
      );
    }
    c.save();
    c.transform(_layer(t, .5).storage);
    for (final (i, l) in set.lights.indexed) {
      final o = Offset(r.left + l.x * r.width, r.top + l.y * r.height);
      final a = l.a * (.32 + 1.15 * dusk) * flicker(beat + i * 3);
      final size = l.r * r.height;
      SoftDot.draw(c, o, size, size, l.color, a, light: true);
      SoftDot.draw(
        c,
        o,
        size * (1.7 + dusk),
        size * (1.7 + dusk),
        l.color,
        a * .4,
        light: true,
      );
    }
    c.restore();
    // 저녁 공기에 떠오르는 불빛 알갱이
    final motes = set.motesAt(widget.cut);
    if (motes > 0 && !_still) {
      final m = motes * _slow(t, 1.6);
      for (var i = 0; i < 18; i++) {
        final life = 4.5 + 3 * stageRnd(i, 21);
        final u = (t / life + stageRnd(i, 22)) % 1;
        final o = Offset(
          w * (.04 + .92 * stageRnd(i, 23)) + sin(t * .7 + i * 2) * w * .03,
          h * (.86 - .52 * u),
        );
        final a = m * sin(u * pi) * (.6 + .4 * sin(t * 2.1 + i * 1.7));
        SoftDot.draw(
          c,
          o,
          w * .026,
          w * .026,
          const Color(0xFFFFB860),
          a * .6,
          light: true,
        );
        SoftDot.draw(
          c,
          o,
          w * .009,
          w * .009,
          const Color(0xFFFFF1C8),
          a,
          light: true,
        );
      }
    }
    c.save();
    c.transform(_layer(t, .8).storage);
    for (final (i, p) in set.pieces.indexed) {
      final size = w * p.w;
      if (p.steam > 0 && !_still) {
        paintSteam(
          c,
          t + i,
          w * p.x,
          h * p.y - size * .3,
          size * .3,
          .5 * p.steam,
        );
      }
      final up = p.light;
      if (up == null) continue;
      final o = Offset(w * p.x, h * p.y + size * up);
      final a = (.10 + .42 * dusk) * flicker(beat + i * 2 + 5);
      SoftDot.draw(
        c,
        o,
        size * .5,
        size * .5,
        const Color(0xFFFFC070),
        a,
        light: true,
      );
      SoftDot.draw(
        c,
        o,
        size * 1.25,
        size * 1.25,
        const Color(0xFFFFA64D),
        a * .5,
        light: true,
      );
      // 바닥에 떨어진 불빛
      SoftDot.draw(
        c,
        Offset(o.dx, h * p.y + size * .46),
        size * 1.3,
        size * .34,
        const Color(0xFFFFB45E),
        a * .7,
        light: true,
      );
    }
    c.restore();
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

    final foot = h * py + size * .43;
    void puff(double at, [double power = 1]) {
      final s = t - at;
      if (s < 0 || s > .6 || _still) return;
      final o = Offset(w * px, foot);
      _fx.add((c) => paintPuff(c, s, o, size, widget.set.frost, power));
    }

    if (a.pop) {
      switch (it.enter) {
        case StageEnter.drop:
          final p = (go / .5).clamp(0.0, 1.0);
          dy = -h * .8 * (1 - p * p) - 14 * k * stageBounce(go - .5);
          final j = _jelly(go - .5, .1);
          sy -= j;
          sx += j * .7;
          puff(a.begin + .5);
        case StageEnter.rise:
          final p = (go / .55).clamp(0.0, 1.0);
          sy = max(.02, Curves.easeOutBack.transform(p));
          sx = .7 + .3 * Curves.easeOut.transform(p);
          puff(a.begin + .05);
        default:
          final p = (go / .42).clamp(0.0, 1.0);
          sx = sy = max(.01, Curves.easeOutBack.transform(p));
          dy = 22 * k * (1 - p);
      }
    }
    if (a.slide && act < 0 && go > 0) {
      // 눈 위로 끌려오며 조금 흔들린다
      rot = .022 * sin(go * 13);
      puff(t - (go % .3), .55);
    }
    if (a.slide) puff(a.arrive, .8);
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
        final step = (p * n).floor();
        if (step > 0) puff(a.begin + a.dur * step / n);
      } else {
        final n = max(2, (far / .13).round());
        final s = sin(p * n * pi);
        dy = -7 * k * s.abs();
        rot = .075 * s + way * .02;
        final step = (p * n).floor();
        if (step > 0) puff(a.begin + a.dur * step / n, .6);
      }
    }
    if (it.isFriend && act >= 0 && !a.leaving) {
      if (a.dur > 0) {
        final j = _jelly(act, a.hops ? .13 : .06);
        sy -= j;
        sx += j * .7;
        puff(a.arrive, a.hops ? 1 : .7);
      }
      // 자세가 바뀔 때마다 톡
      for (final (n, (at, p)) in _poseTimes(a).indexed) {
        final s = t - at;
        if (s < 0) break;
        if (n == 0 && (a.poseFrom == null || a.poseFrom == p)) continue;
        dy -= 13 * k * sin((s / .24).clamp(0, 1) * pi);
        final j = _jelly(s - .02, .09);
        sy -= j;
        sx += j * .7;
      }
      // 줄 안에서 이어지는 연기: 앞 연기에서 부드럽게 넘어간다
      var move = it.move, from = a.arrive;
      StageMove? before;
      var beforeFrom = from;
      for (final b in it.beats) {
        final at = _beatAt(a, b);
        if (b.move == null || t < at) continue;
        before = move;
        beforeFrom = from;
        move = b.move!;
        from = at;
      }
      final sync = t - a.start;
      var m = _play(it, move, a.speaking, t - from, act, sync, k);
      final q = ((t - from) / .2).clamp(0.0, 1.0);
      if (before != null && q < 1) {
        final b = _play(it, before, a.speaking, t - beforeFrom, act, sync, k);
        double mix(double x, double y) => x + (y - x) * q;
        m = (
          dx: mix(b.dx, m.dx),
          dy: mix(b.dy, m.dy),
          rot: mix(b.rot, m.rot),
          lean: mix(b.lean, m.lean),
          sx: mix(b.sx, m.sx),
          sy: mix(b.sy, m.sy),
        );
      }
      dx += m.dx;
      dy += m.dy;
      rot += m.rot + m.lean * _faceOf(a, t);
      sx *= m.sx;
      sy *= m.sy;
      if (move == StageMove.jump) puff(from + .52);
      if (move == StageMove.hop) {
        final c = (t - from) % 2.3;
        if (c >= .41 && c < 1.83) puff(t - c + .41 * min(3, c ~/ .41));
      }
      // 추운 곳에서는 말하는 친구의 입김이 하얗다
      if (widget.set.frost && a.speaking && !_still && act > .1) {
        final s = (act - .1) % 2.7, way = _faceOf(a, t).toDouble();
        final mouth = Offset(
          w * px + dx + way * size * (it.id == 'kwak' ? .33 : .17),
          h * py + dy - size * .12,
        );
        _fx.add((c) => paintBreath(c, s, mouth, way, size));
      }
    } else if (!it.isFriend && !a.leaving) {
      final m = _play(it, it.move, false, max(0, go - .4), act, t - a.start, k);
      dy += m.dy;
      rot += m.rot;
      sx *= m.sx;
      sy *= m.sy;
      if (it.keys.isNotEmpty) {
        final s = stageSpot(
          it.keys,
          _still ? it.keys.last.at : t - a.start,
          _still ? 0 : it.loop,
        );
        dx += s.dx * w;
        dy += s.dy * h - size * .13 * stageBounce(s.land);
        rot += s.turn * 2 * pi;
        sx *= s.size;
        sy *= s.size;
        op *= s.op;
        if (s.land >= 0 && it.grounded) puff(t - s.land, .7);
      }
    }
    // 앞 컷에서 하던 모양에서 부드럽게 이어진다
    if (a.bodyFrom case final b?) {
      final p = ((t - a.start) / (it.isFriend ? _blendT : .3)).clamp(0.0, 1.0);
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
    if (it.steam > 0 && !_still && !a.leaving) {
      final o = Offset(w * px + dx, h * py + dy - size * .3 * sy);
      final a = .55 * it.steam * op * (go / .8).clamp(0, 1);
      _fx.add((c) => paintSteam(c, t, o.dx, o.dy, size * .34, a));
    }
    if (it.glow > 0) {
      final o = Offset(w * px + dx, h * py + dy - size * .06);
      final r = size * sx.abs(), on = op * (go / .3).clamp(0.0, 1.0);
      final a = it.glow * on * (_still ? 1 : flicker(t));
      _glows.add((c) {
        SoftDot.draw(
          c,
          o,
          r * .95,
          r * .95,
          const Color(0xFFFFB347),
          .34 * a,
          light: true,
        );
        SoftDot.draw(
          c,
          o,
          r * .42,
          r * .42,
          const Color(0xFFFFE7A0),
          .55 * a,
          light: true,
        );
      });
    }
    if (it.grounded) {
      // 뛰어오르면 그림자가 작아진다
      final up = (1 + min(0, dy) / (130 * k)).clamp(.4, 1.0);
      final o = Offset(w * px + dx, foot - size * (it.isFriend ? 0 : .02));
      final rx = size * (it.isFriend ? .27 : .42) * up * min(1, sx.abs());
      final a = op * (.5 + .5 * up);
      _shadows.add((c) => _shade(c, o, rx, a));
    }
    // 바닥에 선 소품은 발을 축으로, 구르고 날아가는 것은 가운데를 축으로 움직인다
    final feet = it.isFriend || it.grounded && it.keys.isEmpty;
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
      Positioned(
        key: ValueKey(a.key),
        left: w * px - size / 2 + dx,
        top: h * py - size / 2 + dy,
        width: size,
        height: size,
        child: Opacity(
          opacity: op.clamp(0, 1),
          child: Transform(
            alignment: feet ? const Alignment(0, .86) : Alignment.center,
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
  /// [talk] 는 말을 시작한 뒤, [sync] 는 줄이 시작된 뒤의 초 (모두 같은 박자로 움직일 때).
  static ({double dx, double dy, double rot, double lean, double sx, double sy})
  _play(
    StageItem it,
    StageMove move,
    bool speaking,
    double t,
    double talk,
    double sync,
    double k,
  ) {
    var dx = 0.0, dy = 0.0, rot = 0.0, lean = 0.0, sx = 1.0, sy = 1.0;
    t = max(0, t);
    talk = max(0, talk);
    if (!it.isFriend) {
      if (move == StageMove.sway) rot = .06 * sin(sync * 2.6);
      if (move == StageMove.jump && t < .5) dy = -16 * sin(t / .5 * pi);
      if (move == StageMove.shy) rot = .03 * sin(t * 30) * exp(-t * 2.5);
      if (move == StageMove.float) {
        dy = 5 * sin(t * 2.2 + it.x * 9);
        rot = .08 * sin(t * 1.7 + it.x * 7);
      }
      if (move == StageMove.hop) {
        final p = (t % 1.5) / .45;
        if (p < 1) dy = -11 * sin(p * pi);
        rot = .06 * sin(t * 4);
      }
      return (dx: dx, dy: dy, rot: rot, lean: lean, sx: sx, sy: sy);
    }
    // 숨쉬기는 언제나
    final breath = sin(t * 2.7 + it.x * 5);
    sy += .014 * breath;
    sx -= .009 * breath;
    // 가만히 서 있어도 무게를 이쪽저쪽으로 옮긴다
    rot += .010 * sin(t * .95 + it.x * 11);
    dx += 1.4 * k * sin(t * .95 + it.x * 11);
    // 말하는 동안 통통
    final quiet = switch (move) {
      StageMove.sad || StageMove.sleepy || StageMove.shy => .35,
      _ => 1.0,
    };
    if (speaking && talk < 2) {
      final p = sin(talk * 11).abs() * (1 - talk / 2) * quiet;
      dy -= 6 * k * p;
      sy += .035 * p;
      sx -= .02 * p;
    }
    switch (move) {
      case StageMove.still:
        // 듣는 친구는 이따금 고개를 끄덕인다
        final c = (t - 1.1) % 4.6;
        if (!speaking && t > 1.1 && c < .62) {
          final p = sin(c / .31 * pi).abs();
          sy -= .035 * p;
          sx += .02 * p;
        }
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
      case StageMove.bow:
        // 앞으로 푹 숙였다가 일어선다
        final p = t < .28
            ? Curves.easeOut.transform(t / .28)
            : 1 - Curves.easeInOut.transform(((t - .5) / .35).clamp(0, 1));
        lean += .26 * p;
        sy -= .07 * p;
        sx += .04 * p;
      case StageMove.toss:
        // 뒤로 젖혔다가 휙
        if (t < .2) {
          lean -= .12 * sin(t / .2 * pi / 2);
          sy -= .06 * (t / .2);
        } else {
          final p = ((t - .2) / .55).clamp(0.0, 1.0);
          final swing = sin(p * pi) * (1 - p * .4);
          lean += -.12 * (1 - min(1, p * 5)) + .17 * swing;
          dy -= 14 * k * sin(min(1, p * 1.6) * pi);
          sy += .05 * swing;
        }
      case StageMove.yawn:
        // 천천히 기지개를 켜고 스르르
        final p = t < .75
            ? Curves.easeInOut.transform(t / .75)
            : 1 - Curves.easeInOut.transform(((t - 1.25) / .6).clamp(0, 1));
        sy += .085 * p;
        sx -= .035 * p;
        lean -= .085 * p;
        final nap = ((t - 1.9) % 3.2).clamp(0.0, 3.2);
        if (t > 1.9) {
          final d = nap < 2.2
              ? Curves.easeIn.transform(nap / 2.2)
              : 1 -
                    Curves.easeOutBack.transform(
                      ((nap - 2.2) / .35).clamp(0, 1),
                    );
          lean += .08 * d;
          sy -= .04 * d;
        }
      case StageMove.sway:
        // 모두 같은 박자로 살랑살랑
        final v = sin(sync * 2.6);
        rot += .06 * v;
        dx += 4 * k * v;
        dy -= 3.5 * k * v.abs();
    }
    return (dx: dx, dy: dy, rot: rot, lean: lean, sx: sx, sy: sy);
  }

  // ---- 날리는 것

  int get _airCount => switch (widget.air) {
    StageAir.none || StageAir.snow => 0,
    StageAir.butterfly => 2,
    _ => 9,
  };

  static double _r(int i, int s) {
    final v = sin(i * 127.1 + s * 311.7) * 43758.5453;
    return v - v.floorToDouble();
  }

  double _airSize(int i) => switch (widget.air) {
    StageAir.butterfly => 34,
    StageAir.petal => 13 + 8 * _r(i, 1),
    StageAir.leaf => 17 + 11 * _r(i, 1),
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
      case StageAir.petal || StageAir.leaf:
        final p = (t / (7 + 4 * b) + a) % 1;
        x = (c + .16 * p + .035 * sin(t * 1.3 + i)) * w;
        y = (-.06 + .92 * p) * h;
        rot = t * (1 + b) + i;
        op = (p < .85 ? 1 : (1 - p) / .15) * .85;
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

/// 정원 배경: 무대가 정해 준 가로 자리로 천천히 흐른다. 그림 아래(대화창 뒤)는 비친 그림으로 이어진다.
class StageBackdrop extends StatelessWidget {
  const StageBackdrop({super.key, required this.path, required this.size});
  final String path;

  /// 무대(그림 영역)의 크기.
  final Size size;

  @override
  Widget build(BuildContext context) {
    final stage = context.findAncestorStateOfType<StoryStageState>()!;
    final r = StoryStageState.backRect(size.width, size.height, 0);
    final image = Image.asset(
      path,
      width: r.width,
      height: r.height,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.medium,
    );
    return ClipRect(
      child: AnimatedBuilder(
        animation: stage._clock,
        builder: (_, child) {
          final t = stage._still ? stage._cutAt + 60 : stage._clock.value;
          final at = StoryStageState.backRect(
            size.width,
            size.height,
            stage._panAt(t),
          );
          return Transform.translate(offset: at.topLeft, child: child);
        },
        child: OverflowBox(
          alignment: Alignment.topLeft,
          minWidth: r.width,
          maxWidth: r.width,
          minHeight: 0,
          maxHeight: r.height * 2,
          child: SizedBox(
            height: r.height * 2,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  top: r.height - 1,
                  child: Transform.flip(flipY: true, child: image),
                ),
                Positioned(left: 0, top: 0, child: image),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
