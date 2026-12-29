import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../art/art.dart';
import '../../game/format.dart';
import '../../game/beds.dart';
import '../../game/config.dart';
import '../../game/event_garden.dart';
import '../../game/game_state.dart';
import '../../i18n/l10n.dart';
import '../../i18n/names.dart';
import '../../services/audio_service.dart';
import '../photo_studio.dart';
import '../stage_fx_ui.dart';
import '../share_flow.dart';
import '../theme.dart';
import '../widgets/frame_box.dart';
import '../sheets.dart'
    show showLandmarkSheet, showShowcaseSheet, showStyleSheet, whyStars;
import '../widgets/fit_line.dart';
import '../widgets/icon_text.dart';
import '../widgets/prose_text.dart';
import '../field_ui.dart';
import '../tutorial.dart' show IdleHand;
import '../music_place.dart';
import 'bed_panel.dart';
import 'garden_scene.dart';

/// 정원 크게 보기: 화면 높이를 꽉 채운 씬을 옆으로 밀어 둘러보고, 아래 줄에서 바로 꾸민다.
///
/// 레이어: 씬(L0~L3, GardenScene) → 위 HUD(뒤로 · 구역 · 별) → 아래 장식 줄 → 알림.
class GardenScreen extends StatefulWidget {
  const GardenScreen({
    super.key,
    required this.game,
    required this.area,
    required this.onVisitorTap,
  });
  final GameState game;
  final int area;
  final VoidCallback onVisitorTap;

  @override
  State<GardenScreen> createState() => _GardenScreenState();
}

class _GardenScreenState extends State<GardenScreen> {
  late int _area = widget.area;
  final _view = TransformationController();
  double _viewW = 0, _canvasW = 0;
  (double, double, int)? _centeredFor;
  String? _note;
  int _noteId = 0;

  GameState get game => widget.game;

  // 첫 정원에서 멈춰 있으면 (D-389): 놓을 수 있는 첫 장식, 없으면 돌아가기를 짚는다
  final _handCard = GlobalKey(), _handBack = GlobalKey();
  int? get _handSlot => _area != game.currentArea || !game.hintsOn
      ? null
      : [
          for (var i = 0; i < Garden.slotsPerArea; i++)
            if (game.canPlace(i)) i,
        ].firstOrNull;
  bool get _landmarkReady =>
      _area == game.currentArea &&
      game.landmarkDue &&
      game.canBuildLandmark(_area);
  (GlobalKey, int, String?)? _handAt() =>
      _handSlot != null || (_landmarkReady && game.hintsOn)
      ? (_handCard, game.inFirstYard ? 4 : 10, 'idle.place')
      // 돌아가기는 첫 정원에서만 (그 뒤로는 정원을 구경하는 사람이 많다)
      : _area == game.currentArea && game.inFirstYard
      ? (_handBack, 9, 'idle.back')
      : null;

  @override
  void dispose() {
    _view.dispose();
    super.dispose();
  }

  /// 장식을 놓은 자리가 화면 밖이면 그쪽으로 옮겨 보여 준다 (확대하지 않았을 때).
  void _reveal(int slot) {
    if (_canvasW <= _viewW + 1) return;
    final m = _view.value;
    if ((m.getMaxScaleOnAxis() - 1).abs() > 0.01) return;
    final x = Garden.areaAt(_area).decor[slot].x * _canvasW;
    final left = -m.getTranslation().x;
    if (x > left + 40 && x < left + _viewW - 40) return;
    final tx = (x - _viewW / 2).clamp(0.0, _canvasW - _viewW);
    _view.value = Matrix4.translationValues(-tx, 0, 0);
  }

  /// [x](0~1) 자리를 가운데로 옮길 거리.
  double _panTo(double x) => -(x * _canvasW - _viewW / 2)
      .clamp(0.0, max(0.0, _canvasW - _viewW))
      .toDouble();

  void _revealLandmark() {
    if (_canvasW <= _viewW + 1) return;
    _view.value = Matrix4.translationValues(
      _panTo(Garden.areaAt(game.currentArea).landmarkX),
      0,
      0,
    );
  }

  void _say(String text) {
    final id = ++_noteId;
    setState(() => _note = text);
    Future.delayed(const Duration(milliseconds: 2400), () {
      if (mounted && _noteId == id) setState(() => _note = null);
    });
  }

  /// 화단 한 걸음 (D-414). 정원이 모두 금빛이 되면 한 번 축하한다.
  void _growBed(int slot) {
    final cost = game.bedCost(_area, slot);
    if (cost == null) return _reveal(slot);
    if (!game.growBed(_area, slot)) {
      sfx(Sfx.error);
      _say(whyStars(game, cost) ?? '');
      return;
    }
    _reveal(slot);
    sfx(Sfx.place);
    haptic(game.bedCost(_area, slot) == null ? Haptic.big : Haptic.tap);
    if (game.bedSteps(_area) == FlowerBeds.perArea) {
      sfx(Sfx.area);
      _say(tr('bed.done', {'area': areaName(Garden.areaAt(_area))}));
    }
  }

  /// 다 꾸미고 지나온 정원.
  bool get _done => _area < game.currentArea;

  /// 고를 정원이 둘 이상일 때만 (졸업 정원 · 꾸민 이벤트 정원도 대표로 고를 수 있다, D-266).
  bool get _showcaseOn =>
      game.showcaseAllowed(_area) &&
      (game.currentArea > 0 || _area != game.currentArea);

  bool get _fxOpen => game.stageFxOpen(_area);

  /// 배경 효과: 처음이면 보고 사고, 산 뒤에는 켜고 끈다.
  Future<void> _stageFx() async {
    if (game.ownsStageFx(_area)) {
      sfx(Sfx.tap);
      game.toggleStageFx(_area);
      return;
    }
    final area = _area;
    if (!await showStageFxBuy(context, game, area) || !mounted) return;
    if (!game.buyStageFx(area)) return;
    sfx(Sfx.place);
    haptic(Haptic.big);
  }

  /// 이 정원을 대표로. 이미 대표면 다른 정원을 고르는 창을 연다.
  void _pickShowcase() {
    if (_area == game.showcaseNow) {
      sfx(Sfx.open);
      showShowcaseSheet(
        context,
        game,
        onPick: (a) => setState(() => _area = a),
      );
      return;
    }
    sfx(Sfx.place);
    game.setShowcase(_area);
    _say(tr('showcase.note'));
  }

  void _onSlot(int slot) {
    // 졸업 정원 (D-265): 누르면 꾸미기
    if (_area == FieldGarden.view) {
      showFieldEditor(context, game);
      return;
    }
    // 이벤트 정원 (D-240)
    if (EventGardens.isView(_area)) {
      if (!game.editable(_area) || game.isPlaced(_area, slot)) return;
      if (game.placeAt(_area, slot)) return;
      sfx(Sfx.error);
      final d = Garden.areaAt(_area).decor[slot];
      _say(
        tr('toast.needStars', {
          'emoji': decorToken(d),
          'name': decorName(d),
          'cost': game.slotCost(_area, slot),
        }),
      );
      return;
    }
    if (_area != game.currentArea) return;
    final d = Garden.areaAt(game.currentArea).decor[slot];
    if (game.isPlaced(game.currentArea, slot) &&
        Art.decorStyles(d).length > 1) {
      showStyleSheet(context, game, game.currentArea, slot);
      return;
    }
    if (game.areaLocked) {
      sfx(Sfx.error);
      _say(tr('toast.areaLocked', {'n': game.areaRequiredLevel}));
    } else if (game.canPlace(slot)) {
      _reveal(slot);
      game.placeDecor(slot);
      if (game.landmarkDue) {
        // 놓은 장식을 보고 나서 랜드마크 자리로 (D-394)
        Future.delayed(const Duration(milliseconds: 1300), () {
          if (mounted && game.landmarkDue) _revealLandmark();
        });
      }
    } else if (!game.isPlaced(game.currentArea, slot)) {
      sfx(Sfx.error);
      final d = Garden.areaAt(game.currentArea).decor[slot];
      _say(
        tr('toast.needStars', {
          'emoji': decorToken(d),
          'name': decorName(d),
          'cost': game.decorCost(slot),
        }),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF2E2418),
      body: IdleHand(
        target: _handAt,
        child: ListenableBuilder(
          listenable: Listenable.merge([game, L10n.instance]),
          builder: (context, _) {
            if (_area > game.currentArea &&
                !EventGardens.isView(_area) &&
                _area != FieldGarden.view) {
              _area = game.currentArea;
            }
            final a = Garden.areaAt(_area);
            // 첫 화면과 같은 순서로 넘긴다 (전에는 번호를 1씩 빼서 졸업 정원 · 이벤트 정원에서 엉뚱한 곳이 나왔다)
            final order = game.gardenViews;
            final at = order.indexOf(_area);
            final field = _area == FieldGarden.view;
            final ev = EventGardens.byView(_area);
            return MusicPlace(
              id: a.id,
              child: Stack(
                children: [
                  // 바탕: 같은 배경을 흐리게 꽉 채워 위아래 빈 곳을 자연스럽게 잇는다
                  Positioned.fill(
                    child: ImageFiltered(
                      imageFilter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                      child: Image.asset(
                        Art.areaBackground(a).path,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            ColoredBox(color: Color(a.sky)),
                      ),
                    ),
                  ),
                  const Positioned.fill(
                    child: ColoredBox(color: Color(0x33FFFFFF)),
                  ),
                  // 씬: 가로 장면 전체를 화면 폭에 맞춰 (장식 8자리가 한눈에, 잘리지 않게).
                  // 두 손가락으로 2.5배까지 확대 · 드래그로 둘러보기.
                  // 씬 (D-201): 위 HUD 와 아래 장식 판 사이를 채운다. 화면이 길면 가로 장면 양옆을 조금
                  // 잘라 세로로 키우고(최대 [_maxCrop]), 옆으로 밀어 둘러본다. 장식을 놓으면 그 자리로 옮긴다.
                  Positioned.fill(
                    child: SafeArea(
                      child: Padding(
                        padding: EdgeInsets.only(
                          top: 64,
                          bottom:
                              _area == game.currentArea || game.bedsOpen(_area)
                              ? _panelHeight(MediaQuery.sizeOf(context).width)
                              : _area == FieldGarden.view
                              ? 80
                              : 16,
                        ),
                        child: LayoutBuilder(
                          builder: (context, c) {
                            final w = c.maxWidth - 16;
                            final h = min(
                              c.maxHeight,
                              w / GardenScene.aspect * _maxCrop,
                            );
                            // 테두리(3) 안쪽 크기 기준
                            final iw = w - 6;
                            final canvasW = max(
                              iw,
                              (h - 6) * GardenScene.aspect,
                            );
                            _viewW = iw;
                            _canvasW = canvasW;
                            if (_centeredFor != (iw, canvasW, _area)) {
                              _centeredFor = (iw, canvasW, _area);
                              // 랜드마크만 남았으면 그 자리를 보여 준다 (D-394)
                              _view.value = Matrix4.translationValues(
                                _area == game.currentArea && game.landmarkDue
                                    ? _panTo(a.landmarkX)
                                    : -(canvasW - iw) / 2,
                                0,
                                0,
                              );
                            }
                            return Center(
                              child: Container(
                                width: w,
                                height: h,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(22),
                                  border: Border.all(
                                    color: const Color(0xFF7A5230),
                                    width: 3,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x40000000),
                                      blurRadius: 14,
                                      offset: Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: Stack(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(19),
                                      child: InteractiveViewer(
                                        transformationController: _view,
                                        constrained: false,
                                        minScale: 1,
                                        maxScale: 2.5,
                                        child: SizedBox(
                                          width: canvasW,
                                          height: h - 6,
                                          child: GardenScene(
                                            game: game,
                                            onLandmarkTap: (a) =>
                                                a == FieldGarden.view
                                                ? showFieldEditor(context, game)
                                                : showLandmarkSheet(
                                                    context,
                                                    game,
                                                    a,
                                                  ),
                                            area: _area,
                                            radius: 0,
                                            focusY: 1,
                                            markerScale: 1.1,
                                            onSlotTap: _onSlot,
                                            onVisitorTap: widget.onVisitorTap,
                                          ),
                                        ),
                                      ),
                                    ),
                                    // 대표 정원 고르기 (D-414: 첫 화면 이름표에서 옮겨 옴)
                                    // 그 옆에 배경 효과 (D-435: 다 꾸민 정원에만)
                                    Positioned(
                                      left: 8,
                                      right: 58,
                                      top: 9,
                                      child: Row(
                                        children: [
                                          if (_showcaseOn)
                                            Flexible(
                                              child: _ShowcasePill(
                                                on: _area == game.showcaseNow,
                                                onTap: _pickShowcase,
                                              ),
                                            ),
                                          if (_showcaseOn && _fxOpen)
                                            const SizedBox(width: 6),
                                          if (_fxOpen)
                                            Flexible(
                                              child: _GardenPill(
                                                icon: 'sparkle',
                                                label: tr('stageFx.pill'),
                                                on: game.stageFxOn(_area),
                                                onTap: _stageFx,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    // 카메라: 이 정원을 배경으로 친구 사진관 (D-201 자리 그대로, 1.3.0)
                                    Positioned(
                                      right: 8,
                                      top: 8,
                                      child: ShareButton(
                                        size: 42,
                                        onTap: () => showPhotoStudio(
                                          context,
                                          game,
                                          area: _area,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  // 위 HUD (씬 위에 뜬다)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    child: SafeArea(
                      bottom: false,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // 위 HUD
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                            child: Row(
                              children: [
                                _Circle(
                                  key: _handBack,
                                  icon: Icons.arrow_back_rounded,
                                  onTap: () => Navigator.pop(context),
                                ),
                                const SizedBox(width: 8),
                                // (<) 이름 (>) 를 한 알약 안에: 늘 같은 자리 · 같은 크기, 끝이면 흐리게 (D-083)
                                Expanded(
                                  child: FrameBox(
                                    frame: 'capsule',
                                    fallback: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(22),
                                    ),
                                    corner: 14,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 4,
                                    ),
                                    child: Row(
                                      children: [
                                        _Circle(
                                          icon: Icons.chevron_left_rounded,
                                          size: 28,
                                          enabled: at > 0,
                                          onTap: () => setState(
                                            () => _area = order[at - 1],
                                          ),
                                        ),
                                        // 구역 이름은 13px 아래로 줄이지 않는다 (D-201: 8px까지 줄었다).
                                        // 지금 구역의 n/8 은 아래 장식 판에 있어 여기선 뺀다
                                        Expanded(
                                          child: LayoutBuilder(
                                            builder: (context, c) {
                                              // 좁은 폰: 이름이 먼저. 두 줄에 안 들어가면 그림을 빼고, 그래도 안 되면 몇 바퀴째인지도 뺀다
                                              const style = TextStyle(
                                                fontSize: 16,
                                                height: 1.1,
                                              );
                                              // FitLine 이 나누는 그대로 나눈 뒤 두 줄에 그려 본다 (글꼴 오차 여유, 일본어는 더)
                                              bool fits(String t, double w) {
                                                final st = DefaultTextStyle.of(
                                                  context,
                                                ).style.merge(style);
                                                final scaler =
                                                    MediaQuery.textScalerOf(
                                                      context,
                                                    );
                                                return !(TextPainter(
                                                      text: TextSpan(
                                                        text: proseLayout(
                                                          t,
                                                          st,
                                                          w,
                                                          scaler,
                                                          compact: true,
                                                          margin: 0.9,
                                                        ),
                                                        style: st,
                                                      ),
                                                      textDirection:
                                                          TextDirection.ltr,
                                                      textScaler: scaler,
                                                      maxLines: 2,
                                                    )..layout(
                                                      maxWidth:
                                                          w *
                                                          (t.contains('\u2060')
                                                              ? 0.8
                                                              : 0.95),
                                                    ))
                                                    .didExceedMaxLines;
                                              }

                                              final full = field
                                                  ? tr('field.title')
                                                  : ev != null ||
                                                        _done ||
                                                        (_area ==
                                                                game.currentArea &&
                                                            !game.areaLocked)
                                                  ? areaName(a)
                                                  : areaLabel(
                                                      game,
                                                      _area,
                                                    ).replaceFirst(
                                                      '[[area_${a.id}]] ',
                                                      '',
                                                    );
                                              final icon = fits(
                                                full,
                                                c.maxWidth - 28,
                                              );
                                              final name =
                                                  icon ||
                                                      !_done ||
                                                      fits(full, c.maxWidth)
                                                  ? full
                                                  : tr(a.key);
                                              return Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  if (icon) ...[
                                                    SizedBox(
                                                      width: 24,
                                                      height: 24,
                                                      child: Stack(
                                                        clipBehavior: Clip.none,
                                                        children: [
                                                          Center(
                                                            child: ArtImage(
                                                              field
                                                                  ? Art.icon(
                                                                      'party',
                                                                    )
                                                                  : Art.areaIcon(
                                                                      a,
                                                                    ),
                                                              size: 20,
                                                            ),
                                                          ),
                                                          // 다 꾸민 정원: 그림 모서리의 체크
                                                          if (_done)
                                                            Positioned(
                                                              right: -3,
                                                              bottom: -3,
                                                              child: ArtImage(
                                                                Art.icon(
                                                                  'check',
                                                                ),
                                                                size: 15,
                                                              ),
                                                            ),
                                                        ],
                                                      ),
                                                    ),
                                                    const SizedBox(width: 4),
                                                  ],
                                                  Flexible(
                                                    child: FitLine(
                                                      name,
                                                      maxLines: 2,
                                                      minScale: 0.82,
                                                      textAlign:
                                                          TextAlign.center,
                                                      style: style,
                                                    ),
                                                  ),
                                                ],
                                              );
                                            },
                                          ),
                                        ),
                                        _Circle(
                                          icon: Icons.chevron_right_rounded,
                                          size: 28,
                                          enabled:
                                              at >= 0 && at < order.length - 1,
                                          onTap: () => setState(
                                            () => _area = order[at + 1],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: const Color(0xFF7A5230),
                                      width: 2,
                                    ),
                                  ),
                                  child: IconText(
                                    '[[star]]${fmt(game.stars.toDouble())}',
                                    style: const TextStyle(fontSize: 17),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // 아래 장식 줄 (씬 위에 뜬다)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: SafeArea(
                      top: false,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // 졸업 정원: 바로 꾸미러 가는 버튼 (D-371)
                          if (field)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                              child: FilledButton(
                                style: framedButton(
                                  FilledButton.styleFrom(
                                    minimumSize: const Size(
                                      double.infinity,
                                      56,
                                    ),
                                  ),
                                  'button_gold',
                                ),
                                onPressed: () => showFieldEditor(context, game),
                                child: IconText(
                                  '[[party]] ${tr('field.open')}',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 18),
                                ),
                              ),
                            ),
                          // 다 꾸민 정원: 화단 가꾸기 (D-414)
                          if (game.bedsOpen(_area))
                            BedPanel(game: game, area: _area, onGrow: _growBed),
                          // 아래 장식 줄 (지금 꾸미는 구역일 때)
                          if (_area == game.currentArea)
                            Container(
                              margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                              padding: const EdgeInsets.fromLTRB(
                                12,
                                10,
                                12,
                                12,
                              ),
                              decoration: FrameBox.decorationFor(
                                'panel',
                                BoxDecoration(
                                  color: const Color(0xF2FFF8E8),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                corner: 18,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  // 진행도 (D-218): 그림 · n/8 · 두꺼운 막대
                                  Row(
                                    children: [
                                      ArtImage(Art.icon('decorate'), size: 24),
                                      const SizedBox(width: 6),
                                      Text(
                                        '${game.areaBuilt(_area)}/${game.areaTotal(_area)}',
                                        style: const TextStyle(
                                          fontSize: 17,
                                          color: Color(0xFF5A3A1E),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Container(
                                          height: 14,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFEFE4CB),
                                            borderRadius: BorderRadius.circular(
                                              7,
                                            ),
                                            border: Border.all(
                                              color: const Color(0xFF8A6A44),
                                              width: 1.5,
                                            ),
                                          ),
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              5.5,
                                            ),
                                            child: Align(
                                              alignment: Alignment.centerLeft,
                                              child: FractionallySizedBox(
                                                heightFactor: 1,
                                                widthFactor:
                                                    game.areaBuilt(_area) /
                                                    game.areaTotal(_area),
                                                child: const ColoredBox(
                                                  color: Color(0xFF7BC98F),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      // 막대 끝의 목표: 이 정원의 랜드마크 (D-394)
                                      if (Landmarks.idOf(_area) != null) ...[
                                        const SizedBox(width: 6),
                                        Opacity(
                                          opacity: game.landmarkLevel(_area) > 0
                                              ? 1
                                              : 0.5,
                                          child: ArtImage(
                                            Art.landmark(
                                              _area,
                                              game.landmarkLook(_area),
                                            ),
                                            size: 30,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  // 장식 8자리를 한 번에 (4칸 × 2줄)
                                  if (game.landmarkDue)
                                    _LandmarkCard(
                                      game: game,
                                      area: _area,
                                      buyKey: _handCard,
                                      onBuild: () {
                                        _revealLandmark();
                                        game.buildLandmark(_area);
                                      },
                                    )
                                  else
                                    GridView.count(
                                      crossAxisCount: 4,
                                      shrinkWrap: true,
                                      // 기본 여백에 상태 표시줄 높이가 들어가 막대와 칸 사이가 비었다 (D-218)
                                      padding: EdgeInsets.zero,
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      mainAxisSpacing: 8,
                                      crossAxisSpacing: 8,
                                      childAspectRatio: 0.82,
                                      children: [
                                        for (var i = 0; i < a.decor.length; i++)
                                          _DecorCard(
                                            key: i == _handSlot
                                                ? _handCard
                                                : null,
                                            game: game,
                                            slot: i,
                                            onTap: () => _onSlot(i),
                                          ),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  // 알림
                  if (_note != null)
                    Positioned(
                      left: 20,
                      right: 20,
                      top: MediaQuery.paddingOf(context).top + 64,
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: FrameBox.decorationFor(
                            'toast',
                            BoxDecoration(
                              color: const Color(0xEE2F3B2F),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            corner: 16,
                          ),
                          child: IconText(
                            _note!,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 화면이 길 때 씬을 세로로 얼마나 키울지 (1 = 그대로, 1.45 = 양옆이 15%씩 잘림).
const double _maxCrop = 2.1;

/// 아래 장식 판 실제 높이 (4칸 × 2줄 카드 + 진행 막대 + 여백). 씬이 그 위를 채운다.
double _panelHeight(double screenW) {
  final tileW = (screenW - 16 - 24 - 24) / 4;
  final grid = 2 * (tileW / 0.82) + 8;
  return 8 + 12 + 24 + 10 + grid + 12 + 4;
}

/// 장식을 다 놓은 뒤 판 가득 뜨는 랜드마크 (D-394): 장식 칸 두 줄과 같은 높이.
class _LandmarkCard extends StatelessWidget {
  const _LandmarkCard({
    required this.game,
    required this.area,
    required this.buyKey,
    required this.onBuild,
  });
  final GameState game;
  final int area;
  final GlobalKey buyKey;
  final VoidCallback onBuild;

  @override
  Widget build(BuildContext context) {
    final tileW = (MediaQuery.sizeOf(context).width - 16 - 24 - 24) / 4;
    final h = 2 * (tileW / 0.82) + 8;
    final cost = game.landmarkBuildStars(area);
    return Container(
      height: h,
      padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFBEA), Color(0xFFFFEBAF)],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE0A93A), width: 2.5),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 6,
            child: ArtImage(Art.landmark(area, 1), size: h - 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 6,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FitLine(
                  tr('landmark.${Landmarks.idOf(area)}'),
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 21,
                    color: Color(0xFF5A3A1E),
                  ),
                ),
                const SizedBox(height: 4),
                FitLine(
                  tr('landmark.finish'),
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF8A5A10),
                  ),
                ),
                const SizedBox(height: 10),
                CostButton(
                  key: buyKey,
                  width: double.infinity,
                  height: 50,
                  label: '[[star]] ${fmt(cost.toDouble())}',
                  why: whyStars(game, cost),
                  onPressed: game.canBuildLandmark(area) ? onBuild : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 정원 왼쪽 위의 대표 정원 버튼: 지금 대표면 금색.
class _ShowcasePill extends StatelessWidget {
  const _ShowcasePill({required this.on, required this.onTap});
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _GardenPill(
    icon: 'visit',
    label: tr(on ? 'showcase.title' : 'showcase.pick'),
    on: on,
    onTap: onTap,
  );
}

/// 정원 그림 위쪽의 둥근 버튼. 켜져 있으면 금색.
class _GardenPill extends StatelessWidget {
  const _GardenPill({
    required this.icon,
    required this.label,
    required this.on,
    required this.onTap,
  });
  final String icon, label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      height: 40,
      constraints: const BoxConstraints(maxWidth: 190),
      padding: const EdgeInsets.fromLTRB(8, 0, 12, 0),
      decoration: BoxDecoration(
        color: on ? const Color(0xFFFFD36B) : const Color(0xF2FFF8E8),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF7A5230), width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ArtImage(Art.icon(icon), size: 24),
          const SizedBox(width: 5),
          Flexible(
            child: FitLine.oneLine(
              label,
              style: const TextStyle(fontSize: 14, color: Color(0xFF5A3A1E)),
            ),
          ),
        ],
      ),
    ),
  );
}

class _DecorCard extends StatelessWidget {
  const _DecorCard({
    super.key,
    required this.game,
    required this.slot,
    required this.onTap,
  });
  final GameState game;
  final int slot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Garden.areaAt(game.currentArea).decor[slot];
    final placed = game.isPlaced(game.currentArea, slot);
    final can = game.canPlace(slot);
    final cost = game.decorCost(slot);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: placed
              ? const Color(0xFFE6F2DC)
              : can
              ? const Color(0xFFFFF3C4)
              : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: placed
                ? const Color(0xFF9CCB8A)
                : can
                ? Palette.accent
                : const Color(0xFFE5DCC8),
            width: can ? 2.5 : 1.5,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1A000000),
              blurRadius: 3,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
                child: Opacity(
                  opacity: placed || can ? 1 : 0.55,
                  child: ArtImage(
                    Art.decor(d, style: game.styleOf(game.currentArea, slot)),
                    size: 50,
                  ),
                ),
              ),
            ),
            // 아래 띠 (D-218): 놓음 = 초록 체크, 살 수 있음 = 금색, 모자람 = 회색
            Container(
              margin: const EdgeInsets.fromLTRB(5, 2, 5, 6),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: placed
                    ? const Color(0xFF7BC98F)
                    : can
                    ? const Color(0xFFFFD36B)
                    : const Color(0xFFF1EBDD),
                borderRadius: BorderRadius.circular(10),
              ),
              child: FittedBox(
                child: placed
                    ? const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 20,
                      )
                    : IconText(
                        '[[star]]$cost',
                        style: TextStyle(
                          fontSize: 15,
                          color: can
                              ? const Color(0xFF6A3E08)
                              : const Color(0xFF8A7E6A),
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

class _Circle extends StatelessWidget {
  const _Circle({
    super.key,
    required this.icon,
    required this.onTap,
    this.enabled = true,
    this.size = 44,
  });
  final double size;
  final IconData icon;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    if (!enabled) {
      // 끝 구역: 자리는 그대로, 흐리게 · 누를 수 없게
      return IgnorePointer(
        child: Opacity(
          opacity: 0.35,
          child: ColorFiltered(
            colorFilter: const ColorFilter.matrix([
              0.33, 0.33, 0.33, 0, 0, //
              0.33, 0.33, 0.33, 0, 0, //
              0.33, 0.33, 0.33, 0, 0, //
              0, 0, 0, 1, 0,
            ]),
            child: _Circle(icon: icon, onTap: onTap, size: size),
          ),
        ),
      );
    }
    // 그림 아이콘이 있으면 그것으로 (뒤로 · 좌우 넘기기)
    final art = icon == Icons.arrow_back_rounded
        ? Art.icon('back')
        : (icon == Icons.chevron_left_rounded ||
              icon == Icons.chevron_right_rounded)
        ? Art.icon('chevron')
        : null;
    if (art != null && art.available) {
      return GestureDetector(
        onTap: () {
          sfx(Sfx.tap);
          onTap();
        },
        child: Transform.flip(
          flipX: icon == Icons.chevron_left_rounded,
          child: ArtImage(art, size: size),
        ),
      );
    }
    return _plain();
  }

  Widget _plain() => GestureDetector(
    onTap: () {
      sfx(Sfx.tap);
      onTap();
    },
    child: Container(
      width: size - 2,
      height: size - 2,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFF7A5230), width: 2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Icon(icon, color: const Color(0xFF7A5230), size: 24),
    ),
  );
}
