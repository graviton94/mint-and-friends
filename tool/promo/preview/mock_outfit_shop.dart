// 옷 가게 목업 (미리보기 전용, 게임 코드에 들어가지 않는다).
// 새 상시 세트 그림이 아직 없어 계절 옷 그림을 '예시 그림'으로 빌려 쓴다.
import 'package:material_ui/material_ui.dart';

import 'art/art.dart';
import 'game/config.dart';
import 'game/game_state.dart';
import 'i18n/names.dart';
import 'ui/sheets.dart';
import 'ui/theme.dart';
import 'ui/widgets/fit_line.dart';
import 'ui/widgets/frame_box.dart';
import 'ui/widgets/icon_text.dart';

class MockSet {
  const MockSet(this.name, this.art, this.friends, {this.season});
  final String name;
  final String art; // 빌려 쓰는 옷 그림 id
  final List<String> friends;
  final String? season; // 계절 세트면 판매 기간
  int get full => friends.length * 120;
  int get price => (full * (season != null ? 0.75 : 0.8)).round();
}

const mockSets = [
  MockSet('겨울 옷', 'winter', [
    'bori', 'dubu', 'kwak', 'nabi', 'mochi', 'dotori', 'bogeul', //
    'danpung', 'kongtteok', 'monggeul', 'pposong',
  ], season: '12~2월'),
  MockSet('파자마 파티', 'picnic', ['bori', 'dubu', 'mochi', 'nabi']),
  MockSet('꼬마 요리사', 'autumn', ['kwak', 'dotori', 'kongtteok', 'pposong']),
  MockSet('바다 탐험대', 'summer', ['danpung', 'bogeul', 'monggeul']),
];

const _ink = Color(0xFF5A3A22);
const _line = Color(0xFFE2D3B5);

class _Header extends StatelessWidget {
  const _Header(this.text, this.icon, {this.faded = false});
  final String text;
  final String icon;
  final bool faded;
  @override
  Widget build(BuildContext context) => Opacity(
    opacity: faded ? 0.45 : 1,
    child: Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 2, top: 4),
      child: Row(
        children: [
          ArtImage(Art.icon(icon), size: 26),
          const SizedBox(width: 6),
          Flexible(
            flex: 5,
            child: FitLine(
              text,
              style: const TextStyle(fontSize: 18, color: _ink),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              height: 2,
              decoration: BoxDecoration(
                color: _line,
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// 친구 여럿이 겹쳐 선 세트 그림
class _Group extends StatelessWidget {
  const _Group(this.set, {required this.size, this.max = 3});
  final MockSet set;
  final double size;
  final int max;
  @override
  Widget build(BuildContext context) {
    final fs = set.friends.take(max).toList();
    final step = size * 0.55;
    return SizedBox(
      width: size + step * (fs.length - 1),
      height: size,
      child: Stack(
        children: [
          for (var i = fs.length - 1; i >= 0; i--)
            Positioned(
              left: step * i,
              child: ArtImage(
                Art.friend(Friends.byId(fs[i]), outfit: set.art),
                size: size,
              ),
            ),
        ],
      ),
    );
  }
}

Widget _tag(String text, Color color) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
  decoration: BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(8),
  ),
  child: Text(
    text,
    style: const TextStyle(fontSize: 12, color: Colors.white, height: 1.2),
  ),
);

class _SetCard extends StatelessWidget {
  const _SetCard(this.set, this.onTap);
  final MockSet set;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      width: 148,
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      decoration: BoxDecoration(
        color: set.season != null ? const Color(0xFFEAF3FA) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _line, width: 1.5),
      ),
      child: Column(
        children: [
          Row(
            children: [
              _tag(
                set.season != null ? '이번 계절' : '상시',
                set.season != null ? const Color(0xFF4E8FC4) : Palette.accent,
              ),
              const Spacer(),
              Text(
                '${set.friends.length}명',
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Center(child: _Group(set, size: 58)),
          const SizedBox(height: 4),
          FitLine.oneLine(
            set.name,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: _ink),
          ),
          Text(
            set.season != null ? '${set.season} 판매' : '언제든 살 수 있어요',
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: framedButton(
                FilledButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                'button_green',
              ),
              onPressed: onTap,
              child: FitLine.oneLine(
                '세트 [[diamond]] ${set.price}',
                style: const TextStyle(fontSize: 15, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// 상점 안 '옷 가게' 구역
Future<void> showMockOutfitShop(BuildContext context, GameState game) =>
    showGameSheet(
      context,
      game,
      () => SheetFrame(
        title: '상점',
        wallet: ['[[diamond]]${game.gems}'],
        pinned: const _MockTabs(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Header('다이아 충전', 'diamond', faded: true),
            Container(
              height: 46,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: const Text(
                '(기존 다이아 팩 자리)',
                style: TextStyle(fontSize: 13, color: Colors.black38),
              ),
            ),
            const _Header('옷 가게', 'outfit'),
            SizedBox(
              height: 194,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final s in mockSets)
                    _SetCard(s, () => showMockOutfitSet(context, game, s)),
                ],
              ),
            ),
            const SizedBox(height: 4),
            const IconText(
              '옆으로 넘기면 세트가 더 있어요. 세트를 누르면 한 벌씩도 살 수 있어요.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.black54),
            ),
            const SizedBox(height: 14),
            const _Header('다이아로 사기', 'coinbag', faded: true),
            Container(
              height: 46,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: const Text(
                '(기존 코인 꾸러미 · 부스트 자리)',
                style: TextStyle(fontSize: 13, color: Colors.black38),
              ),
            ),
          ],
        ),
      ),
    );

/// 세트 창: 친구별 한 벌 / 세트 전부
Future<void> showMockOutfitSet(
  BuildContext context,
  GameState game,
  MockSet set,
) => showGameSheet(
  context,
  game,
  () => SheetFrame(
    title: '${set.name} 세트',
    icon: 'outfit',
    wallet: ['[[diamond]]${game.gems}'],
    pinned: Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 6),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: framedButton(
                FilledButton.styleFrom(minimumSize: const Size(0, 50)),
                'button_gold',
              ),
              onPressed: () {},
              child: FitLine.oneLine(
                '세트 전부 [[diamond]] ${set.price}',
                style: const TextStyle(fontSize: 17, color: Colors.white),
              ),
            ),
          ),
          Positioned(
            right: 6,
            top: -10,
            child: TagRibbon(
              '${set.season != null ? 25 : 20}% 할인',
              tone: TagTone.red,
            ),
          ),
        ],
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, c) {
            final per = c.maxWidth < 330 ? 2 : 3;
            final fs = set.friends;
            return Column(
              children: [
                for (var i = 0; i < fs.length; i += per) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final f in fs.skip(i).take(per))
                        Expanded(child: _FriendCard(game, set, f)),
                      for (var k = fs.skip(i).take(per).length; k < per; k++)
                        const Spacer(),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        const IconText(
          '아직 못 만난 친구 옷도 미리 사 둘 수 있어요. 만나면 바로 입어요.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: Colors.black54),
        ),
      ],
    ),
  ),
);

class _FriendCard extends StatelessWidget {
  const _FriendCard(this.game, this.set, this.f);
  final GameState game;
  final MockSet set;
  final String f;
  @override
  Widget build(BuildContext context) {
    final owned = game.ownsOutfit(f, set.art);
    final met = game.friends.contains(f);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _line, width: 1.5),
      ),
      child: Column(
        children: [
          FitLine.oneLine(
            friendName(f),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: Color(0xFF6B5638)),
          ),
          const SizedBox(height: 4),
          Opacity(
            opacity: met ? 1 : 0.55,
            child: ArtImage(
              Art.friend(Friends.byId(f), outfit: set.art),
              size: 84,
            ),
          ),
          SizedBox(
            height: 18,
            child: Text(
              met ? '' : '아직 못 만났어요',
              style: const TextStyle(fontSize: 12, color: Colors.black45),
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: framedButton(
                FilledButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                owned ? 'button_white' : 'button_green',
              ),
              onPressed: owned ? null : () {},
              child: FitLine.oneLine(
                owned ? '가지고 있어요' : '[[diamond]] 120',
                style: TextStyle(
                  fontSize: 15,
                  color: owned ? _ink : Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 상점 바로가기 탭 (진짜 _ShopTabs 와 같은 모양) + 옷 탭
class _MockTabs extends StatelessWidget {
  const _MockTabs();
  static const tabs = [
    ('추천', 'sparkle', 'button_gold'),
    ('시장', 'shop', 'button_green'),
    ('다이아', 'diamond', 'button_purple'),
    ('옷', 'outfit', 'button_red'),
    ('아이템', 'coinbag', 'button_white'),
  ];
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Row(
      children: [
        for (var i = 0; i < tabs.length; i++) ...[
          if (i > 0) const SizedBox(width: 5),
          Expanded(
            flex: 1,
            child: SizedBox(
              height: 44,
              child: FilledButton(
                style: framedButton(
                  FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    minimumSize: Size.zero,
                    foregroundColor: tabs[i].$3 == 'button_white'
                        ? Palette.text
                        : Colors.white,
                  ),
                  tabs[i].$3,
                ),
                onPressed: () {},
                child: LayoutBuilder(
                  builder: (context, cs) => FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (cs.maxWidth >= 84) ...[
                          ArtImage(Art.icon(tabs[i].$2), size: 20),
                          const SizedBox(width: 3),
                        ],
                        Text(
                          tabs[i].$1,
                          maxLines: 1,
                          style: const TextStyle(fontSize: 15),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}
