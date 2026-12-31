// 화면 꾸미기 창 (D-446): 배경 · 보드 세트와 아이콘 테두리를 고른다. 모두 가꾸다 보면 저절로 받는 선물이다.
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

import 'widgets/pop_dialog.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/dress.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import '../services/analytics_service.dart';
import '../services/audio_service.dart';
import 'board/skins.dart';
import 'sheets.dart' show SheetFrame, dotted, showGameSheet;
import 'social_ui.dart' show SheetTabs, avatarArt;
import 'widgets/fit_line.dart';
import 'widgets/frame_box.dart';
import 'widgets/icon_text.dart';
import 'widgets/reward_popup.dart';

const _ink = Color(0xFF5A3A22);
const _soft = Color(0xFF7A5B30);

ArtRef ringArt(String id) => ArtRef('assets/art/skins/ring_$id.webp', '');

/// 화면 배경: 세트가 바뀔 때만 다시 그린다 (게임 시계마다 그리지 않게).
class SkinHost extends StatefulWidget {
  const SkinHost({super.key, required this.game, required this.child});
  final GameState game;
  final Widget child;
  @override
  State<SkinHost> createState() => _SkinHostState();
}

class _SkinHostState extends State<SkinHost> {
  String? _id;

  @override
  void initState() {
    super.initState();
    _id = widget.game.skin;
    widget.game.addListener(_look);
  }

  @override
  void didUpdateWidget(SkinHost old) {
    super.didUpdateWidget(old);
    if (old.game != widget.game) {
      old.game.removeListener(_look);
      widget.game.addListener(_look);
      _id = widget.game.skin;
    }
  }

  @override
  void dispose() {
    widget.game.removeListener(_look);
    super.dispose();
  }

  void _look() {
    if (widget.game.skin != _id) setState(() => _id = widget.game.skin);
  }

  @override
  Widget build(BuildContext context) {
    final skin = Skins.of(_id);
    // 어두운 배경에서는 상태표시줄 글자를 밝게
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: skin?.dark ?? false
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Stack(
        fit: StackFit.expand,
        children: [
          SkinBack(skin: skin),
          widget.child,
        ],
      ),
    );
  }
}

/// 동그란 아이콘 위에 두르는 테두리. 자리 크기는 그대로, 꽃 · 잎만 조금 밖으로 나온다.
class RingOver extends StatelessWidget {
  const RingOver({
    super.key,
    required this.ring,
    required this.size,
    required this.child,
  });
  final String? ring;
  final double size;

  /// 테두리가 없을 때 그대로 보이는 아이콘 ([size] 크기).
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final r = ring;
    if (r == null || !ringArt(r).available) return child;
    final d = size * 1.32;
    return SizedBox(
      width: size,
      height: size,
      child: OverflowBox(
        maxWidth: d,
        maxHeight: d,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Transform.scale(scale: .86, child: child),
            IgnorePointer(
              child: Image.asset(
                ringArt(r).path,
                width: d,
                height: d,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 고르는 창의 큰 아이콘: 얼굴 + 테두리.
class _RingFace extends StatelessWidget {
  const _RingFace({required this.face, required this.ring, required this.size});
  final String face;
  final String? ring;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: size * .66,
          height: size * .66,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFFFFFBF0),
            border: ring == null
                ? Border.all(color: const Color(0xFFB9DDA4), width: 2)
                : null,
          ),
        ),
        ArtImage(avatarArt(face), size: size * .62),
        if (ring != null)
          Image.asset(
            ringArt(ring!).path,
            width: size,
            height: size,
            filterQuality: FilterQuality.medium,
          ),
      ],
    ),
  );
}

/// [rings]: 아이콘 테두리 탭부터. [face]: 테두리 안에 보여 줄 내 아이콘.
/// [onRing]: 테두리를 바꿨을 때 (공개 프로필에 쓴다).
Future<void> showDressSheet(
  BuildContext context,
  GameState game, {
  bool rings = false,
  String? face,
  VoidCallback? onRing,
}) {
  sfx(Sfx.open);
  var tab = rings ? 1 : 0;
  final turn = ValueNotifier(0);
  // 연 순간 새로 받은 것: 점은 한 번 보고 나면 사라진다
  final fresh = {...game.dressNew};
  void see() => WidgetsBinding.instance.addPostFrameCallback(
    (_) => game.seeDress(tab == 0 ? DressKind.set : DressKind.ring),
  );
  see();
  return showGameSheet(
    context,
    Listenable.merge([game, turn]),
    () => SheetFrame(
      title: tr('dress.title'),
      icon: 'sparkle',
      fill: true,
      child: Column(
        children: [
          SheetTabs(
            index: tab,
            labels: [tr('dress.tabSet'), tr('dress.tabRing')],
            dots: [game.dressDot(DressKind.set), game.dressDot(DressKind.ring)],
            onTap: (i) {
              if (i == tab) return;
              sfx(Sfx.tap);
              tab = i;
              turn.value++;
              see();
            },
          ),
          const SizedBox(height: 12),
          if (tab == 0)
            _Grid(game: game, kind: DressKind.set, cols: 2, fresh: fresh)
          else
            _Grid(
              game: game,
              kind: DressKind.ring,
              cols: 3,
              fresh: fresh,
              face: face ?? Friends.starter,
              onUse: onRing,
            ),
        ],
      ),
    ),
  );
}

class _Grid extends StatelessWidget {
  const _Grid({
    required this.game,
    required this.kind,
    required this.cols,
    required this.fresh,
    this.face = '',
    this.onUse,
  });
  final GameState game;
  final DressKind kind;
  final int cols;
  final Set<String> fresh;
  final String face;
  final VoidCallback? onUse;

  bool get _set => kind == DressKind.set;
  String? get _now => _set ? game.skin : game.ring;

  void _use(String? id) {
    sfx(Sfx.place);
    game.wearDress(kind, id);
    Analytics.instance.log('dress_use', {'kind': kind.name, 'id': id ?? '-'});
    onUse?.call();
  }

  @override
  Widget build(BuildContext context) {
    final all = Dress.of(kind);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _basic(),
        for (var r = 0; r < all.length; r += cols)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var c = 0; c < cols; c++) ...[
                  if (c > 0) SizedBox(width: _set ? 10 : 8),
                  Expanded(
                    child: r + c < all.length
                        ? _cell(all[r + c])
                        : const SizedBox(),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  BoxDecoration _box(bool on) => BoxDecoration(
    color: on ? const Color(0xFFEAF5E0) : Colors.white,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(
      color: on ? const Color(0xFF5E9E4A) : const Color(0xFFE3D3B4),
      width: on ? 2.5 : 1.5,
    ),
  );

  Widget _state(String? id) => _now == id
      ? FitLine.oneLine(
          tr('dress.using'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, color: Color(0xFF3E7A2A)),
        )
      : SizedBox(
          width: double.infinity,
          height: 36,
          child: FilledButton(
            style: framedButton(
              FilledButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              'button_green',
            ),
            onPressed: () => _use(id),
            child: FitLine.oneLine(
              tr('dress.use'),
              style: const TextStyle(fontSize: 16, color: Colors.white),
            ),
          ),
        );

  /// 맨 위 한 줄: 원래 모습으로 돌아가는 칸.
  Widget _basic() => Container(
    padding: const EdgeInsets.all(10),
    decoration: _box(_now == null),
    child: Row(
      children: [
        SizedBox(
          width: _set ? 104 : 62,
          child: _set
              ? const MiniSet(null)
              : _RingFace(face: face, ring: null, size: 62),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FitLine(
            tr(_set ? 'dress.basicSet' : 'dress.basicRing'),
            maxLines: 2,
            style: const TextStyle(fontSize: 16, color: _ink),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(width: 92, child: _state(null)),
      ],
    ),
  );

  Widget _cell(DressDef d) {
    final got = game.hasDress(d), on = _now == d.id;
    return dotted(
      got && fresh.contains(d.key) && !on,
      Container(
        padding: EdgeInsets.fromLTRB(
          _set ? 10 : 6,
          _set ? 12 : 8,
          _set ? 10 : 6,
          10,
        ),
        decoration: _box(on),
        child: Column(
          children: [
            if (_set)
              MiniSet(Skins.of(d.id))
            else
              LayoutBuilder(
                builder: (_, b) => _RingFace(
                  face: face,
                  ring: d.id,
                  size: b.maxWidth.clamp(0, 96),
                ),
              ),
            const SizedBox(height: 8),
            SizedBox(
              height: 22,
              child: Center(
                child: FitLine.oneLine(
                  tr(d.nameKey),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 15.5, color: _ink),
                ),
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 38,
              child: Center(child: got ? _state(d.id) : DressNeed(game, d)),
            ),
          ],
        ),
      ),
    );
  }
}

/// 아직 못 받은 선물: 언제 받는지 + 얼마나 왔는지.
class DressNeed extends StatelessWidget {
  const DressNeed(this.game, this.def, {super.key});
  final GameState game;
  final DressDef def;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FitLine.oneLine(
        dressNeedText(def),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 13.5, color: _soft),
      ),
      const SizedBox(height: 5),
      ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: LinearProgressIndicator(
          value: (game.dressHave(def) / def.need).clamp(0.0, 1.0),
          minHeight: 5,
          color: const Color(0xFFF2B53A),
          backgroundColor: const Color(0xFFEDE3CC),
        ),
      ),
    ],
  );
}

String dressNeedText(DressDef d) => tr(d.needKey, {
  'n': d.need >= 1000 ? _thousand(d.need) : '${d.need}',
  if (d.friend.isNotEmpty) 'name': friendName(d.friend),
});
String _thousand(int n) {
  final s = '${n % 1000}'.padLeft(3, '0');
  return switch (L10n.instance.lang) {
    'es' || 'id' || 'vi' || 'de' || 'tr' => '${n ~/ 1000}.$s',
    _ => '${n ~/ 1000},$s',
  };
}

/// 새 선물을 받은 순간: 배경 세트는 작은 화면으로, 옷은 입은 모습으로 보여 주고 바로 바꿀 수 있다.
Future<void> showDressGift(
  BuildContext context,
  GameState game,
  DressDef d, {
  bool intro = false,
}) async {
  sfx(Sfx.unlock);
  if (d.kind == DressKind.outfit) {
    final f = Friends.byId(d.friend);
    final met = game.friends.contains(d.friend);
    final wear = await RewardPopup.showGoods(
      context,
      title: tr('dress.gotOutfit', {'name': friendName(d.friend)}),
      goods: [Goods(Art.friend(f, outfit: d.id), tr(d.nameKey))],
      sub: dressNeedText(d),
      action: met ? tr('dress.wearNow') : null,
    );
    if (wear) {
      game.wearOwnedOutfit(d.friend, d.id);
      sfx(Sfx.place);
    }
    return;
  }
  final use = await popDialog<bool>(
    context: context,
    builder: (c) => GameDialog(
      banner: 'gold',
      bg: 'renew_meadow',
      title: IconText(tr('dress.gotSet'), textAlign: TextAlign.center),
      onClose: () => Navigator.pop(c, false),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(width: 230, child: MiniSet(Skins.of(d.id), radius: 16)),
          const SizedBox(height: 12),
          FitLine.oneLine(
            tr(d.nameKey),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, color: _ink),
          ),
          const SizedBox(height: 4),
          for (final line in tr(
            intro ? 'dress.introSub' : 'dress.gotSetSub',
          ).split('\n'))
            FitLine(
              line,
              maxLines: 2,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, color: _soft),
            ),
        ],
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(c, true),
          child: IconText(
            tr('dress.useNow'),
            style: const TextStyle(fontSize: 18),
          ),
        ),
      ],
    ),
  );
  if (use == true) {
    game.wearDress(DressKind.set, d.id);
    game.dressNew.remove(d.key);
    sfx(Sfx.place);
    Analytics.instance.log('dress_use', {'kind': 'set', 'id': d.id});
  }
}
