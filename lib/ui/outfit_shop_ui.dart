// 옷 가게 (D-273): 상점 안 세트 카드 줄 + 세트 창 (친구별 한 벌 · 세트 전부).
import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/format.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import '../services/audio_service.dart';
import 'sheets.dart';
import 'theme.dart';
import 'widgets/deal_ui.dart';
import 'widgets/fit_line.dart';
import 'widgets/frame_box.dart';
import 'widgets/icon_text.dart';
import 'widgets/reward_popup.dart';
import 'widgets/wear_pop.dart';

const _ink = Color(0xFF5A3A22);
const _line = Color(0xFFE2D3B5);
const _seasonBlue = Color(0xFF4E8FC4);

bool _canWear(String outfit, String friendId) =>
    Art.outfitArt(Friends.byId(friendId), outfit).available;

/// 옷 가게에 거는 세트: 지금 파는 계절 의상(맨 앞) + 상시 세트. 입을 친구가 둘 이상인 것만.
List<OutfitDef> outfitShopSets(GameState game) => [
  for (final o in Outfits.all)
    if (!o.limited &&
        o.months != null &&
        o.onSaleIn(Season.month) &&
        game.outfitSetFriends(o.id, (f) => _canWear(o.id, f)).length >= 2)
      o,
  for (final id in Outfits.shopSets)
    if (Outfits.byId(id) case final o?)
      if (game.outfitSetFriends(o.id, (f) => _canWear(o.id, f)).length >= 2) o,
];

/// 상점 안 '옷 가게' 줄: 세트 카드를 옆으로 넘긴다.
class OutfitShopRow extends StatelessWidget {
  const OutfitShopRow({super.key, required this.game});
  final GameState game;

  @override
  Widget build(BuildContext context) {
    final sets = outfitShopSets(game);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          // 언어마다 글자 높이가 달라 조금 여유를 둔다 (일본어가 1px 넘쳤다)
          height: 200 + (MediaQuery.textScalerOf(context).scale(60) - 60),
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              // 카드는 제 높이대로 (줄 높이에 맞춰 늘이면 버튼 위가 비었다)
              for (final o in sets)
                Align(
                  alignment: Alignment.topCenter,
                  child: _SetCard(
                    game: game,
                    outfit: o,
                    onTap: () => showOutfitSetSheet(context, game, o),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        IconText(
          tr('shop.outfitShopNote'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: Colors.black54),
        ),
      ],
    );
  }
}

/// 친구 여럿이 겹쳐 선 세트 그림 (앞 세 친구).
class _Group extends StatelessWidget {
  const _Group(this.outfit, this.friends, {required this.size});
  final String outfit;
  final List<String> friends;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fs = friends.take(3).toList();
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
                Art.friend(Friends.byId(fs[i]), outfit: outfit),
                size: size,
              ),
            ),
        ],
      ),
    );
  }
}

/// 딱지 (왼쪽) — 남는 폭은 오른쪽 인원 수와 사이로 (반반 나누면 딱지 글자가 잘렸다).
Widget _pill(String text, Color color) => Align(
  alignment: Alignment.centerLeft,
  child: Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(8),
    ),
    child: FitLine.oneLine(
      text,
      style: const TextStyle(fontSize: 12, color: Colors.white, height: 1.2),
    ),
  ),
);

class _SetCard extends StatelessWidget {
  const _SetCard({
    required this.game,
    required this.outfit,
    required this.onTap,
  });
  final GameState game;
  final OutfitDef outfit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final seasonal = outfit.months != null;
    bool can(String f) => _canWear(outfit.id, f);
    final friends = game.outfitSetFriends(outfit.id, can);
    final missing = game.outfitSetMissing(outfit.id, can);
    final price = game.outfitSetGems(outfit.id, can);
    final label = missing.isEmpty
        ? tr('shop.setDone')
        : missing.length == 1
        ? '[[diamond]] ${outfit.gems}'
        : tr('shop.setBuy', {'price': '[[diamond]] ${fmtInt(price)}'});
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 148,
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: seasonal ? const Color(0xFFEAF3FA) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _line, width: 1.5),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Flexible(
                  child: _pill(
                    tr(seasonal ? 'shop.setSeason' : 'shop.setAlways'),
                    seasonal ? _seasonBlue : Palette.accent,
                  ),
                ),
                const SizedBox(width: 4),
                IconText(
                  '[[friends]] ${friends.length}',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Center(child: _Group(outfit.id, friends, size: 58)),
            const SizedBox(height: 4),
            FitLine.oneLine(
              tr(outfit.key),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, color: _ink),
            ),
            FitLine.oneLine(
              seasonal
                  ? tr('shop.setMonths', {
                      'from': outfit.months!.first,
                      'to': outfit.months!.last,
                    })
                  : tr('shop.setAnytime'),
              textAlign: TextAlign.center,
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
                    foregroundColor: missing.isEmpty ? _ink : Colors.white,
                  ),
                  missing.isEmpty ? 'button_white' : 'button_green',
                ),
                onPressed: onTap,
                child: FitLine.oneLine(
                  label,
                  style: const TextStyle(fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 세트 창: 위에 '세트 전부' (할인 딱지), 아래 친구별 카드 (한 벌씩).
Future<void> showOutfitSetSheet(
  BuildContext context,
  GameState game,
  OutfitDef outfit,
) {
  bool can(String f) => _canWear(outfit.id, f);
  return showGameSheet(context, game, () {
    final friends = game.outfitSetFriends(outfit.id, can);
    final missing = game.outfitSetMissing(outfit.id, can);
    final price = game.outfitSetGems(outfit.id, can);
    final off = ((1 - Outfits.setDiscountOf(outfit)) * 100).round();
    final hasUnmet = friends.any((f) => !game.friends.contains(f));
    return SheetFrame(
      title: tr('shop.outfitSetTitle', {'name': tr(outfit.key)}),
      icon: 'outfit',
      wallet: ['[[diamond]]${fmt(game.gems.toDouble())}'],
      // 세트 전부: 둘 이상 남았을 때만 (다 모았으면 '다 모았어요')
      pinned: missing.length == 1
          ? null
          : Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 6),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: Builder(
                      builder: (ctx) => FilledButton(
                        style: framedButton(
                          FilledButton.styleFrom(
                            minimumSize: const Size(0, 50),
                            foregroundColor: missing.isEmpty
                                ? _ink
                                : Colors.white,
                          ),
                          missing.isEmpty ? 'button_white' : 'button_gold',
                        ),
                        onPressed: missing.isEmpty || game.gems < price
                            ? null
                            : () => _buySet(ctx, game, outfit),
                        child: FitLine.oneLine(
                          missing.isEmpty
                              ? tr('shop.setDone')
                              : tr('shop.setAll', {
                                  'price': '[[diamond]] ${fmtInt(price)}',
                                }),
                          style: const TextStyle(fontSize: 17),
                        ),
                      ),
                    ),
                  ),
                  if (missing.isNotEmpty)
                    Positioned(
                      right: -2,
                      top: -20,
                      child: SaleStamp(off, size: 52),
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
              return Column(
                children: [
                  for (var i = 0; i < friends.length; i += per) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final f in friends.skip(i).take(per))
                          Expanded(
                            child: _FriendCard(
                              game: game,
                              outfit: outfit,
                              friendId: f,
                            ),
                          ),
                        for (
                          var k = friends.skip(i).take(per).length;
                          k < per;
                          k++
                        )
                          const Spacer(),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              );
            },
          ),
          if (hasUnmet)
            IconText(
              tr('shop.notMetNote'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Colors.black54),
            ),
        ],
      ),
    );
  });
}

Future<void> _buySet(
  BuildContext context,
  GameState game,
  OutfitDef outfit,
) async {
  bool can(String f) => _canWear(outfit.id, f);
  final missing = game.outfitSetMissing(outfit.id, can);
  final price = game.outfitSetGems(outfit.id, can);
  final title = tr('shop.outfitSetTitle', {'name': tr(outfit.key)});
  if (!await confirmPurchase(
    context,
    art: Art.friend(Friends.byId(missing.first), outfit: outfit.id),
    title: title,
    price: '[[diamond]] ${fmtInt(price)}',
  )) {
    return;
  }
  if (game.buyOutfitSet(outfit.id, can) != StyleResult.ok) return;
  if (!context.mounted) return;
  // 새 옷 입은 친구들을 하나씩 보여 주고, 만난 친구가 있으면 바로 입힐지 묻는다
  final met = missing.where(game.friends.contains).toList();
  final wear = await RewardPopup.showGoods(
    context,
    goods: [
      for (final f in missing)
        Goods(Art.friend(Friends.byId(f), outfit: outfit.id), friendName(f)),
    ],
    sub: met.isEmpty
        ? tr('shop.outfitSaved')
        : tr('shop.outfitBought', {'n': met.length}),
    action: met.isEmpty ? null : tr('shop.wearAll'),
  );
  if (wear && game.wearOutfitAll(outfit.id, met) > 0) sfx(Sfx.place);
}

class _FriendCard extends StatelessWidget {
  const _FriendCard({
    required this.game,
    required this.outfit,
    required this.friendId,
  });
  final GameState game;
  final OutfitDef outfit;
  final String friendId;

  @override
  Widget build(BuildContext context) {
    final owned = game.ownsOutfit(friendId, outfit.id);
    final met = game.friends.contains(friendId);
    final wearing = game.outfitOf(friendId) == outfit.id;
    final art = Art.friend(Friends.byId(friendId), outfit: outfit.id);
    final String label;
    VoidCallback? onTap;
    var white = owned;
    if (!owned) {
      label = '[[diamond]] ${outfit.gems}';
      if (game.gems >= outfit.gems) onTap = () => _buyOne(context, art);
    } else if (!met) {
      label = tr('shop.ownedOutfit');
    } else if (wearing) {
      label = tr('outfit.using');
    } else {
      // 산 옷: 여기서 바로 입힌다 (무료)
      label = tr('outfit.wear');
      white = false;
      onTap = () {
        game.wearOwnedOutfit(friendId, outfit.id);
        sfx(Sfx.place);
      };
    }
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
      decoration: BoxDecoration(
        color: wearing ? const Color(0xFFE6F2DC) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: wearing ? Palette.accent : _line,
          width: wearing ? 2.5 : 1.5,
        ),
      ),
      child: Column(
        children: [
          FitLine.oneLine(
            friendName(friendId),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: Color(0xFF6B5638)),
          ),
          const SizedBox(height: 4),
          WearPop(
            on: wearing,
            child: Opacity(
              opacity: met ? 1 : 0.55,
              child: ArtImage(art, size: 84),
            ),
          ),
          SizedBox(
            height: 18,
            child: met
                ? null
                : FitLine.oneLine(
                    tr('shop.notMet'),
                    textAlign: TextAlign.center,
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
                  foregroundColor: white ? _ink : Colors.white,
                ),
                white ? 'button_white' : 'button_green',
              ),
              onPressed: onTap,
              child: FitLine.oneLine(
                label,
                style: const TextStyle(fontSize: 15),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _buyOne(BuildContext context, ArtRef art) async {
    final name = friendName(friendId);
    if (!await confirmPurchase(
      context,
      art: art,
      title: '$name · ${tr(outfit.key)}',
      price: '[[diamond]] ${outfit.gems}',
    )) {
      return;
    }
    if (game.buyOutfit(friendId, outfit.id) != StyleResult.ok) return;
    if (!context.mounted) return;
    final met = game.friends.contains(friendId);
    final wear = await RewardPopup.showGoods(
      context,
      goods: [Goods(art, name)],
      sub: met
          ? tr('shop.outfitOneAsk', {'name': name})
          : tr('shop.outfitSaved'),
      action: met ? tr('shop.wearOne') : null,
    );
    if (wear) {
      game.wearOwnedOutfit(friendId, outfit.id);
      sfx(Sfx.place);
    }
  }
}
