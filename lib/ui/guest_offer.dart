import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/format.dart';
import '../game/game_state.dart';
import '../game/photo_cards.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import 'cards_ui.dart';
import 'theme.dart';
import 'widgets/fit_line.dart';
import 'widgets/frame_box.dart';

/// 깜짝 손님의 선물 고르기 (D-455): 위는 광고 선물 꾸러미(받을 것을 칸마다 그대로), 아래는 그냥 받기 한 줄.
class GuestOffer extends StatelessWidget {
  const GuestOffer({
    super.key,
    required this.guest,
    required this.plain,
    required this.big,
    required this.ad,
    required this.onPick,
  });
  final String guest;
  final GuestGift plain, big;

  /// 광고를 봐야 하나 (패스를 쓰는 중이면 그냥 받는다).
  final bool ad;

  /// true = 광고 선물, false = 그냥 받기.
  final void Function(bool big) onPick;

  static const _ink = Color(0xFF5A3A22);

  /// 받을 것 칸들. 이 손님만 주는 것에는 이름표를 단다.
  List<Widget> _tiles() {
    final name = friendName(guest);
    final mine = {
      'visitor': 'boost',
      'yuja': 'energy',
      'jasmine': 'star',
      'clove': 'gem',
    }[guest];
    Widget tile(String kind, String art, String text, {String? tag}) => _Tile(
      art: ArtImage(Art.icon(art), size: 44),
      text: text,
      tag: tag ?? (mine == kind ? name : null),
      special: mine == kind,
    );
    return [
      tile('coin', 'coins_l', fmt(big.coins), tag: '×2'),
      if (big.stars > 0)
        tile('star', 'star_jar', '+${fmt(big.stars.toDouble())}'),
      if (big.boost != null)
        tile(
          'boost',
          'boost',
          tr('boost.minutes', {'n': GameState.guestBoost.inMinutes}),
        ),
      if (big.energy > 0) tile('energy', 'energy_crate', '+${big.energy}'),
      if (big.gems > 0) tile('gem', 'dia_3', '+${big.gems}'),
    ];
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Container(
        padding: const EdgeInsets.fromLTRB(8, 16, 8, 10),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFF8DC), Color(0xFFFFE08A)],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE0A100), width: 3),
        ),
        child: Column(
          children: [
            Row(
              children: [
                for (final (i, t) in _tiles().indexed) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(child: t),
                ],
              ],
            ),
            if (big.card case final c?) ...[
              const SizedBox(height: 7),
              _CardRow(card: c),
            ],
            const SizedBox(height: 10),
            SizedBox(
              height: 52,
              width: double.infinity,
              child: FilledButton(
                style: framedButton(
                  FilledButton.styleFrom(
                    backgroundColor: ad ? Palette.ad : null,
                  ),
                  ad ? 'button_purple' : 'button_green',
                ),
                onPressed: () => onPick(true),
                child: FitLine.oneLine(
                  '${ad ? '[[ad]] ' : ''}${tr('guest.all')}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 20, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 9),
      Container(
        padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFCF3),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2D3B5), width: 1.5),
        ),
        child: Row(
          children: [
            Expanded(
              child: FitLine.oneLine(
                '[[coin]] ${fmt(plain.coins)}'
                '${plain.energy > 0 ? '  [[energy]] +${plain.energy}' : ''}',
                iconScale: 1.3,
                style: const TextStyle(fontSize: 18, color: _ink),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 44,
              width: 118,
              child: FilledButton(
                style: framedButton(
                  FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  'button_white',
                ),
                onPressed: () => onPick(false),
                child: FitLine.oneLine(
                  tr('visitor.take'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, color: _ink),
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

/// 손님이 들고 온 사진 카드: 받을 카드 그대로 · 등급 · 효과.
class _CardRow extends StatelessWidget {
  const _CardRow({required this.card});
  final PhotoCard card;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
    decoration: BoxDecoration(
      color: const Color(0xFFFFFDF6),
      borderRadius: BorderRadius.circular(13),
      border: Border.all(color: const Color(0xFFB07BD9), width: 2.5),
    ),
    child: Row(
      children: [
        PhotoCardView(card: card, width: 64),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FitLine(
                tr('card.new.${card.grade.name}'),
                maxLines: 2,
                style: const TextStyle(
                  fontSize: 18,
                  height: 1.2,
                  color: GuestOffer._ink,
                ),
              ),
              const SizedBox(height: 3),
              FitLine.oneLine(
                cardFxLong(card.effect, card.value),
                style: const TextStyle(fontSize: 14, color: Color(0xFF8A6A3A)),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// 받을 것 한 칸: 그림 · 수량, 위에 걸친 작은 이름표.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.art,
    required this.text,
    this.tag,
    this.special = false,
  });
  final Widget art;
  final String text;
  final String? tag;
  final bool special;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    alignment: Alignment.topCenter,
    children: [
      Container(
        height: 88,
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(3, 11, 3, 4),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFDF6),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: special ? const Color(0xFFB07BD9) : const Color(0xFFEBC76A),
            width: special ? 2.5 : 1.5,
          ),
        ),
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: FittedBox(fit: BoxFit.scaleDown, child: art),
              ),
            ),
            FitLine.oneLine(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, color: GuestOffer._ink),
            ),
          ],
        ),
      ),
      if (tag case final t?)
        Positioned(
          top: -9,
          left: -7,
          right: -7,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: special
                    ? const Color(0xFF8E57C2)
                    : const Color(0xFFD8392A),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: FitLine.oneLine(
                t,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Colors.white),
              ),
            ),
          ),
        ),
    ],
  );
}
