import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/game_state.dart';
import 'widgets/confetti.dart';

/// 레벨업 축하 무대 (D-296): 지금 정원 배경 위에서 내가 가진 옷을 입은 친구 셋이
/// 폴짝 뛰며 축하하고, 양쪽 폭죽이 터진다.
class LevelUpStage extends StatefulWidget {
  const LevelUpStage({super.key, required this.game, required this.level});
  final GameState game;
  final int level;

  static const double height = 150;

  /// 축하할 친구 셋 (친구 id, 그림). 가진 옷을 입은 친구를 먼저, 모자라면 지금 옷.
  static List<ArtRef> pick(GameState game, int seed) {
    final rng = Random(seed);
    final out = <ArtRef>[];
    final used = <String>{};
    ArtRef? pose(FriendDef f, String? outfit) {
      final base = outfit == null ? f.id : '${f.id}_$outfit';
      for (final p in rng.nextBool() ? ['wave', 'happy'] : ['happy', 'wave']) {
        final path = 'assets/art/friends/${base}_$p.webp';
        if (Art.has(path)) return ArtRef(path, f.emoji);
      }
      final r = Art.friend(f, happy: true, outfit: outfit);
      return r.available ? r : null;
    }

    final owned =
        game.ownedOutfits
            .map((s) => s.split(':'))
            .where((p) => p.length == 2 && game.friends.contains(p[0]))
            .toList()
          ..shuffle(rng);
    for (final p in owned) {
      if (out.length >= 3 || used.contains(p[0])) continue;
      final f = Friends.all.where((x) => x.id == p[0]).firstOrNull;
      final r = f == null ? null : pose(f, p[1]);
      if (r == null) continue;
      used.add(p[0]);
      out.add(r);
    }
    final rest = game.friends.where((id) => !used.contains(id)).toList()
      ..shuffle(rng);
    for (final id in rest) {
      if (out.length >= 3) break;
      final f = Friends.all.where((x) => x.id == id).firstOrNull;
      final r = f == null ? null : pose(f, game.outfitOf(id));
      if (r == null) continue;
      used.add(id);
      out.add(r);
    }
    return out;
  }

  @override
  State<LevelUpStage> createState() => _LevelUpStageState();
}

class _LevelUpStageState extends State<LevelUpStage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..forward();
  late final List<ArtRef> _friends = LevelUpStage.pick(
    widget.game,
    widget.level * 31 + DateTime.now().day,
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bg = Art.areaBackground(Garden.areaAt(widget.game.currentArea));
    return SizedBox(
      height: LevelUpStage.height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFFCFE8B0),
                  border: Border.all(color: const Color(0xFFEAD9B5), width: 2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: bg.available
                    ? Image.asset(
                        bg.path,
                        fit: BoxFit.cover,
                        alignment: const Alignment(0, 0.3),
                      )
                    : null,
              ),
            ),
          ),
          // 친구들: 하나씩 폴짝 뛰어 들어와 가운데가 조금 크다
          Positioned(
            left: 0,
            right: 0,
            bottom: 6,
            child: LayoutBuilder(
              builder: (ctx, box) {
                final w = box.maxWidth;
                final size = min(96.0, w / 3.2);
                return AnimatedBuilder(
                  animation: _c,
                  builder: (ctx, _) => Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final (i, f) in _order(_friends).indexed)
                        _hop(i, f, i == 1 ? size * 1.12 : size),
                    ],
                  ),
                );
              },
            ),
          ),
          // 양쪽 폭죽: 펑 하고 튀어나온다
          for (final left in [true, false])
            Positioned(
              left: left ? -10 : null,
              right: left ? null : -10,
              bottom: -10,
              child: AnimatedBuilder(
                animation: _c,
                builder: (ctx, child) {
                  final t = Curves.elasticOut.transform(
                    ((_c.value - (left ? 0 : 0.06)) / 0.4).clamp(0.0, 1.0),
                  );
                  return Transform.scale(scale: t, child: child);
                },
                child: ArtImage(Art.icon('party'), size: 52, flipX: !left),
              ),
            ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 20,
            child: Center(child: ConfettiBurst(width: 260, seed: 11)),
          ),
        ],
      ),
    );
  }

  /// 가운데가 첫 번째 (가장 먼저 고른 친구가 주인공)
  List<ArtRef> _order(List<ArtRef> l) => l.length < 3 ? l : [l[1], l[0], l[2]];

  Widget _hop(int i, ArtRef f, double size) {
    // 0.1s 간격으로 들어와 두 번 폴짝
    final t = ((_c.value - 0.08 * i) / 0.7).clamp(0.0, 1.0);
    final enter = Curves.easeOutBack.transform((t / 0.35).clamp(0.0, 1.0));
    final hop = t < 0.35 ? 0.0 : sin((t - 0.35) / 0.65 * pi * 2).abs();
    return Transform.translate(
      offset: Offset(0, (1 - enter) * 40 - hop * 10),
      child: Opacity(
        opacity: enter.clamp(0.0, 1.0),
        child: ArtImage(f, size: size, flipX: i == 2),
      ),
    );
  }
}
