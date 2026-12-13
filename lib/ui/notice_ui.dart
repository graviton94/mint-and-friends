// 큰 알림 창 (이벤트 시작 · 큰 업데이트) + 이벤트 정원 화면 (D-240 시안).
import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/event_pass.dart';
import '../i18n/l10n.dart';
import 'widgets/fit_line.dart';
import 'widgets/icon_text.dart';

/// 이벤트 · 큰 업데이트 알림: 위에 큰 배너 그림, 제목 · 기간, 보상 3칸, '참여하기'.
/// 업데이트 쪽지(우편)보다 큰 소식에만 쓴다 (한 달 이벤트 시작 · 새 장 열림).
Future<void> showBigNotice(
  BuildContext context, {
  required String banner,
  required String tag,
  required String title,
  required String period,
  required List<(ArtRef, String)> rewards,
  required String cta,
  VoidCallback? onGo,
}) => showDialog<void>(
  context: context,
  barrierColor: const Color(0xAA1E1A14),
  builder: (ctx) {
    final w = MediaQuery.sizeOf(ctx).width;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: w < 360 ? 12 : 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBF0),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFF0D9A0), width: 3),
            boxShadow: const [
              BoxShadow(color: Color(0x55000000), blurRadius: 24),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  AspectRatio(
                    aspectRatio: 2,
                    child: Image.asset(banner, fit: BoxFit.cover),
                  ),
                  // 아래로 갈수록 종이색으로 번지게 (제목이 그림 위에 겹쳐도 읽히게)
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            const Color(0x00FFFBF0),
                            const Color(0x00FFFBF0),
                            const Color(0xFFFFFBF0).withValues(alpha: 0.95),
                          ],
                          stops: const [0, 0.6, 1],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    top: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD8392A),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        tag,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 6,
                    top: 6,
                    child: IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Color(0xCCFFFFFF),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.close_rounded, size: 20),
                      ),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FitLine.oneLine(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 26,
                        color: Color(0xFF5A3B1E),
                      ),
                    ),
                    const SizedBox(height: 2),
                    IconText(
                      period,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF8A6A3A),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final (i, r) in rewards.indexed) ...[
                          if (i > 0) const SizedBox(width: 8),
                          Expanded(
                            child: _RewardTile(art: r.$1, label: r.$2),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 52,
                      child: FilledButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          onGo?.call();
                        },
                        child: Text(cta, style: const TextStyle(fontSize: 20)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  },
);

class _RewardTile extends StatelessWidget {
  const _RewardTile({required this.art, required this.label});
  final ArtRef art;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFF0D9A0)),
    ),
    child: Column(
      children: [
        ArtImage(art, size: 54),
        const SizedBox(height: 4),
        SizedBox(
          height: 34,
          child: Center(
            child: FitLine(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, height: 1.15),
            ),
          ),
        ),
      ],
    ),
  );
}

/// 이벤트 그림 (토큰 · 장식). 그림이 들어오기 전엔 새싹 아이콘으로 대신한다.
ArtRef eventArt(String id, String name) {
  final r = Art.icon('ev_${id}_$name');
  return r.available ? r : Art.icon('event_sprout');
}

/// 이달 이벤트 알림 (1일 첫 접속).
Future<void> showEventNotice(
  BuildContext context,
  EventDef def, {
  VoidCallback? onGo,
}) {
  final f = Friends.byId(def.friend);
  final look = Art.outfitArt(f, def.outfit);
  return showBigNotice(
    context,
    banner: def.banner,
    tag: tr('notice.eventTag'),
    title: tr('event.name.${def.id}'),
    period: tr('notice.period', {
      'm': def.month,
      'd': DateTime(def.year, def.month + 1, 0).day,
    }),
    rewards: [
      (eventArt(def.id, 'token'), tr('notice.rwGarden')),
      (Art.icon('garden_album'), tr('notice.rwCard')),
      (
        look.available ? look : Art.icon('outfit'),
        tr('event.outfit.${def.id}'),
      ),
    ],
    cta: tr('notice.join'),
    onGo: onGo,
  );
}

/// 이벤트 정원 (시안): 이달 배경 + 8자리. 이벤트 토큰으로 장식을 하나씩 들인다.
/// 들인 장식 · 효과는 재단장에도, 달이 지나도 남는다 (이벤트 정원은 순환 밖).
class EventGardenView extends StatelessWidget {
  const EventGardenView({
    super.key,
    required this.def,
    required this.tokens,
    required this.placed,
    required this.costs,
    required this.decor,
    required this.background,
  });
  final EventDef def;
  final int tokens;
  final Set<int> placed;
  final List<int> costs;
  final List<String> decor;
  final ArtRef background;

  static const slots = [
    Offset(0.18, 0.58),
    Offset(0.42, 0.66),
    Offset(0.70, 0.60),
    Offset(0.86, 0.78),
    Offset(0.12, 0.84),
    Offset(0.36, 0.88),
    Offset(0.62, 0.86),
    Offset(0.86, 0.46),
  ];

  @override
  Widget build(BuildContext context) {
    final next = [
      for (var i = 0; i < 8; i++)
        if (!placed.contains(i)) i,
    ].firstOrNull;
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBF0),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.maybePop(context),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  Expanded(
                    child: FitLine.oneLine(
                      tr('event.${def.id}.garden'),
                      style: const TextStyle(fontSize: 20),
                    ),
                  ),
                  _TokenChip(id: def.id, n: tokens),
                ],
              ),
            ),
            AspectRatio(
              aspectRatio: 1.5,
              child: LayoutBuilder(
                builder: (c, box) => Stack(
                  children: [
                    Positioned.fill(
                      child: background.available
                          ? Image.asset(background.path, fit: BoxFit.cover)
                          : const ColoredBox(color: Color(0xFFDCEBF5)),
                    ),
                    for (var i = 0; i < 8; i++)
                      Positioned(
                        left: slots[i].dx * box.maxWidth - 30,
                        top: slots[i].dy * box.maxHeight - 52,
                        child: placed.contains(i)
                            ? ArtImage(eventArt(def.id, decor[i]), size: 60)
                            : _EmptySlot(cost: costs[i], next: i == next),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FitLine.oneLine(
                      tr('evg.progress', {'n': placed.length, 'max': 8}),
                      style: const TextStyle(fontSize: 17),
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: placed.length / 8,
                        minHeight: 10,
                        color: const Color(0xFF6FAE5B),
                        backgroundColor: const Color(0xFFE8E0CC),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _InfoRow(icon: 'star', text: tr('evg.howStar')),
                    _InfoRow(icon: 'garden_album', text: tr('evg.done')),
                    _InfoRow(icon: 'renew', text: tr('evg.keep')),
                    if (next != null) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 50,
                        child: FilledButton(
                          onPressed: tokens >= costs[next] ? () {} : null,
                          child: IconText(
                            tr('evg.place', {
                              'name': tr('evg.decor.${decor[next]}'),
                              'n': costs[next],
                            }),
                            iconScale: 1.0,
                            style: const TextStyle(fontSize: 17),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TokenChip extends StatelessWidget {
  const _TokenChip({required this.id, required this.n});
  final String id;
  final int n;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(4, 2, 12, 2),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFF0D9A0)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ArtImage(eventArt(id, 'token'), size: 26),
        const SizedBox(width: 4),
        Text('$n', style: const TextStyle(fontSize: 17)),
      ],
    ),
  );
}

class _EmptySlot extends StatelessWidget {
  const _EmptySlot({required this.cost, required this.next});
  final int cost;
  final bool next;
  @override
  Widget build(BuildContext context) => Container(
    width: 60,
    height: 60,
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: next ? 0.75 : 0.45),
      shape: BoxShape.circle,
      border: Border.all(
        color: next ? const Color(0xFFE0A21B) : Colors.white,
        width: next ? 3 : 2,
      ),
    ),
    alignment: Alignment.center,
    child: Text(
      '$cost',
      style: TextStyle(
        fontSize: 16,
        color: next ? const Color(0xFF8A5A10) : const Color(0xFF6B6B6B),
      ),
    ),
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});
  final String icon;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ArtImage(Art.icon(icon), size: 22),
        const SizedBox(width: 8),
        Expanded(
          child: IconText(
            text,
            style: const TextStyle(fontSize: 14, color: Color(0xFF5A4A35)),
          ),
        ),
      ],
    ),
  );
}
