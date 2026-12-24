import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/format.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import 'widgets/fit_line.dart';
import 'widgets/icon_text.dart';

/// 결제 버튼 아래 청약철회 안내 한 줄 (D-196, 전자상거래법: 철회 제한을 결제하는 곳에 알린다).
class RefundLine extends StatelessWidget {
  const RefundLine({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: FitLine(
      tr('shop.refundShort'),
      textAlign: TextAlign.center,
      minScale: 0.6,
      style: const TextStyle(fontSize: 12, color: Color(0xFF8A7560)),
    ),
  );
}

/// 저금통 막대 (D-113, D-202): 모은 수는 막대 위 오른쪽, 막대 안엔 파란 다이아 물만.
/// 깰 수 있는 자리는 막대를 가로지르는 눈금 + 그 아래 작은 자물쇠(모이면 체크).
/// 손잡이처럼 보이던 메달과 숫자를 가리던 문제를 없앴다.
class PiggyBar extends StatelessWidget {
  const PiggyBar({super.key, required this.game});
  final GameState game;

  double get value => game.piggyGems / Piggy.cap;
  double get mark => Piggy.minBreak / Piggy.cap;
  String get label =>
      '[[diamond]] ${fmtInt(game.piggyGems)} / ${fmtInt(Piggy.cap)}';

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      const h = 22.0, inset = 4.0, top = 22.0, icon = 16.0;
      final w = c.maxWidth;
      final inner = w - inset * 2;
      final mx = inset + inner * mark;
      final ready = value >= mark;
      return SizedBox(
        height: top + h + icon + 2,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: top - 2,
              child: Align(
                alignment: Alignment.centerRight,
                child: IconText(
                  label,
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 15,
                    color: Color(0xFF2F4F6B),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: top,
              height: h,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFFF3E4C8),
                  borderRadius: BorderRadius.circular(h / 2),
                  border: Border.all(color: const Color(0xFF5A3A22), width: 2),
                ),
              ),
            ),
            Positioned(
              left: inset,
              top: top + inset,
              height: h - inset * 2,
              width: max(h - inset * 2, inner * value.clamp(0.0, 1.0)),
              child: Opacity(
                opacity: value <= 0 ? 0 : 1,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF9FE2FF), Color(0xFF3F9AD6)],
                    ),
                    borderRadius: BorderRadius.circular(h),
                  ),
                ),
              ),
            ),
            // 깰 수 있는 자리: 막대를 가로지르는 눈금
            Positioned(
              left: mx - 1.5,
              top: top - 3,
              width: 3,
              height: h + 6,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFF5A3A22),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Positioned(
              left: mx - icon / 2,
              top: top + h + 2,
              width: icon,
              height: icon,
              child: ArtImage(
                ready ? Art.icon('check') : Art.icon('event_gold_lock'),
                size: icon,
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// 패키지 그림: 큰 그림(frames/*_hero) → 아이콘 → 대체 아이콘 순서로 있는 것 (D-164).
ArtRef offerArt(String hero, String icon, String fallback) {
  if (Art.frame(hero).available) return Art.frame(hero);
  if (Art.icon(icon).available) return Art.icon(icon);
  return Art.icon(fallback);
}

/// 단계 묶음이 열린 이유 한 줄 ('새 구역 기념' · '레벨 20 기념').
String milestoneReason(String? key) {
  if (key == null) return '';
  if (key.startsWith('lv:')) {
    return tr('msOffer.level', {'n': key.substring(3)});
  }
  return tr('msOffer.area');
}
