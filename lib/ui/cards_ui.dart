// 친구 사진 카드 (D-239) 화면: 카드 한 장 · 얻는 창 · 사진첩 전체 보기 · 도감 가로 줄.
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'widgets/pop_dialog.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/finale.dart';
import '../game/game_state.dart';
import '../game/photo_cards.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import 'sheets.dart';
import 'widgets/fit_line.dart';
import 'widgets/frame_box.dart';
import 'widgets/icon_text.dart';
import 'explain_ui.dart';

/// 등급마다 테두리 색 (일반 · 반짝 · 황금 · 무지개).
const List<List<Color>> cardFrames = [
  [Color(0xFFE2D3B5), Color(0xFFE2D3B5)],
  [Color(0xFFB9D7F2), Color(0xFFE6F2FF), Color(0xFF8FBCE6)],
  [Color(0xFFF7D774), Color(0xFFFFF3C4), Color(0xFFE0A21B)],
  [
    Color(0xFFFF9AA2),
    Color(0xFFFFD59A),
    Color(0xFFFFF59A),
    Color(0xFFA8E6A1),
    Color(0xFF9AD0FF),
    Color(0xFFC9A7F5),
    Color(0xFFFF9AA2),
  ],
];

const Map<CardEffect, String> cardFxIcon = {
  CardEffect.coins: 'coin',
  CardEffect.energyRegen: 'energy',
  CardEffect.energyCap: 'energy_jar',
  CardEffect.offline: 'moon',
  CardEffect.lucky: 'seed_basket',
  CardEffect.orderStars: 'star',
  CardEffect.visitorCoins: 'visit',
  CardEffect.sparkle: 'sparkle',
};

/// 효과 값 글자: 퍼센트 효과는 '+0.5%', 에너지 최대치는 '+2', 방치 한도는 '+10분'.
String cardFxValue(CardEffect e, double v) => switch (e) {
  CardEffect.energyCap => '+${v.round()}',
  CardEffect.offline => tr('card.min', {'n': v.round()}),
  // 터키어는 % 를 숫자 앞에 쓴다
  _ => L10n.instance.lang == 'tr' ? '+%${_pct(v)}' : '+${_pct(v)}%',
};

String _pct(double v) {
  final p = v * 100;
  // 뒤에 남는 0 과 점을 뗀다 (여럿을 더한 4.0000001 이 '4.' 로 보였다)
  return p.toStringAsFixed(p < 1 ? 2 : 1).replaceFirst(RegExp(r'\.?0+$'), '');
}

/// '[[coin]] +0.5%' 처럼 짧게 (카드 아래 띠).
String cardFxShort(CardEffect e, double v) =>
    '[[${cardFxIcon[e]}]]${cardFxValue(e, v)}';

/// '코인 보상 +0.5%' 처럼 이름까지 (자세히 보기).
String cardFxLong(CardEffect e, double v) =>
    '[[${cardFxIcon[e]}]] ${tr('card.fx.${e.name}', {'v': cardFxValue(e, v)})}';

/// 카드 속 친구 그림 (D-298 자세: 그림이 없으면 예전처럼 기쁨 · 기본).
ArtRef cardFriendArt(FriendDef def, PhotoCard card, {bool big = true}) {
  if (card.pose.isNotEmpty) {
    final p =
        'assets/art/friends/${def.id}${card.look.isEmpty ? '' : '_${card.look}'}_${card.pose}.webp';
    if (Art.has(p)) return ArtRef(p, def.emoji);
  }
  return Art.friend(
    def,
    happy: big,
    outfit: card.look.isEmpty ? null : card.look,
  );
}

/// 카드 한 장: 정원 배경 + 친구(옷) + 등급 테두리 + 아래 효과 띠 + 겹친 장 수.
class PhotoCardView extends StatelessWidget {
  const PhotoCardView({
    super.key,
    required this.card,
    this.count = 1,
    this.width = 92,
    this.onTap,
    this.isNew = false,
  });
  final PhotoCard card;
  final int count;
  final double width;
  final VoidCallback? onTap;
  final bool isNew;

  /// 효과 글씨가 10px 아래로 작아지는 작은 카드는 사진만 보여 준다.
  bool get showFx => width >= 72;

  @override
  Widget build(BuildContext context) {
    final k = width / 92;
    // 엔딩 카드는 엔딩 그림 그대로 (친구가 그림 안에 있다, D-436)
    final ending = card.bg == Bloom.endBg;
    final def = ending
        ? null
        : [
            ...Friends.all,
            ...Friends.guests,
          ].where((f) => f.id == card.friend).firstOrNull;
    final area = Garden.areas.where((a) => a.id == card.bg).firstOrNull;
    final bg = area == null
        ? ArtRef(
            ending
                ? 'assets/art/story/ending.webp'
                : 'assets/art/areas/${card.bg}_bg.webp',
            '',
          )
        : Art.areaBackground(area);
    final g = card.grade.index;
    final colors = cardFrames[g];
    final big = k > 1.5;
    Widget photo = ClipRRect(
      borderRadius: BorderRadius.circular(4 * k),
      child: AspectRatio(
        aspectRatio: 1,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (bg.available)
              Image.asset(
                bg.path,
                fit: BoxFit.cover,
                alignment: const Alignment(0, 0.4),
                cacheWidth: (260 * k).round(),
              )
            else
              const ColoredBox(color: Color(0xFFEFF6E6)),
            if (def != null)
              Align(
                alignment: const Alignment(0, 1.15),
                child: ArtImage(
                  cardFriendArt(def, card, big: big),
                  size: 70 * k,
                ),
              ),
            // 반짝 이상: 빛 줄기 한 줄
            if (g > 0)
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: const Alignment(-1, -1),
                      end: const Alignment(1, 1),
                      colors: [
                        Colors.white.withValues(alpha: 0),
                        Colors.white.withValues(alpha: 0.35),
                        Colors.white.withValues(alpha: 0),
                      ],
                      stops: const [0.35, 0.5, 0.65],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    final body = Container(
      width: width,
      padding: EdgeInsets.all(3.5 * k),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        borderRadius: BorderRadius.circular(8 * k),
        boxShadow: [
          BoxShadow(
            color: g >= 2
                ? colors.last.withValues(alpha: 0.45)
                : const Color(0x22000000),
            blurRadius: g >= 2 ? 8 * k : 4 * k,
            offset: Offset(0, 2 * k),
          ),
        ],
      ),
      child: Container(
        padding: EdgeInsets.fromLTRB(3 * k, 3 * k, 3 * k, 2 * k),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(5 * k),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            photo,
            if (showFx) SizedBox(height: 2 * k),
            if (showFx)
              SizedBox(
                height: 18 * k,
                child: Center(
                  child: FitLine.oneLine(
                    cardFxShort(card.effect, card.value),
                    textAlign: TextAlign.center,
                    iconScale: 1.0,
                    style: TextStyle(
                      fontSize: 13 * k,
                      color: const Color(0xFF6B4E2E),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          body,
          // 등급 별 (반짝 1 · 황금 2 · 무지개 3)
          if (g > 0)
            Positioned(
              left: 6 * k,
              top: 6 * k,
              child: Row(
                children: [
                  for (var i = 0; i < g; i++)
                    Icon(
                      Icons.star_rounded,
                      size: 13 * k,
                      color: colors.last,
                      shadows: const [
                        Shadow(color: Colors.white, blurRadius: 3),
                      ],
                    ),
                ],
              ),
            ),
          if (count > 1)
            // 수량은 사진 오른쪽 아래 (빨간 새 점 · 등급 별과 겹치지 않게)
            Positioned(
              right: 9 * k,
              bottom: (showFx ? 28.5 : 9.5) * k,
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: 6 * k,
                  vertical: 1 * k,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF6B4E2E),
                  borderRadius: BorderRadius.circular(10 * k),
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                child: Text(
                  '×$count',
                  style: TextStyle(fontSize: 12 * k, color: Colors.white),
                ),
              ),
            ),
          if (isNew)
            Positioned(
              right: -3 * k,
              top: -3 * k,
              child: Container(
                width: 12 * k,
                height: 12 * k,
                decoration: BoxDecoration(
                  color: const Color(0xFFD8392A),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

String cardLookName(PhotoCard c) =>
    c.look.isEmpty ? tr('card.lookBase') : tr('outfit.${c.look}');

/// 친구 · 옷. 옷이 없는 깜짝 손님은 이름만.
String cardWho(PhotoCard c) => Friends.guests.any((f) => f.id == c.friend)
    ? friendName(c.friend)
    : '${friendName(c.friend)} · ${cardLookName(c)}';

String cardBgName(String id) {
  if (id == Bloom.endBg) return tr('bloom.title');
  final a = Garden.areas.where((x) => x.id == id).firstOrNull;
  if (a != null) return tr(a.key);
  return tr('event.${id.replaceFirst('ev_', '')}.garden');
}

/// 사진 카드 뒷면: ? 하나. 등급은 뒤집기 전까지 보이지 않는다 (D-338).
class CardBack extends StatelessWidget {
  const CardBack({super.key, required this.width});
  final double width;
  @override
  Widget build(BuildContext context) {
    final k = width / 92;
    TextStyle mark([Paint? stroke]) => TextStyle(
      fontSize: 58 * k,
      height: 1.1,
      color: stroke == null ? const Color(0xFFFFF9EA) : null,
      foreground: stroke,
    );
    return Container(
      width: width,
      height: width * 1.2,
      padding: EdgeInsets.all(5 * k),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF9EA),
        borderRadius: BorderRadius.circular(8 * k),
        border: Border.all(color: const Color(0xFF5A3A1E), width: 1.2 * k),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(5 * k),
        child: CustomPaint(
          painter: const _CardBackPainter(),
          child: Center(
            child: Stack(
              children: [
                Text(
                  '?',
                  style: mark(
                    Paint()
                      ..style = PaintingStyle.stroke
                      ..strokeJoin = StrokeJoin.round
                      ..strokeWidth = 5 * k
                      ..color = const Color(0xFF4E8A3C),
                  ),
                ),
                Text('?', style: mark()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 카드 뒷면 바탕: 초록 + 물방울 무늬 + 안쪽 테두리.
class _CardBackPainter extends CustomPainter {
  const _CardBackPainter();
  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFA9D68A), Color(0xFF6FAE5B)],
        ).createShader(Offset.zero & s),
    );
    final gap = s.width / 7;
    final dot = Paint()..color = const Color(0x38FFFFFF);
    for (var row = 0; row * gap * 0.86 < s.height + gap; row++) {
      for (var x = row.isEven ? 0.0 : gap / 2; x < s.width + gap; x += gap) {
        canvas.drawCircle(Offset(x, row * gap * 0.86), gap * 0.16, dot);
      }
    }
    final m = s.width * 0.055;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        (Offset.zero & s).deflate(m),
        Radius.circular(m * 1.1),
      ),
      Paint()
        ..color = const Color(0xAAFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s.width * 0.014,
    );
  }

  @override
  bool shouldRepaint(_CardBackPainter old) => false;
}

/// 도감 공통 줄 (D-239 배치 규칙): 머리 줄(제목 · 모은 수 · 전체 보기) + 가로로 미는 한 줄.
/// 친구 · 사진 카드 · 계절 · 기념품 … 모든 칸이 이 모양을 따른다 (도감이 끝없이 길어지지 않게).
class BookStrip extends StatefulWidget {
  const BookStrip({
    super.key,
    required this.title,
    required this.children,
    this.count,
    this.onAll,
    this.note,
    this.height = 132,
    this.dot = false,
    this.startAt = 0,
    this.itemExtent = 0,
  });
  final String title;
  final String? count;
  final String? note;
  final List<Widget> children;
  final VoidCallback? onAll;
  final double height;

  /// '전체 보기'에 빨간 점: 이 칸에 새로 찾은 것 · 받을 보상이 있다 (D-257)
  final bool dot;

  /// 처음 열 때 이 칸(번호)이 보이게 밀어 둔다. [itemExtent] = 칸 폭 + 간격.
  final int startAt;
  final double itemExtent;

  @override
  State<BookStrip> createState() => _BookStripState();
}

class _BookStripState extends State<BookStrip> {
  late final ScrollController _scroll = ScrollController(
    initialScrollOffset: max(0, widget.startAt - 1) * widget.itemExtent,
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.title,
        count = widget.count,
        note = widget.note,
        onAll = widget.onAll,
        children = widget.children;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // '전체 보기' 칩이 얇아 제목 줄 전체를 누르는 자리로 (D-404)
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onAll,
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: FitLine(
                        title,
                        maxLines: 2,
                        style: const TextStyle(fontSize: 18),
                      ),
                    ),
                    if (count != null) ...[
                      const SizedBox(width: 6),
                      Text(
                        count,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              if (onAll != null)
                dotted(
                  widget.dot,
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2D3B5)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          tr('book.all'),
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF6B4E2E),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: Color(0xFF6B4E2E),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (note != null)
          IconText(
            note,
            style: const TextStyle(fontSize: 13, color: Colors.black54),
          ),
        const SizedBox(height: 6),
        SizedBox(
          height: widget.height,
          child: ListView.separated(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            padding: const EdgeInsets.only(top: 6, right: 6),
            itemCount: children.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) => children[i],
          ),
        ),
      ],
    );
  }
}

/// 사진 카드 효과 합계 판 (전체 보기 맨 위): 8가지 효과 · 지금 합계 / 최대.
class CardTotals extends StatelessWidget {
  const CardTotals({super.key, required this.owned});
  final Map<String, int> owned;
  @override
  Widget build(BuildContext context) {
    final t = PhotoCards.totals(owned);
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF6DC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF0D9A0)),
      ),
      child: LayoutBuilder(
        builder: (c, box) {
          final cols = box.maxWidth < 300 ? 1 : 2;
          final w = (box.maxWidth - 8 * (cols - 1)) / cols;
          return Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final e in CardEffect.values)
                SizedBox(
                  width: w,
                  child: Row(
                    children: [
                      Expanded(
                        child: FitLine.oneLine(
                          cardFxLong(e, t[e] ?? 0),
                          iconScale: 1.0,
                          style: TextStyle(
                            fontSize: 14,
                            color: (t[e] ?? 0) > 0
                                ? const Color(0xFF6B4E2E)
                                : Colors.black38,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// 사진첩 전체 보기: 효과 합계 · 모은 장면 수 · 등급 고르기 · 카드 격자.
Future<void> showCardAlbum(BuildContext context, GameState game) {
  final fresh = Set<String>.of(game.newCards);
  game.seenCards();
  return showGameSheet(
    context,
    game,
    () => SheetFrame(
      title: tr('card.album'),
      help: Explain.cards,
      icon: 'garden_album',
      child: _CardAlbumBody(
        owned: game.cards,
        scenes: PhotoCards.sceneCount,
        fresh: fresh,
      ),
    ),
  );
}

class _CardAlbumBody extends StatefulWidget {
  const _CardAlbumBody({
    required this.owned,
    required this.scenes,
    this.fresh = const {},
  });
  final Map<String, int> owned;
  final int scenes;
  final Set<String> fresh;
  @override
  State<_CardAlbumBody> createState() => _CardAlbumBodyState();
}

class _CardAlbumBodyState extends State<_CardAlbumBody> {
  int grade = -1; // -1 = 전체
  @override
  Widget build(BuildContext context) {
    final cards =
        [
          for (final e in widget.owned.entries)
            if (PhotoCard.parse(e.key) case final c?) (c, e.value),
        ]..sort((a, b) {
          final fa = widget.fresh.contains(a.$1.key) ? 1 : 0;
          final fb = widget.fresh.contains(b.$1.key) ? 1 : 0;
          if (fa != fb) return fb - fa;
          return b.$1.grade.index.compareTo(a.$1.grade.index);
        });
    // 가진 등급만 고르게 (빈 화면이 나오지 않게)
    final grades = {for (final x in cards) x.$1.grade.index}.toList()..sort();
    final shown = [
      for (final x in cards)
        if (grade < 0 || x.$1.grade.index == grade) x,
    ];
    final scenes = {for (final x in cards) x.$1.scene}.length;
    final sheets = cards.fold(0, (a, x) => a + x.$2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: IconText(
            tr('card.totals'),
            style: const TextStyle(fontSize: 16),
          ),
        ),
        const SizedBox(height: 4),
        CardTotals(owned: widget.owned),
        const SizedBox(height: 10),
        IconText(
          tr('card.progress', {'n': scenes, 'max': widget.scenes, 'c': sheets}),
          style: const TextStyle(fontSize: 14, color: Colors.black54),
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final g in [-1, if (grades.length > 1) ...grades])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(
                      g < 0
                          ? tr('card.all')
                          : tr('card.grade.${CardGrade.values[g].name}'),
                      style: const TextStyle(fontSize: 13),
                    ),
                    selected: grade == g,
                    onSelected: (_) => setState(() => grade = g),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (c, box) {
            final cols = max(3, (box.maxWidth / 104).floor());
            final w = (box.maxWidth - 10 * (cols - 1)) / cols;
            return Wrap(
              spacing: 10,
              runSpacing: 12,
              children: [
                for (final (card, n) in shown)
                  PhotoCardView(
                    card: card,
                    count: n,
                    width: w,
                    isNew: widget.fresh.contains(card.key),
                    onTap: () => showCardDetail(context, card, n, widget.owned),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// 카드 자세히: 큰 카드 · 친구 · 옷 · 배경 · 효과 × 장 수.
Future<void> showCardDetail(
  BuildContext context,
  PhotoCard card,
  int n,
  Map<String, int> owned,
) => popDialog<void>(
  context: context,
  builder: (ctx) => GameDialog(
    bg: 'renew_studio',
    banner: card.grade.index >= 2 ? 'gold' : 'green',
    onClose: () => Navigator.pop(ctx),
    title: Text(tr('card.grade.${card.grade.name}')),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PhotoCardView(card: card, count: n, width: 180),
        const SizedBox(height: 10),
        FitLine.oneLine(
          card.bg == Bloom.endBg ? tr('bloom.gift2Sub') : cardWho(card),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16),
        ),
        FitLine.oneLine(
          cardBgName(card.bg),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: Colors.black54),
        ),
        const SizedBox(height: 8),
        FitLine.oneLine(
          cardFxLong(card.effect, card.value * n),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16),
        ),
        if (n > 1)
          FitLine.oneLine(
            tr('card.stack', {
              'v': cardFxValue(card.effect, card.value),
              'n': n,
            }),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: Color(0xFF8A6A3A)),
          ),
      ],
    ),
  ),
);

/// 도감 친구 칸 (가로 줄용): 그림 · 이름 · Lv. 아직 못 만난 친구는 흐리게 '?'.
class FriendTile extends StatelessWidget {
  const FriendTile({
    super.key,
    required this.def,
    required this.has,
    required this.level,
    this.outfit,
    this.onTap,
  });
  final FriendDef def;
  final bool has;
  final int level;
  final String? outfit;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      width: 84,
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
      decoration: BoxDecoration(
        color: has ? Colors.white : const Color(0xFFEDE8DC),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Opacity(
            opacity: has ? 1 : 0.2,
            child: ArtImage(Art.friend(def, outfit: outfit), size: 62),
          ),
          const Spacer(),
          FitLine.oneLine(
            has ? friendName(def.id) : tr('book.unknown'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14),
          ),
          Text(
            has ? lvText(level) : ' ',
            style: const TextStyle(fontSize: 12, color: Color(0xFF5E6B5E)),
          ),
        ],
      ),
    ),
  );
}

/// 결제 상품 안의 정해진 사진 카드 (D-239): 확률 없이 이 카드 그대로. 누르면 자세히.
class PackCardLine extends StatelessWidget {
  const PackCardLine({super.key, required this.card, required this.owned});
  final PhotoCard card;
  final Map<String, int> owned;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => showCardDetail(context, card, owned[card.key] ?? 1, owned),
    child: Container(
      padding: const EdgeInsets.fromLTRB(6, 6, 8, 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardFrames[card.grade.index].last),
      ),
      child: Row(
        children: [
          PhotoCardView(card: card, width: 46),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FitLine(
                  '${tr('card.inPack')} · ${tr('card.grade.${card.grade.name}')}',
                  maxLines: 2,
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.15,
                    color: Color(0xFF5A3A22),
                  ),
                ),
                const SizedBox(height: 2),
                FitLine(
                  cardFxLong(card.effect, card.value),
                  maxLines: 2,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.15,
                    color: Color(0xFF8A6A3A),
                  ),
                ),
              ],
            ),
          ),
          ArtImage(Art.icon('chevron'), size: 18),
        ],
      ),
    ),
  );
}
