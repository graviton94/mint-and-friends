import 'package:material_ui/material_ui.dart';

import '../../art/art.dart';
import '../theme.dart';
import 'fit_line.dart';
import 'frame_box.dart';
import 'icon_text.dart';
import 'round_frame.dart';

const _ink = Color(0xFF4E3B29);
const _soft = Color(0xFF7A6650);
const _gold = Color(0xFFB0640A);

/// 작은 창 안의 공용 칸들: 글자만 놓인 창 대신 그림 칸 · 비교 카드 · 막대로 보여 준다.

/// 받을 것 한 칸: 큰 그림 + 수량 (+ 이름).
class RewardTile extends StatelessWidget {
  const RewardTile({
    super.key,
    required this.art,
    required this.value,
    this.label,
    this.size = 58,
    this.small = false,
  });

  /// 수량 대신 이름이 들어가는 작은 칸.
  final bool small;
  final Widget art;
  final String value;
  final String? label;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(8, 9, 8, 9),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFFBEA), Color(0xFFFFEDB8)],
      ),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFE6BD62), width: 2),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: size,
          child: Center(child: art),
        ),
        const SizedBox(height: 3),
        FitLine.oneLine(
          value,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: small ? 15 : 21, height: 1.2, color: _ink),
        ),
        if (label != null)
          FitLine.oneLine(
            label!,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: _soft),
          ),
      ],
    ),
  );
}

class RewardTiles extends StatelessWidget {
  const RewardTiles(this.tiles, {super.key});
  final List<Widget> tiles;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (final (i, t) in tiles.indexed) ...[
        if (i > 0) const SizedBox(width: 10),
        // 하나뿐이면 창 폭을 다 채우지 않는다
        if (tiles.length == 1)
          SizedBox(width: 168, child: t)
        else
          Expanded(child: t),
      ],
    ],
  );
}

/// 얼마나 했는지 / 남았는지: 그림 + 굵은 막대 + 숫자.
class MeterCard extends StatelessWidget {
  const MeterCard({
    super.key,
    required this.art,
    required this.label,
    required this.n,
    required this.max,
    this.value,
  });

  /// 숫자 대신 쓸 글 (시간 등).
  final String? value;
  final ArtRef art;
  final String label;
  final int n, max;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(10, 9, 14, 11),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFE2D3B5), width: 1.5),
    ),
    child: Row(
      children: [
        ArtImage(art, size: 44),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: FitLine.oneLine(
                      label,
                      style: const TextStyle(fontSize: 15, color: _soft),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    value ?? '$n / $max',
                    style: const TextStyle(fontSize: 19, color: _ink),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              LinearProgressIndicator(
                value: max == 0 ? 0 : (n / max).clamp(0.0, 1.0),
                minHeight: 11,
                color: const Color(0xFFF0B429),
                backgroundColor: const Color(0xFFEDE3CC),
                borderRadius: BorderRadius.circular(6),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// 고르기 카드 하나: 이름 · 받을 것 · 버튼.
class OfferChoice {
  const OfferChoice({
    required this.title,
    required this.items,
    required this.button,
    required this.onTap,
    this.best = false,
    this.ad = false,
    this.lead = false,
  });
  final String title;

  /// 첫째는 크게, 나머지는 아래 작은 줄로.
  final List<(ArtRef, String)> items;
  final String button;
  final VoidCallback onTap;
  final bool best;

  /// 광고를 보고 받는 쪽 (버튼에 광고 그림).
  final bool ad;

  /// 둘째 것도 눈에 띄게 (깜짝 손님의 별, D-455).
  final bool lead;
}

/// 그냥 받기 | 광고 보고 더 받기: 두 카드를 나란히 놓고 견준다.
class OfferPair extends StatelessWidget {
  const OfferPair({super.key, required this.plain, required this.big});
  final OfferChoice plain, big;

  Widget _card(OfferChoice o) => Container(
    padding: const EdgeInsets.fromLTRB(9, 9, 9, 10),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: o.best
            ? const [Color(0xFFFFF8DC), Color(0xFFFFE08A)]
            : const [Color(0xFFFFFFFF), Color(0xFFFFF8EA)],
      ),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(
        color: o.best ? const Color(0xFFE0A100) : const Color(0xFFE2D3B5),
        width: o.best ? 3 : 1.5,
      ),
    ),
    child: Column(
      children: [
        FitLine.oneLine(
          o.title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: o.best ? 17 : 15,
            color: o.best ? const Color(0xFFB0640A) : _soft,
          ),
        ),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // 큰 글씨에서는 그림이 줄어 자리를 내준다
              Flexible(
                child: ArtImage(o.items.first.$1, size: o.best ? 68 : 54),
              ),
              const SizedBox(height: 2),
              FitLine.oneLine(
                o.items.first.$2,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: o.best ? 25 : 20,
                  height: 1.1,
                  color: _ink,
                ),
              ),
              if (o.items.length > 1) ...[
                const SizedBox(height: 5),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final (i, e) in o.items.skip(1).indexed) ...[
                        if (i > 0) const SizedBox(width: 7),
                        ArtImage(e.$1, size: o.lead && i == 0 ? 36 : 24),
                        if (e.$2.isNotEmpty) ...[
                          const SizedBox(width: 3),
                          Text(
                            e.$2,
                            style: TextStyle(
                              fontSize: o.lead && i == 0 ? 24 : 16,
                              color: _ink,
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 7),
        SizedBox(
          height: 48,
          width: double.infinity,
          child: FilledButton(
            style: framedButton(
              FilledButton.styleFrom(
                backgroundColor: o.ad ? Palette.ad : null,
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              o.ad
                  ? 'button_purple'
                  : o.best
                  ? 'button_green'
                  : 'button_white',
            ),
            onPressed: o.onTap,
            child: FitLine.oneLine(
              o.ad ? '[[ad]] ${o.button}' : o.button,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                color: o.best || o.ad ? Colors.white : _ink,
              ),
            ),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => SizedBox(
    height: big.items.length > 1 ? 236 : 200,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: 10, child: _card(plain)),
        const SizedBox(width: 9),
        Expanded(flex: 12, child: _card(big)),
      ],
    ),
  );
}

/// 창 안의 짧은 설명 (그림 칸 아래).
class OfferNote extends StatelessWidget {
  const OfferNote(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => IconText(
    text,
    textAlign: TextAlign.center,
    style: const TextStyle(fontSize: 15, height: 1.35, color: _soft),
  );
}

/// 글이 주인공인 창의 금빛 판: 큰 글 한 줄 + 설명.
class OfferPlate extends StatelessWidget {
  const OfferPlate({super.key, required this.big, this.note});
  final String big;
  final String? note;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFFBEA), Color(0xFFFFEDB8)],
      ),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFE6BD62), width: 2),
    ),
    child: Column(
      children: [
        FitLine(
          big,
          maxLines: 2,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 23, height: 1.2, color: _ink),
        ),
        if (note != null && note!.isNotEmpty) ...[
          const SizedBox(height: 3),
          IconText(
            note!,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, height: 1.3, color: _soft),
          ),
        ],
      ],
    ),
  );
}

/// 지금 → 바꾼 뒤: 두 칸을 나란히 (제목, 값).
class NowThen extends StatelessWidget {
  const NowThen({super.key, required this.now, required this.then});
  final (String, String) now, then;

  Widget _box((String, String) v, bool gold) => Container(
    alignment: Alignment.center,
    padding: const EdgeInsets.fromLTRB(8, 7, 8, 8),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: gold
            ? const [Color(0xFFFFFBEA), Color(0xFFFFE9A8)]
            : const [Colors.white, Color(0xFFF8F1E2)],
      ),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(
        color: gold ? const Color(0xFFE0A93A) : const Color(0xFFE2D3B5),
        width: 2,
      ),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        FitLine.oneLine(
          v.$1,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 15, color: gold ? _gold : _soft),
        ),
        FitLine(
          v.$2,
          maxLines: 2,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: gold ? 18 : 16,
            height: 1.15,
            color: gold ? _ink : _soft,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 80,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: _box(now, false)),
        const SizedBox(width: 6),
        Center(child: ArtImage(Art.icon('chevron'), size: 20)),
        const SizedBox(width: 6),
        Expanded(child: _box(then, true)),
      ],
    ),
  );
}

/// 그림 + 한 줄 설명을 차례로 (칸이나 기능이 무엇을 하는지).
class OfferFacts extends StatelessWidget {
  const OfferFacts(this.rows, {super.key});
  final List<(ArtRef, String)> rows;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFE2D3B5), width: 1.5),
    ),
    child: Column(
      children: [
        for (final (i, r) in rows.indexed) ...[
          if (i > 0)
            const Divider(height: 1, thickness: 1, color: Color(0xFFF0E6D0)),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              children: [
                ArtImage(r.$1, size: 32),
                const SizedBox(width: 10),
                Expanded(
                  child: FitLine(
                    r.$2,
                    maxLines: 2,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.2,
                      color: _ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

/// 목록 창 맨 위의 그림 띠 (D-401): 왼쪽에 지금 형편 두 줄, 오른쪽에 그림.
class SheetHero extends StatelessWidget {
  const SheetHero({
    super.key,
    required this.bg,
    required this.big,
    required this.note,
    required this.art,
    this.tag,
  });

  /// 배경 (`assets/art/areas/` 의 이름).
  final String bg;
  final String big, note;

  /// 큰 줄 위의 작은 딱지.
  final String? tag;
  final Widget art;

  @override
  Widget build(BuildContext context) => RoundFrame(
    radius: 18,
    width: 2.5,
    line: const Color(0xFF7A5230),
    child: SizedBox(
      height: 118,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/art/areas/${bg}_bg.webp',
            fit: BoxFit.cover,
            alignment: const Alignment(0, -0.1),
            cacheWidth: 900,
            errorBuilder: (_, _, _) =>
                const ColoredBox(color: Color(0xFFCFE8B4)),
          ),
          // 글 쪽만 종이색으로 덮어 읽기 쉽게
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xF7FFFBF0),
                  Color(0xEBFFFBF0),
                  Color(0x00FFFBF0),
                ],
                stops: [0, 0.5, 0.86],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(13, 8, 8, 6),
            child: Row(
              children: [
                Expanded(
                  flex: 57,
                  // 긴 말에서도 자르지 않는다: 넘치면 글 묶음을 통째로 줄인다
                  child: LayoutBuilder(
                    builder: (_, c) => Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: SizedBox(
                          width: c.maxWidth,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (tag != null) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Palette.primary,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: FitLine.oneLine(
                                    tag!,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                              ],
                              FitLine(
                                big,
                                style: const TextStyle(
                                  fontSize: 20,
                                  height: 1.15,
                                  color: _ink,
                                ),
                              ),
                              const SizedBox(height: 3),
                              IconText(
                                note,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  height: 1.25,
                                  color: _soft,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 43,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: FittedBox(fit: BoxFit.scaleDown, child: art),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// 한 카드에 모은 줄들: 그림 · 이름(+ 작은 설명) · 오른쪽 값. 낱장 흰 줄을 여러 장 늘어놓지 않는다.
class FactCard extends StatelessWidget {
  const FactCard(this.rows, {super.key});
  final List<Fact> rows;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFE2D3B5), width: 1.5),
    ),
    child: Column(
      children: [
        for (final (i, r) in rows.indexed) ...[
          if (i > 0)
            const Divider(height: 1, thickness: 1, color: Color(0xFFF0E6D0)),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  ArtImage(r.art, size: 32),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 5,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FitLine(
                          r.name,
                          maxLines: 2,
                          style: const TextStyle(
                            fontSize: 15,
                            height: 1.2,
                            color: _ink,
                          ),
                        ),
                        if (r.sub != null)
                          FitLine(
                            r.sub!,
                            style: const TextStyle(
                              fontSize: 13,
                              height: 1.2,
                              color: _soft,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 3,
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: FitLine.oneLine(
                        r.done ? '[[check]] ${r.value}' : r.value,
                        style: TextStyle(
                          fontSize: 15,
                          color: r.done ? Palette.primary : _gold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

class Fact {
  const Fact(this.art, this.name, this.value, {this.sub, this.done = false});
  final ArtRef art;
  final String name, value;
  final String? sub;
  final bool done;
}
