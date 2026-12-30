import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../game/config.dart';
import '../game/event_garden.dart';
import '../game/photo_cards.dart';
import '../game/event_pass.dart';
import '../game/tuning.dart';
import '../ui/garden/garden_scene.dart' show FxSprites;

/// 아트 리소스 등록부.
///
/// 파일 이름 규칙(docs/ART_SPEC.md)에 맞는 PNG 를 assets/art/ 아래에 넣으면 자동으로 쓰이고,
/// 없으면 이모지 임시 그림으로 그린다. 코드 수정 없이 그림을 하나씩 바꿔 끼울 수 있다.
class Art {
  Art._();

  static Set<String> _available = {};

  /// 앱 시작 시 한 번 호출. 번들에 들어 있는 아트 파일 목록을 읽는다.
  static Future<void> init() async {
    unawaited(FxSprites.load());
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      try {
        final raw = await rootBundle.loadString(
          'assets/art/frames/frames.json',
        );
        final m = jsonDecode(raw) as Map<String, dynamic>;
        _frameSizes = {
          for (final e in m.entries)
            e.key: Size(
              ((e.value as List)[0] as num).toDouble(),
              ((e.value as List)[1] as num).toDouble(),
            ),
        };
      } catch (_) {
        _frameSizes = {};
      }
      _available = manifest
          .listAssets()
          .where((p) => p.startsWith('assets/art/'))
          .toSet();
    } catch (_) {
      _available = {};
    }
    Garden.styleReady = (d, st) => decorStyle(d, st).available;
    // 월간 이벤트는 배너 그림이 들어온 달만 연다 (D-112)
    EventPass.ready = (e) => has(e.banner);
    // 이벤트 정원 (D-240): 배경 · 장식 8개 그림이 다 들어와야 연다
    EventGardens.ready = (g) =>
        has(g.background) &&
        [for (var i = 0; i < g.decor.length; i++) g.decorArt(i)].every(has);
    // 사진 카드 (D-239): 그림이 있는 친구 · 옷 · 배경만
    PhotoCards.looks = () => {
      for (final f in Friends.all)
        if (friend(f).available)
          f.id: ['', for (final o in outfitsFor(f)) o.id],
    };
    PhotoCards.poses = (f, look) => [
      for (final p in PhotoCards.allPoses)
        if (p.isEmpty ||
            has('assets/art/friends/$f${look.isEmpty ? '' : '_$look'}_$p.webp'))
          p,
    ];
    PhotoCards.backgrounds = () => [
      for (final a in Garden.areas)
        if (Garden.ready(a) &&
            Garden.storyOpen(a) &&
            areaBackground(a).available)
          a.id,
      for (final g in EventGardens.all)
        if (has(g.background)) g.id,
    ];
    // 새 구역은 배경 · 장식 · 데려오는 친구 그림이 모두 들어와야 연다
    Garden.ready = (a) =>
        Garden.areas.indexOf(a) < Garden.coreAreas ||
        (areaBackground(a).available &&
            a.decor.every((d) => decor(d).available) &&
            a.decor.every(
              (d) =>
                  d.bringsFriend == null ||
                  friend(Friends.byId(d.bringsFriend!)).available,
            ));
    // 합친 바구니는 그 그림이 들어와야 합친다 (D-178)
    Chains.basketArtReady = (b) =>
        has('assets/art/icons/${Chains.basketIcon[b]}.webp');
    // 새 체인은 단계 그림이 모두 들어와야 연다 (꽃 · 간식은 언제나)
    Chains.ready = (c) =>
        c == Chain.flower ||
        c == Chain.snack ||
        // 사과 (D-170): 과수원 원격 열림 + 사과 상자 그림까지 있어야
        (c != Chain.fruit ||
                (Tuning.orchardOpen &&
                    has('assets/art/icons/apple_crate.webp'))) &&
            // 떡 (D-440): 대나무 찻집이 열려야. 그 전에는 도감에도 안 보인다
            (c != Chain.mochi ||
                (Tuning.bambooOpen &&
                    has('assets/art/icons/apple_mochi_basket.webp'))) &&
            [for (var l = 1; l <= Chains.baseArtLevels(c); l++) _itemRef(c, l)]
                .every((r) => r.available);
  }

  static bool has(String path) => _available.contains(path);

  // ---- 경로 규칙 (docs/ART_SPEC.md 와 같아야 함)
  static ArtRef _itemRef(Chain c, int level) => ArtRef(
    'assets/art/items/${c.name}_${level.toString().padLeft(2, '0')}.webp',
    Chains.item(c, level).emoji,
  );

  /// 아이템 그림. 아직 그림이 없는 높은 단계(30단계 확장분)는 그 체인의 가장 높은 그림으로 대신한다.
  static ArtRef item(Chain c, int level) {
    final r = _itemRef(c, level);
    if (r.available || _available.isEmpty) return r;
    for (var l = level - 1; l >= 1; l--) {
      final f = _itemRef(c, l);
      if (f.available) return f;
    }
    return r;
  }

  /// 기쁨 표정 그림이 아직 없으면 기본 그림을 쓴다 (탭할 때 이모지로 바뀌지 않게).
  static ArtRef friend(FriendDef f, {bool happy = false, String? outfit}) {
    if (outfit != null) {
      final o = outfitArt(f, outfit, happy: happy);
      if (o.available) return o;
      final oi = outfitArt(f, outfit);
      if (oi.available) return oi;
    }
    final idle = ArtRef('assets/art/friends/${f.id}_idle.webp', f.emoji);
    if (!happy) return idle;
    final h = ArtRef('assets/art/friends/${f.id}_happy.webp', f.emoji);
    return h.available || !idle.available ? h : idle;
  }

  static ArtRef outfitArt(FriendDef f, String outfit, {bool happy = false}) =>
      ArtRef(
        'assets/art/friends/${f.id}_${outfit}_${happy ? 'happy' : 'idle'}.webp',
        f.emoji,
      );

  /// 이 친구가 입을 수 있는 의상 (그림이 들어온 것만).
  static List<OutfitDef> outfitsFor(FriendDef f) => [
    for (final o in Outfits.all)
      if (outfitArt(f, o.id).available) o,
  ];

  /// 추가 자세 (sleep · wave). 의상을 입었으면 그 의상의 자세 그림을 먼저 찾는다.
  /// 그림이 없으면 null → 기본 자세로 행동만 한다.
  static ArtRef? friendPose(FriendDef f, String pose, {String? outfit}) {
    if (outfit != null) {
      final o = ArtRef(
        'assets/art/friends/${f.id}_${outfit}_$pose.webp',
        f.emoji,
      );
      // 의상 자세 그림이 아직 없으면 기본 옷 자세로 갈아입히지 않고 의상 기본 그림을 쓴다
      return o.available ? o : null;
    }
    final r = ArtRef('assets/art/friends/${f.id}_$pose.webp', f.emoji);
    return r.available ? r : null;
  }

  /// 이벤트 배너 · 알림 · 패스에 서는 이달의 친구: 이벤트 옷을 입고 손을 흔든다.
  static ArtRef eventStar(EventDef def) {
    final f = Friends.byId(def.friend);
    return friendPose(f, 'wave', outfit: def.outfit) ??
        outfitArt(f, def.outfit);
  }

  /// 깜짝 손님 ([Friends.guests], D-455). pose = idle · walk · happy · wave · sleep · gift(선물을 안은 모습).
  static ArtRef guest(String id, [String pose = 'idle']) =>
      ArtRef('assets/art/friends/${id}_$pose.webp', Friends.byId(id).emoji);

  /// 메뉴 · 업적에서 '손님'을 나타내는 로즈힙.
  static ArtRef visitor([String pose = 'idle']) => guest('visitor', pose);

  /// 장식 그림. style 1 = 고급(_b), 2 = 특별(_c). 그 그림이 아직 없으면 기본 그림.
  static ArtRef decor(DecorDef d, {int style = 0}) {
    // 졸업 정원의 기념품 조각 (D-265)
    if (d.id.startsWith('souv:')) {
      return ArtRef('assets/art/souvenirs/${d.id.substring(5)}.webp', '');
    }
    final base = ArtRef('assets/art/decor/${d.id}.webp', d.emoji);
    if (style == 0) return base;
    final v = decorStyle(d, style);
    return v.available ? v : base;
  }

  static ArtRef decorStyle(DecorDef d, int style) => ArtRef(
    'assets/art/decor/${d.id}_${switch (style) {
      1 => 'b',
      2 => 'c',
      _ => Garden.seasonStyles[style] ?? 'c',
    }}.webp',
    d.emoji,
  );

  /// 이 장식에 고를 수 있는 디자인 (그림이 들어온 것만).
  static List<int> decorStyles(DecorDef d) => [
    0,
    for (var s = 1; s < Garden.styles; s++)
      if (decorStyle(d, s).available) s,
  ];

  /// 이야기 큰 그림 (장 일러스트 ch1 ~ · 특별 장면 reunion_7 …). 들어오기 전엔 없음.
  static ArtRef story(String name) => ArtRef('assets/art/story/$name.webp', '');

  static ArtRef areaBackground(AreaDef a) =>
      ArtRef('assets/art/areas/${a.id}_bg.webp', '');

  static ArtRef ui(String name, String emoji) =>
      ArtRef('assets/art/ui/$name.webp', emoji);

  /// 시스템 창 민트 (mint_sorry · mint_wait · mint_offline · mint_thanks · mint_fixing · mint_report).
  /// 아직 그림이 없으면 기존 민트 자세로 대신한다.
  static ArtRef mint(String mood, {String fallbackPose = 'idle'}) {
    final r = ArtRef('assets/art/ui/mint_$mood.webp', '');
    return r.available
        ? r
        : ArtRef('assets/art/friends/bori_$fallbackPose.webp', '');
  }

  /// UI 아이콘. 발주서 "UI 아이콘 2·3" 시트로 받는다. 파일이 없으면 이모지로 대신 그린다.
  static const Map<String, String> iconFallback = {
    'golden_seed': '🌰',
    'renew': '🔄',
    'seed_basket': '🧺',
    'seed_coin': '🪙',
    'seed_memory': '🫙',
    'round_badge': '🏅',
    'xp': '🌱',
    'heart_level': '💗',
    'close': '✖️',
    'back': '⬅️',
    'expand': '⛶',
    'edit': '✏️',
    'plus': '➕',
    'chevron': '▶',
    'energy': '⚡',
    'ad': '📺',
    'settings': '⚙️',
    'no_ads': '🚫',
    'book': '📖',
    'upgrade': '⬆️',
    'decorate': '🔨',
    'heart': '💗',
    'refresh': '🔄',
    'sparkle': '✨',
    'letter': '💌',
    'unknown': '❔',
    'arrow_left': '◀️',
    'arrow_right': '▶️',
    'check': '✅',
    'trophy': '🏆',
    'party': '🎉',
    'moon': '🌙',
    'auto': '🤖',
    'timer': '⏱️',
    'coinbag': '💰',
    'quality': '🌟',
    'area_yard': '🏡',
    'area_pond': '🪷',
    'area_greenhouse': '🪴',
    'area_starry_hill': '🌙',
    'sprout': '🌱',
    'storage': '📦',
    'boost': '',
    'energy_jar': '',
    'hand_point': '',
    'hand_press': '',
    'menu': '',
    'friends': '',
    'visit': '',
    'thumb': '',
    'notice': '',
    'diamond': '',
    'dia_1': '',
    'dia_2': '',
    'dia_3': '',
    'dia_4': '',
    'dia_5': '',
    'dia_basket': '',
    'shop': '',
    'calendar': '',
    'swap': '',
    'tea_basket': '',
    'star_jar': '',
    'outfit': '',
    'area_seaside': '',
    'area_snow_village': '',
    'coins_s': '🪙',
    'coins_m': '💰',
    'coins_l': '💰',
    'boost_bundle': '',
    'season_fx': '✨',
    'garden_pass': '🎫',
    'energy_crate': '⚡',
    'free_gift': '🎁',
    'alarm': '⏰',
    'stamp': '',
    'album': '',
  };

  /// 이미 받은 UI 그림(assets/art/ui)으로 그리는 아이콘.
  static const Map<String, ArtRef> _uiIcons = {
    'coin': coin,
    'star': star,
    'basket': basket,
    'lock': lock,
    'bubble': bubble,
    'gift': gift,
  };

  static ArtRef icon(String id) {
    final ui = _uiIcons[id];
    if (ui != null) return ui;
    // 정원 패스의 등불 · 화단 안내 카드 (D-427)
    if (id == 'lamp') {
      return const ArtRef('assets/art/decor/pass_lamp_03.webp', '');
    }
    if (id == 'bed') return item(Chain.flower, 6);
    if (id == 'visitor') return visitor();
    if (id == 'sprout') return item(Chain.flower, 2);
    // 로그인 회사 로고: 공식 리소스에서 뽑은 그림 (design/login/official)
    if (id == 'kakao')
      return const ArtRef('assets/art/brand/kakao_symbol.png', '');
    if (id == 'google')
      return const ArtRef('assets/art/brand/google_g.png', '');
    final r = ArtRef('assets/art/icons/$id.webp', iconFallback[id] ?? '•');
    // 발주 중인 아이콘: 들어오기 전까지 비슷한 그림으로 (D-233)
    final alias = const {'order_book': 'star_jar', 'trip_sign': 'trip'}[id];
    if (alias != null && !r.available) return icon(alias);
    // 구역 엠블럼이 아직 없으면 그 구역의 첫 장식 그림으로
    if (!r.available && id.startsWith('area_')) {
      for (final a in Garden.areas) {
        if ('area_${a.id}' == id) return decor(a.decor.first);
      }
    }
    return r;
  }

  static ArtRef areaIcon(AreaDef a) => icon('area_${a.id}');

  /// 9-slice 프레임 (버튼, 모달, 카드, 토스트, 말풍선…). 384x384 정사각, 가장자리 30% 는 늘어나지 않는다.
  static ArtRef frame(String id) => ArtRef('assets/art/frames/$id.webp', '');

  /// 창 맨 위 장면 그림 (`frames/<id>.webp`). 아직 없으면 null → 예전 작은 그림을 쓴다.
  static ArtRef? hero(String id) {
    final r = frame(id);
    return r.available ? r : null;
  }

  /// 정원 랜드마크 그림 (D-048): 구역 · 레벨 → 그 레벨의 그림 단계. 레벨 0 이면 1단계(미리보기용).
  /// 졸업 정원 랜드마크 (D-265): 음수면 회차 기념품 랜드마크 (`landmarks/<id>.webp`).
  static ArtRef fieldLandmark(int code, int lv) {
    final k = Renewal.keepsakeLandmark(code);
    if (k != null) return ArtRef('assets/art/landmarks/${k.id}.webp', '');
    return landmark(code, lv);
  }

  static ArtRef landmark(int area, int lv) => ArtRef(
    'assets/art/landmarks/${Landmarks.idOf(area) ?? Landmarks.ids[area % Landmarks.ids.length]}_${Landmarks.stageOf(max(1, lv))}.webp',
    '',
  );

  /// 프레임 원본 크기 (assets/art/frames/frames.json, tool/import_art.py 가 만든다).
  static Map<String, Size> _frameSizes = {};

  /// 프레임 그림 원본 크기 (frames.json). 없으면 null.
  static Size? frameSize(String id) => _frameSizes[id];

  /// 9-slice 가운데 영역: 짧은 변의 40% 를 모서리로 남긴다 (알약 버튼의 둥근 끝이 찌그러지지 않게).
  static Rect? frameCenter(String id) {
    final sz = _frameSizes[id];
    if (sz == null) return null;
    final inset = min(sz.width, sz.height) * 0.4;
    return Rect.fromLTRB(inset, inset, sz.width - inset, sz.height - inset);
  }

  /// 모서리(가장자리) 크기 px — 화면에서 원하는 모서리 크기로 배율을 정할 때 쓴다.
  static double frameInset(String id) {
    final sz = _frameSizes[id];
    return sz == null ? 0 : min(sz.width, sz.height) * 0.4;
  }

  /// 시작 화면용 계절 이름 (spring · summer · autumn · winter).
  static String titleSeason([DateTime? t]) => _titleSeason(t);

  /// 시작 · 로그인 화면 배경과 덤불 (계절마다, D-078). 계절 = 게임 계절 장식과 같은 달 기준.
  /// 미리보기용: 계절을 정해 보여 준다.
  static String? debugTitleSeason;
  // 앱에 실린 계절 키 (D-103, 기기 날짜와 무관)
  static String _titleSeason([DateTime? t]) => debugTitleSeason ?? Season.key;
  static ArtRef titleBg([DateTime? t]) {
    final r = ArtRef('assets/art/title/bg_${_titleSeason(t)}.webp', '');
    return r.available ? r : const ArtRef('assets/art/title/bg.webp', '');
  }

  static ArtRef titleFg([DateTime? t]) {
    final r = ArtRef('assets/art/title/fg_${_titleSeason(t)}.webp', '');
    return r.available ? r : const ArtRef('assets/art/title/fg.webp', '');
  }

  static const coin = ArtRef('assets/art/ui/coin.webp', '🪙');
  static const star = ArtRef('assets/art/ui/star.webp', '⭐');
  static const basket = ArtRef('assets/art/ui/basket.webp', '🧺');
  static const lock = ArtRef('assets/art/ui/lock.webp', '🔒');
  static const bubble = ArtRef('assets/art/ui/bubble.webp', '🫧');
  static const gift = ArtRef('assets/art/ui/gift.webp', '🎁');
}

class ArtRef {
  final String path;
  final String emoji;
  const ArtRef(this.path, this.emoji);

  bool get available => Art.has(path);
}

/// 아트가 있으면 이미지, 없으면 이모지로 그리는 위젯.
/// 이 아래의 [ArtImage] 를 한 가지 색으로 물들인다 (정원의 저녁빛 · 밤빛, D-403).
/// ColorFiltered 로 층 전체를 감싸면 매 프레임 임시 그림이 하나 더 생겨 느린 폰에서 버벅인다.
class ArtTint extends InheritedWidget {
  const ArtTint({super.key, required this.color, required super.child});
  final Color? color;

  static Color? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ArtTint>()?.color;

  @override
  bool updateShouldNotify(ArtTint old) => old.color != color;
}

class ArtImage extends StatelessWidget {
  const ArtImage(this.ref, {super.key, required this.size, this.flipX = false});
  final ArtRef ref;
  final double size;
  final bool flipX;

  @override
  Widget build(BuildContext context) {
    Widget child;
    if (ref.available) {
      child = Image.asset(
        ref.path,
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        color: ArtTint.of(context),
        colorBlendMode: BlendMode.modulate,
      );
    } else if (ref.emoji.isEmpty) {
      // 다이아 그림이 오기 전: 코드로 그린 민트 보석
      if (ref.path.contains('/icons/diamond') ||
          ref.path.contains('/icons/dia_')) {
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(painter: _GemPainter()),
        );
      }
      return SizedBox(width: size, height: size);
    } else {
      child = SizedBox(
        width: size,
        height: size,
        child: Center(
          child: Text(
            ref.emoji,
            style: TextStyle(fontSize: size * 0.82, height: 1.0),
          ),
        ),
      );
    }
    return flipX ? Transform.flip(flipX: true, child: child) : child;
  }
}

/// 다이아 임시 그림: 외곽선 있는 민트빛 보석 (게임 그림체와 같은 갈색 외곽선).
class _GemPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final top = h * 0.2, mid = h * 0.42, bottom = h * 0.88;
    final outline = Path()
      ..moveTo(w * 0.28, top)
      ..lineTo(w * 0.72, top)
      ..lineTo(w * 0.9, mid)
      ..lineTo(w * 0.5, bottom)
      ..lineTo(w * 0.1, mid)
      ..close();
    canvas.drawPath(outline, Paint()..color = const Color(0xFF7FE0D0));
    final upper = Path()
      ..moveTo(w * 0.28, top)
      ..lineTo(w * 0.72, top)
      ..lineTo(w * 0.9, mid)
      ..lineTo(w * 0.1, mid)
      ..close();
    canvas.drawPath(upper, Paint()..color = const Color(0xFFB8F2E8));
    final shine = Path()
      ..moveTo(w * 0.32, top + h * 0.04)
      ..lineTo(w * 0.46, top + h * 0.04)
      ..lineTo(w * 0.38, mid - h * 0.03)
      ..lineTo(w * 0.2, mid - h * 0.03)
      ..close();
    canvas.drawPath(shine, Paint()..color = const Color(0xCCFFFFFF));
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.5, w * 0.06)
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xFF5A3A1E);
    canvas.drawPath(outline, stroke);
    canvas.drawLine(
      Offset(w * 0.1, mid),
      Offset(w * 0.9, mid),
      stroke..strokeWidth = max(1.0, w * 0.035),
    );
    canvas.drawLine(Offset(w * 0.5, bottom), Offset(w * 0.36, mid), stroke);
    canvas.drawLine(Offset(w * 0.5, bottom), Offset(w * 0.64, mid), stroke);
  }

  @override
  bool shouldRepaint(_GemPainter oldDelegate) => false;
}

/// 부스트 아이콘 이름 (상점 · 부스트 창 · 부스트 방울 · 상점 버튼 줄).
String boostIcon(BoostKind k) => switch (k) {
  BoostKind.coins => 'coinbag',
  BoostKind.energy => 'energy_jar',
  BoostKind.lucky => 'sparkle',
};
