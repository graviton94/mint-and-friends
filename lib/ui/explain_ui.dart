// 그림 설명 창 (D-395): 창 제목 옆 물음표를 누르면 뜬다. 민트 한마디 + 그림 셋.
import 'package:material_ui/material_ui.dart';

import 'widgets/pop_dialog.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/trips.dart';
import '../game/tuning.dart';
import '../i18n/l10n.dart';
import '../services/analytics_service.dart';
import 'trip_ui.dart';
import 'tutorial.dart';
import 'widgets/icon_text.dart';
import 'widgets/rich_dialog.dart';
import 'widgets/stage_band.dart';

enum Explain {
  trip('trip.title', 'seaside'),
  cards('card.album', 'yard'),
  field('field.title', 'yard'),
  outfit('menu.wardrobe', 'yard');

  const Explain(this.titleKey, this.bg);
  final String titleKey;
  final String bg;

  /// 한 번 저절로 열린 표시 (친구 여행만).
  String get tip => 'ex:$name';

  List<String> get icons => switch (this) {
    trip => [tripIcon, postcardIcon, 'garden_album'],
    cards => ['stamp', postcardIcon, 'gift', 'sparkle'],
    field => ['decorate', 'calendar', 'friends'],
    outfit => ['outfit', tripIcon, 'garden_album'],
  };
  String get hero => switch (this) {
    trip => tripIcon,
    cards => 'garden_album',
    field => 'party',
    outfit => 'outfit',
  };
  Map<String, Object> args(int row) => switch ((this, row)) {
    (trip, 1) => {'h': Trips.length.inHours},
    (trip, 3) || (cards, 2) => {'n': Trips.postcardsPerCard},
    (cards, 1) => {'n': CheckIn.stampAlbumAt},
    (cards, 3) => {'p': (Tuning.guestCardRate * 100).round()},
    _ => const {},
  };
}

/// [go] 가 있으면 새 기능 소개로 쓴다 (버튼이 그 기능을 연다).
Future<void> showExplain(
  BuildContext context,
  Explain e, {
  String? tag,
  String? cta,
  VoidCallback? go,
}) {
  Analytics.instance.log('explain_view', {'id': e.name});
  final fallback = StageBand(
    bg: e.bg,
    child: ArtImage(Art.icon(e.hero), size: 120),
  );
  return popDialog<void>(
    context: context,
    barrierColor: const Color(0xAA1E1A14),
    builder: (c) => RichDialog(
      band: e == Explain.trip
          ? RichBand.image(tripBanner, fallback: fallback)
          : fallback,
      bandRatio: 2.3,
      tag: tag,
      title: tr(e.titleKey),
      body: [
        const SizedBox(height: 8),
        CoachSay(text: tr('ex.${e.name}.say')),
        const SizedBox(height: 10),
        for (final (i, icon) in e.icons.indexed)
          Container(
            margin: EdgeInsets.only(top: i == 0 ? 0 : 7),
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2D3B5), width: 1.5),
            ),
            child: Row(
              children: [
                ArtImage(Art.icon(icon), size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: IconText(
                    tr('ex.${e.name}.${i + 1}', e.args(i + 1)),
                    style: const TextStyle(
                      fontSize: 16,
                      height: 1.3,
                      color: Color(0xFF4E3B29),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
      cta: cta ?? tr('ex.ok'),
      onCta: () {
        Navigator.pop(c);
        go?.call();
      },
      onClose: () => Navigator.pop(c),
    ),
  );
}
