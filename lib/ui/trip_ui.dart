import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'widgets/pop_dialog.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/format.dart';
import '../game/game_state.dart';
import '../game/photo_cards.dart';
import '../game/trips.dart';
import '../game/tuning.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import '../services/analytics_service.dart';
import '../services/audio_service.dart';
import 'cards_ui.dart';
import 'explain_ui.dart';
import 'reveal_ui.dart';
import 'sheets.dart';
import 'trip_book_ui.dart';
import 'widgets/why_tap.dart';
import 'widgets/fit_line.dart';
import 'widgets/frame_box.dart';
import 'widgets/icon_text.dart';
import 'widgets/prose_text.dart';
import 'widgets/round_frame.dart';

/// 친구 여행 (D-298): 자리 · 인기 여행지 · 엽서. 시안 B4fe…/m4.
const _ink = Color(0xFF5A3D1C);
const _soft = Color(0xFF8A5A1E);
const _line = Color(0xFFECD6AE);

/// 처음 한 번은 여행 설명이 저절로 뜬다 (D-395). 새 기능 소개로 이미 봤으면 뜨지 않는다.
Future<void> showTripSheet(BuildContext context, GameState game) {
  if (!game.tipsSeen.contains(Explain.trip.tip)) {
    game.markTip(Explain.trip.tip);
    Future.delayed(const Duration(milliseconds: 450), () {
      if (context.mounted) showExplain(context, Explain.trip);
    });
  }
  return _tripSheet(context, game);
}

Future<void> _tripSheet(BuildContext context, GameState game) =>
    showGameSheet(context, game, () {
      final dests = game.tripDests;
      final popular = [
        for (final a in dests)
          if (game.tripPopular(a.id)) a,
      ];
      final left = Trips.untilNextWeek(game.now);
      // 비어 있는 첫 여행 자리: 인기 여행지를 누르면 바로 그곳으로 보낸다
      final free = [
        for (var i = 0; i < game.tripSlots; i++) game.tripSlotsList[i],
      ].indexWhere((t) => t == null);
      return SheetFrame(
        title: tr('trip.title'),
        help: Explain.trip,
        icon: tripIcon,
        wallet: ['[[coin]]${fmt(game.coins)}'],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Head(tr('trip.traveling')),
            Row(
              children: [
                for (var i = 0; i < Trips.maxSlots; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _Slot(game: game, slot: i),
                  ),
                ],
              ],
            ),
            _Head(
              tr('trip.popular'),
              hint: tr('hint.popular'),
              right: tr('trip.weekLeft', {'d': max(1, left.inDays + 1)}),
            ),
            if (popular.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: IconText(
                  tr('trip.noPopular'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: _soft),
                ),
              )
            else
              Row(
                children: [
                  for (final (i, a) in popular.indexed) ...[
                    if (i > 0) const SizedBox(width: 7),
                    Expanded(
                      child: _PopularTile(
                        area: a,
                        wide: popular.length == 1,
                        onTap: free < 0
                            ? null
                            : () {
                                sfx(Sfx.tap);
                                showTripSend(context, game, free, to: a.id);
                              },
                      ),
                    ),
                  ],
                ],
              ),
            const SizedBox(height: 10),
            TripBookButton(game: game),
            _Head(
              tr('trip.postcards', {'n': Trips.postcardsPerCard}),
              hint: tr('hint.postcards', {'n': Trips.postcardsPerCard}),
              icon: postcardIcon,
            ),
            // 여행 사진 카드는 한 주 [Tuning.tripCardsPerWeek]장까지 (D-306). 제목 옆에 두면 긴 언어에서 두 줄이 돼 따로 한 줄
            if (Tuning.tripCardsPerWeek > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 0, 2, 7),
                child: IconText(
                  game.tripCardsThisWeek >= Tuning.tripCardsPerWeek
                      ? tr('trip.nextCard', {'d': max(1, left.inDays + 1)})
                      : tr('trip.cardWeek', {
                          'n': game.tripCardsThisWeek,
                          'm': Tuning.tripCardsPerWeek,
                        }),
                  style: const TextStyle(fontSize: 13, color: _soft),
                ),
              ),
            for (final a in dests) _PostcardRow(game: game, area: a),
            const SizedBox(height: 8),
            IconText(
              tr('trip.gemsToday', {
                'n': Trips.gemGiftsPerDay - game.tripGemsLeftToday,
                'm': Trips.gemGiftsPerDay,
              }),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: _soft),
            ),
          ],
        ),
      );
    });

/// 여행 아이콘 (발주 중: 들어오기 전엔 출석 도장 · 앨범).
String get tripIcon => Art.icon('trip').available ? 'trip' : 'stamp';
String get postcardIcon =>
    Art.icon('postcard').available ? 'postcard' : 'album';
String get tripBookIcon =>
    Art.icon('trip_book').available ? 'trip_book' : 'stamp';

ArtRef tripFriendArt(String friend, String look, {String pose = 'happy'}) {
  final def = Friends.all.where((f) => f.id == friend).firstOrNull;
  if (def == null) return const ArtRef('', '');
  final p =
      'assets/art/friends/$friend${look.isEmpty ? '' : '_$look'}_$pose.webp';
  if (Art.has(p)) return ArtRef(p, def.emoji);
  return Art.friend(def, happy: true, outfit: look.isEmpty ? null : look);
}

Widget _maybeHint(String? hint, Widget child) =>
    hint == null ? child : HintLabel(hint: hint, child: child);

class _Head extends StatelessWidget {
  const _Head(this.text, {this.right, this.icon, this.hint});
  final String text;

  /// 물음표를 누르면 뜨는 설명.
  final String? hint;
  final String? right;
  final String? icon;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 12, 2, 7),
    child: Row(
      children: [
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: _maybeHint(
              hint,
              IconText(
                icon == null ? text : '[[$icon]] $text',
                style: const TextStyle(fontSize: 16, color: _soft),
              ),
            ),
          ),
        ),
        if (right != null)
          Text(right!, style: const TextStyle(fontSize: 13, color: _soft)),
      ],
    ),
  );
}

Widget _areaBg(
  AreaDef a, {
  double radius = 12,
  double y = 0.4,
  bool big = false,
}) {
  final bg = Art.areaBackground(a);
  return ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: bg.available
        ? Image.asset(
            bg.path,
            fit: BoxFit.cover,
            alignment: Alignment(0, y),
            cacheWidth: big ? 900 : 320,
          )
        : const ColoredBox(color: Color(0xFFCFE8B0)),
  );
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, this.color);
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(9),
      border: Border.all(color: Colors.white, width: 2),
    ),
    child: Text(
      text,
      maxLines: 1,
      style: const TextStyle(fontSize: 12, color: Colors.white, height: 1.2),
    ),
  );
}

/// 추천 배지: 초록 동그라미 + 엄지척 (글자 없이, 친구 칸 · 여행지 칸 한 곳씩만, D-306).
class _RecTag extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Semantics(
    label: tr('trip.recommend'),
    child: Container(
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFF4FA83A),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [
          BoxShadow(color: Color(0x33000000), offset: Offset(0, 1)),
        ],
      ),
      child: ArtImage(Art.icon('thumb'), size: 19),
    ),
  );
}

/// 인기 여행지. 한 곳뿐인 주에는 [wide]: 줄을 다 채우는 넓은 카드 (D-401: 작은 그림 하나 옆이 비어 보였다).
class _PopularTile extends StatelessWidget {
  const _PopularTile({required this.area, this.wide = false, this.onTap});
  final AreaDef area;
  final bool wide;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    const shadow = [
      Shadow(color: Color(0xCC2E2414), blurRadius: 4),
      Shadow(color: Color(0x992E2414), offset: Offset(0, 1.5)),
    ];
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        height: wide ? 96 : 84,
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            RoundFrame(
              radius: 16,
              width: 2.5,
              line: const Color(0xFFF0A92A),
              child: _areaBg(area, radius: 0, y: wide ? -0.35 : 0.1, big: wide),
            ),
            if (wide)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Tag(tr('trip.giftDouble'), const Color(0xFFFF6A4D)),
                          const SizedBox(height: 4),
                          FitLine.oneLine(
                            areaName(area),
                            style: const TextStyle(
                              fontSize: 21,
                              color: Colors.white,
                              shadows: shadow,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (onTap != null) ArtImage(Art.icon('chevron'), size: 34),
                  ],
                ),
              )
            else ...[
              Positioned(
                left: 6,
                right: 6,
                bottom: 6,
                child: FitLine.oneLine(
                  areaName(area),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Colors.white,
                    shadows: shadow,
                  ),
                ),
              ),
              const Positioned(
                top: -8,
                right: -4,
                child: _Tag('×2', Color(0xFFFF6A4D)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Slot extends StatelessWidget {
  const _Slot({required this.game, required this.slot});
  final GameState game;
  final int slot;

  @override
  Widget build(BuildContext context) {
    const h = 150.0;
    if (slot >= game.tripSlots) {
      // 잠긴 자리: 몇 회차에 열리는지
      return Container(
        height: h,
        decoration: BoxDecoration(
          color: const Color(0xFFECE3D2),
          borderRadius: BorderRadius.circular(18),
        ),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ArtImage(Art.ui('lock', ''), size: 32),
            const SizedBox(height: 4),
            FitLine(
              tr('trip.slotLocked', {'n': slot + Trips.openRenewCount - 1}),
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(fontSize: 13, color: Color(0xFF9A8A70)),
            ),
          ],
        ),
      );
    }
    final t = game.tripSlotsList[slot];
    if (t == null) {
      return GestureDetector(
        onTap: () {
          sfx(Sfx.tap);
          showTripSend(context, game, slot);
        },
        child: Container(
          height: h,
          decoration: BoxDecoration(
            color: const Color(0xFFFFF6E2),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE0B56E), width: 2.5),
          ),
          alignment: Alignment.center,
          padding: const EdgeInsets.all(6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ArtImage(Art.icon('plus'), size: 40),
              const SizedBox(height: 4),
              FitLine(
                tr('trip.sendFriend'),
                textAlign: TextAlign.center,
                maxLines: 2,
                style: const TextStyle(fontSize: 14, color: Color(0xFFA06A22)),
              ),
            ],
          ),
        ),
      );
    }
    final area = Garden.byId(t.dest);
    final done = t.done(game.now);
    final p = t.progress(game.now);
    return GestureDetector(
      onTap: () {
        sfx(Sfx.tap);
        if (done) {
          final r = game.claimTrip(slot);
          if (r != null) showTripResult(context, game, r);
        } else {
          showTripRecall(context, game, slot);
        }
      },
      child: SizedBox(
        height: h,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: done ? const Color(0xFF6AB04C) : Colors.white,
                  width: 3,
                ),
              ),
              child: _areaBg(area, radius: 15),
            ),
            Positioned(
              top: 6,
              left: 4,
              right: 4,
              child: FitLine.oneLine(
                friendName(t.friend),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.white,
                  shadows: [Shadow(color: Color(0xAA000000), blurRadius: 3)],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: done ? 30 : 52,
              child: Center(
                child: ArtImage(
                  tripFriendArt(t.friend, t.look, pose: 'wave'),
                  size: done ? 86 : 70,
                ),
              ),
            ),
            if (!done)
              Positioned(
                left: 8,
                right: 8,
                bottom: 30,
                child: Container(
                  height: 20,
                  decoration: BoxDecoration(
                    color: const Color(0xEEFFFFFF),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE9C98A)),
                  ),
                  alignment: Alignment.center,
                  child: FitLine.oneLine(
                    tr('trip.recall'),
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFFA06A22),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: 6,
              right: 6,
              bottom: 6,
              child: Container(
                height: 20,
                decoration: BoxDecoration(
                  color: done
                      ? const Color(0xFF5AA52A)
                      : const Color(0x66000000),
                  borderRadius: BorderRadius.circular(10),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (!done)
                      FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: p,
                        child: const ColoredBox(color: Color(0xFFF0A92A)),
                      ),
                    Center(
                      child: FitLine.oneLine(
                        done
                            ? tr('trip.backReady')
                            : fmtDuration(t.end.difference(game.now)),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white,
                          height: 1.1,
                        ),
                      ),
                    ),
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

class _PostcardRow extends StatelessWidget {
  const _PostcardRow({required this.game, required this.area});
  final GameState game;
  final AreaDef area;
  @override
  Widget build(BuildContext context) {
    final n = game.postcards[area.id]?.length ?? 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(6, 5, 8, 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [BoxShadow(color: _line, offset: Offset(0, 2))],
      ),
      child: Row(
        children: [
          SizedBox(width: 54, height: 40, child: _areaBg(area, radius: 9)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FitLine.oneLine(
                  areaName(area),
                  style: const TextStyle(fontSize: 15, color: _ink),
                ),
                if (game.tripPopular(area.id))
                  FitLine(
                    tr('trip.popularWeek'),
                    maxLines: 2,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFFE0552F),
                    ),
                  ),
              ],
            ),
          ),
          for (var i = 0; i < Trips.postcardsPerCard; i++)
            Padding(
              padding: const EdgeInsets.only(left: 3),
              child: _PostcardSlot(filled: i < n),
            ),
        ],
      ),
    );
  }
}

class _PostcardSlot extends StatelessWidget {
  const _PostcardSlot({required this.filled});
  final bool filled;
  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: filled ? -0.07 : 0,
    child: Container(
      width: 24,
      height: 19,
      decoration: BoxDecoration(
        color: filled ? Colors.white : const Color(0xFFFFF8EA),
        borderRadius: BorderRadius.circular(3),
        border: Border.all(
          color: filled ? Colors.white : const Color(0xFFD9B77A),
          width: 1.5,
        ),
        boxShadow: filled
            ? const [BoxShadow(color: Color(0x55000000), blurRadius: 2)]
            : null,
      ),
      child: filled ? ArtImage(Art.icon(postcardIcon), size: 16) : null,
    ),
  );
}

// ---------------------------------------------------------------- 보내기

Future<void> showTripSend(
  BuildContext context,
  GameState game,
  int slot, {
  String? to,
}) {
  String? friend;
  String? dest = to;
  // 여행지를 직접 골랐는지: 아니면 친구를 바꿀 때 그 친구에게 맞는 곳으로 따라간다
  var picked = to != null;
  return showGameSheet(context, game, () {
    final fs = [
      for (final f in Friends.all)
        if (game.friends.contains(f.id)) f.id,
    ];
    final dests = game.tripDests;
    // 처음에는 추천 짝을 골라 둔다 (D-306). 여행지를 골라 들어왔으면 그곳에 맞는 친구
    final rec = game.tripRecommend(null, to);
    friend ??= rec?.friend ?? fs.where(game.tripFree).firstOrNull;
    dest ??= rec?.dest;
    dest ??=
        dests.where((a) => game.tripPopular(a.id)).firstOrNull?.id ??
        dests.lastOrNull?.id;
    return StatefulBuilder(
      builder: (context, setState) {
        final bestDest = friend == null
            ? null
            : game.tripRecommend(friend)?.dest;
        final capDone =
            Tuning.tripCardsPerWeek > 0 &&
            game.tripCardsThisWeek >= Tuning.tripCardsPerWeek;
        final canGo =
            friend != null &&
            dest != null &&
            game.canSendTrip(slot, friend!, dest!);
        return SheetFrame(
          title: tr('trip.sendTitle'),
          icon: tripIcon,
          wallet: ['[[coin]]${fmt(game.coins)}'],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Head(tr('trip.who'), hint: tr('hint.tripWho')),
              SizedBox(
                height: 78,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final f in fs)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: _FriendPick(
                          game: game,
                          friend: f,
                          selected: f == friend,
                          recommended: f == rec?.friend,
                          onTap: game.tripFree(f)
                              ? () => setState(() {
                                  friend = f;
                                  if (!picked) {
                                    dest = game.tripRecommend(f)?.dest ?? dest;
                                  }
                                })
                              : () => WhyTap.say(
                                  context,
                                  tr(
                                    game.tripAway(f)
                                        ? 'why.tripAway'
                                        : 'why.tripRest',
                                    {'name': friendName(f)},
                                  ),
                                ),
                        ),
                      ),
                  ],
                ),
              ),
              _Head(
                tr('trip.where'),
                // 이번 주 사진 카드를 받았으면 엽서 차례가 별로 바뀐다 (D-306)
                right: capDone
                    ? tr('trip.nextCard', {
                        'd': max(1, Trips.untilNextWeek(game.now).inDays + 1),
                      })
                    : null,
              ),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 9,
                crossAxisSpacing: 9,
                childAspectRatio: 1.45,
                children: [
                  for (final a in dests)
                    _DestPick(
                      game: game,
                      area: a,
                      friend: friend,
                      selected: a.id == dest,
                      recommended: a.id == bestDest,
                      onTap: () => setState(() {
                        dest = a.id;
                        picked = true;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              IconText(
                tr('trip.info', {
                  'd': fmtDuration(game.tripLength),
                  'r': (game.tripRestTime.inMinutes / 60)
                      .toStringAsFixed(1)
                      .replaceFirst('.0', ''),
                }),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: _soft),
              ),
              const SizedBox(height: 8),
              WhyTap(
                why: canGo
                    ? null
                    : friend == null || dest == null
                    ? _nobodyFree(game, fs)
                    : game.coins < game.tripCost
                    ? tr('why.coins', {'n': fmt(game.tripCost - game.coins)})
                    : tr('why.tripRest', {'name': friendName(friend!)}),
                child: FilledButton(
                  onPressed: canGo
                      ? () =>
                            confirmTripSend(context, game, slot, friend!, dest!)
                      : null,
                  child: IconText(
                    friend != null && game.coins < game.tripCost
                        ? tr('trip.noCoins', {
                            'n': fmt(game.tripCost - game.coins),
                          })
                        : tr('trip.go', {'cost': fmt(game.tripCost)}),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  });
}

/// 보낼 친구가 없을 때: 가장 먼저 다시 갈 수 있는 친구로 까닭을 알려 준다.
String _nobodyFree(GameState game, List<String> friends) {
  DateTime free(String f) =>
      game.tripEndOf(f)?.add(game.tripRestTime) ??
      game.tripRestUntil(f) ??
      game.now;
  if (friends.isEmpty || friends.any(game.tripFree)) return tr('why.tripPick');
  final next = friends.reduce((a, b) => free(b).isBefore(free(a)) ? b : a);
  return tr(game.tripAway(next) ? 'why.tripAway' : 'why.tripRest', {
    'name': friendName(next),
  });
}

Future<void> confirmTripSend(
  BuildContext context,
  GameState game,
  int slot,
  String friend,
  String dest,
) async {
  final rep = game.tripRepeat(friend, dest);
  final place = areaName(Garden.byId(dest));
  final back = game.now.add(game.tripLength);
  // 코인 · 시간이 드니 늘 한 번 묻는다 (사용자 요청). 이번 주에 또 가면 친구가 말로 알려 준다
  final ok = await popDialog<bool>(
    context: context,
    builder: (ctx) => GameDialog(
      bg: dest, // 고른 여행지 (전에는 어디를 골라도 바닷가)
      title: IconText(tr('trip.startTitle'), textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _TripScene(
            trip: (
              friend: friend,
              look: game.outfitOf(friend) ?? '',
              dest: dest,
            ),
            text: rep == TripRepeat.fresh
                ? null
                : tripLine(TripLines.again(friend, rep == TripRepeat.half), {
                    'place': place,
                  }),
          ),
          _giftPanel([
            _GiftRow(
              label: tr('trip.gifts'),
              reward: game.tripPreview(friend, dest),
              // 어디를 가든 끝까지 다녀오면 늘 받는 하트 (D-407)
              extra: ['[[heart]]+${Trips.hearts}'],
            ),
            if (game.tripPreview(friend, dest).postcards > 0)
              _InfoRow(
                label: tr('trip.postcard'),
                value: _postcardPlanText(game.tripPostcardPlan(friend, dest)),
                hint: game.tripPostcardPlan(friend, dest).gain > 0
                    ? tr('hint.memory')
                    : null,
              ),
            _InfoRow(
              label: tr('trip.costLabel'),
              value: '[[coin]]${fmt(game.tripCost)}',
            ),
            _InfoRow(
              label: tr('trip.backLabel'),
              value: tr('trip.backAt', {
                't': clockText(back),
                'd': fmtDuration(game.tripLength),
              }),
            ),
          ]),
        ],
      ),
      actionsAlignment: MainAxisAlignment.center,
      stackActions: true,
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: IconText(tr('trip.go', {'cost': fmt(game.tripCost)})),
        ),
        FilledButton(
          style: framedButton(
            FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 56),
              foregroundColor: const Color(0xFF5A4630),
            ),
            'button_white',
          ),
          onPressed: () => Navigator.pop(ctx, false),
          child: IconText(
            tr('trip.other'),
            style: const TextStyle(fontSize: 18),
          ),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  if (game.sendTrip(slot, friend, dest)) {
    sfx(Sfx.unlock);
    if (context.mounted) Navigator.of(context).pop();
  }
}

class _FriendPick extends StatelessWidget {
  const _FriendPick({
    required this.game,
    required this.friend,
    required this.selected,
    this.recommended = false,
    this.onTap,
  });
  final GameState game;
  final String friend;
  final bool selected;
  final bool recommended;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final away = game.tripAway(friend);
    final rest = game.tripRestUntil(friend);
    final dim = away || rest != null;
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 62,
        child: RoundFrame(
          radius: 15,
          line: selected ? const Color(0xFF6AB04C) : Colors.white,
          color: selected ? const Color(0xFFF1FBE6) : Colors.white,
          shadow: const [BoxShadow(color: _line, offset: Offset(0, 2))],
          child: Stack(
            children: [
              Align(
                alignment: Alignment.bottomCenter,
                child: Opacity(
                  opacity: dim ? 0.4 : 1,
                  child: ArtImage(
                    tripFriendArt(friend, game.outfitOf(friend) ?? ''),
                    size: 60,
                  ),
                ),
              ),
              if (recommended && !dim)
                Positioned(top: 3, right: 3, child: _RecTag()),
              // 양끝 둥근 캡슐 둘: 위에 남은 시간, 아래에 여행 중 / 쉬는 중 (D-306)
              if (dim)
                Positioned(
                  top: 3,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: _Pill(
                      _hmm(
                        (away ? game.tripEndOf(friend) : rest)?.difference(
                          game.now,
                        ),
                      ),
                      const Color(0xF2FFFAF0),
                      _ink,
                    ),
                  ),
                ),
              if (dim)
                Positioned(
                  left: 3,
                  right: 3,
                  bottom: 3,
                  child: Center(
                    child: _Pill(
                      away ? tr('trip.awayShort') : tr('trip.restShort'),
                      away ? const Color(0xE65A8FD8) : const Color(0xE68A6AD8),
                      Colors.white,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 양끝 둥근 작은 캡슐 (친구 칸 아래).
class _Pill extends StatelessWidget {
  const _Pill(this.text, this.bg, this.fg);
  final String text;
  final Color bg;
  final Color fg;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(99),
    ),
    child: FitLine.oneLine(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 10, height: 1.2, color: fg),
    ),
  );
}

/// 남은 시간 짧게 '2:05' (캡슐 안).
String _hmm(Duration? d) {
  if (d == null) return '';
  final m = max(0, (d.inSeconds / 60).ceil());
  return '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}';
}

/// 선물 하나만 작게 (여행지 칸 이름 옆). 엽서처럼 모두 '+' 를 붙인다: 없으면 여행 값으로 읽혔다 (D-404).
String _giftLabel(TripReward r) {
  if (r.postcards > 0) return '[[$postcardIcon]]+${r.postcards}';
  if (r.coins > 0) return '[[coin]]+${fmtShort(r.coins)}';
  if (r.gems > 0) return '[[diamond]]+${r.gems}';
  if (r.energy > 0) return '[[energy]]+${r.energy}';
  if (r.stars > 0) return '[[star]]+${r.stars}';
  return '[[xp]]+${r.xp}';
}

class _DestPick extends StatelessWidget {
  const _DestPick({
    required this.game,
    required this.area,
    required this.friend,
    required this.selected,
    required this.onTap,
    this.recommended = false,
  });
  final GameState game;
  final AreaDef area;
  final String? friend;
  final bool selected;
  final bool recommended;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final f = friend;
    // 이번 주에 또 가는 곳이어도 여기에는 처음 값으로 보인다 (친구가 확인 창에서 말해 준다)
    final kind = game.tripGiftKind(area.id);
    final shown = switch (kind) {
      TripGift.postcard => const TripReward(postcards: 1),
      _ => f == null ? const TripReward() : _fresh(game, f, area.id),
    };
    final first = f != null && game.tripFirst(f, area.id);
    final pop = game.tripPopular(area.id);
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? const Color(0xFF6AB04C) : Colors.white,
                width: 3,
              ),
            ),
            // 그림과 이름 줄을 한 장으로 합쳐 한 번에 자른다: 따로 자르면 곡선과 아래 끝에
            // 그림 색이 실선으로 비친다 (D-366)
            child: ClipRRect(
              borderRadius: BorderRadius.circular(13),
              clipBehavior: Clip.antiAliasWithSaveLayer,
              child: Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(bottom: -1, child: _areaBg(area, radius: 0)),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: -1,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(5, 3, 4, 4),
                      color: const Color(0xF2FFFAF0),
                      // 이름 + 들고 올 선물 한 줄 (위쪽은 딱지만, 320 폭에서 겹치지 않게)
                      child: Row(
                        children: [
                          Expanded(
                            child: FitLine(
                              areaName(area),
                              maxLines: 2,
                              style: const TextStyle(
                                fontSize: 13,
                                height: 1.1,
                                color: _ink,
                              ),
                            ),
                          ),
                          if (!shown.isEmpty) ...[
                            const SizedBox(width: 2),
                            IconText(
                              _giftLabel(shown),
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF8A4F08),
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
          ),
          Positioned(
            top: 6,
            left: 6,
            // 추천 배지 자리는 비워 두고, 긴 딱지('Liburan pertama')는 조금 줄인다
            right: recommended ? 36 : 6,
            child: Align(
              alignment: Alignment.topLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.topLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (pop)
                      _Tag(tr('trip.popularTag'), const Color(0xFFFF6A4D)),
                    if (pop && first) const SizedBox(height: 3),
                    if (first) _Tag(tr('trip.first'), const Color(0xFF8A6AD8)),
                  ],
                ),
              ),
            ),
          ),
          if (recommended) Positioned(top: 6, right: 6, child: _RecTag()),
          // 그곳 엽서를 몇 장 모았는지 (D-414)
          Positioned(
            right: 6,
            bottom: 32,
            child: Container(
              padding: const EdgeInsets.fromLTRB(5, 2, 7, 2),
              decoration: BoxDecoration(
                color: const Color(0xF2FFFAF0),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFD9B77A), width: 1.5),
              ),
              child: IconText(
                '[[$postcardIcon]] ${game.postcards[area.id]?.length ?? 0}/${Trips.postcardsPerCard}',
                style: const TextStyle(fontSize: 13, color: Color(0xFF6B4A1E)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 이번 주 횟수와 상관없는 처음 값 (확인 창에서만 줄어든 값을 보여 준다).
  static TripReward _fresh(GameState g, String f, String dest) {
    final r = g.tripPreview(f, dest);
    if (g.tripRepeat(f, dest) == TripRepeat.fresh) return r;
    final k = g.tripPopular(dest) ? 2.0 : 1.0;
    return switch (g.tripGiftKind(dest)) {
      TripGift.coins => TripReward(coins: g.tripCoinGift * k),
      TripGift.energy => TripReward(energy: (Trips.energyGift * k).round()),
      TripGift.gems => TripReward(gems: (Trips.gemGift * k).round()),
      _ => r,
    };
  }
}

// ---------------------------------------------------------------- 말풍선 · 결과

/// 여행지 그림 위에 친구 + 말풍선 (보내기 확인 · 지금 부르기).
/// 말풍선은 위에 넓게, 꼬리는 아래 오른쪽 친구 머리를 가리킨다. 줄은 문장마다 (ProseText).
class _TripScene extends StatelessWidget {
  const _TripScene({required this.trip, this.text});
  final ({String friend, String look, String dest}) trip;

  /// 없으면 말풍선 없이 친구 · 여행지만.
  final String? text;

  static const _bubbleLine = Color(0xFFE6CC98);
  @override
  Widget build(BuildContext context) {
    final area = Garden.byId(trip.dest);
    // 작은 화면(320×568 등)에서는 글 · 친구 · 틈을 줄여 말풍선이 네 줄이어도 아래 칸이 잘리지 않게 (D-303)
    final small = MediaQuery.sizeOf(context).height < 640;
    final double friendSize = small ? 56 : 80;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [BoxShadow(color: _line, offset: Offset(0, 3))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Stack(
          children: [
            Positioned.fill(child: _areaBg(area, radius: 0)),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (text case final text?) ...[
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: small ? 7 : 9,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: _bubbleLine, width: 1.5),
                      ),
                      child: ProseText(
                        text,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: small ? 14 : 15,
                          color: _ink,
                          height: 1.35,
                        ),
                      ),
                    ),
                    // 꼬리: 친구 머리 위 (친구 가운데에 맞춤)
                    Align(
                      alignment: Alignment.centerRight,
                      child: Padding(
                        padding: EdgeInsets.only(right: friendSize / 2 - 9),
                        child: Transform.translate(
                          offset: const Offset(0, -1.5),
                          child: const CustomPaint(
                            size: Size(18, 11),
                            painter: _TailPainter(_bubbleLine),
                          ),
                        ),
                      ),
                    ),
                  ],
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Flexible(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xE6FFFAF0),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: FitLine.oneLine(
                              areaName(area),
                              style: const TextStyle(fontSize: 12, color: _ink),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      ArtImage(
                        tripFriendArt(trip.friend, trip.look, pose: 'wave'),
                        size: friendSize,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 말풍선 꼬리 (흰 삼각형 + 두 옆선, 윗변은 말풍선 테두리를 덮는다).
class _TailPainter extends CustomPainter {
  const _TailPainter(this.line);
  final Color line;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final fill = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w * 0.62, h)
      ..close();
    canvas.drawPath(fill, Paint()..color = Colors.white);
    final edge = Path()
      ..moveTo(0, 0)
      ..lineTo(w * 0.62, h)
      ..lineTo(w, 0);
    canvas.drawPath(
      edge,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeJoin = StrokeJoin.round,
    );
    // 윗변: 말풍선 테두리 선을 흰색으로 덮어 이어 보이게
    canvas.drawRect(
      Rect.fromLTWH(1.2, 0, w - 2.4, 1.6),
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant _TailPainter old) => old.line != line;
}

/// 받는 것 한 줄: 왼쪽 이름표 + 오른쪽 칩.
class _GiftRow extends StatelessWidget {
  const _GiftRow({
    required this.label,
    required this.reward,
    this.extra = const [],
    this.dim = false,
  });
  final String label;
  final TripReward reward;
  final List<String> extra;
  final bool dim;
  @override
  Widget build(BuildContext context) => Opacity(
    opacity: dim ? 0.7 : 1,
    child: Row(
      children: [
        SizedBox(
          width: 74,
          child: FitLine(
            label,
            maxLines: 2,
            style: TextStyle(
              fontSize: 13,
              height: 1.15,
              color: dim ? _soft : const Color(0xFF5AA52A),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: _Chips(reward: reward, extra: extra, small: true),
        ),
      ],
    ),
  );
}

/// 선물 칸 안 글 한 줄 (비용 · 돌아오는 때).
class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value, this.hint});
  final String? hint;
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(
        width: 74,
        child: FitLine(
          label,
          maxLines: 2,
          style: const TextStyle(
            fontSize: 13,
            height: 1.15,
            color: Color(0xFF5AA52A),
          ),
        ),
      ),
      const SizedBox(width: 6),
      Expanded(
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: _maybeHint(
            hint,
            FitLine.oneLine(
              value,
              style: const TextStyle(fontSize: 14, color: _ink),
            ),
          ),
        ),
      ),
    ],
  );
}

/// 엽서 칸: '3/4 · 추억 +2' 또는 '사진 카드 완성 · 반짝'.
String _postcardPlanText(({int n, int gain, int? grade}) p) {
  if (p.grade case final g?) {
    return tr('trip.pcCard', {
      'g': tr('card.grade.${CardGrade.values[g].name}'),
    });
  }
  final m = Trips.postcardsPerCard;
  return p.gain > 0
      ? tr('trip.pcGain', {'n': p.n, 'm': m, 's': p.gain})
      : tr('trip.pcNow', {'n': p.n, 'm': m});
}

/// 시계 시각 ('오후 3:20', '3:20 PM', '15:20'). 오전 · 오후 글이 비어 있는 언어는 24시간.
String clockText(DateTime t) {
  final ap = tr(t.hour < 12 ? 'time.am' : 'time.pm');
  final h = ap.isEmpty ? t.hour : (t.hour % 12 == 0 ? 12 : t.hour % 12);
  return tr('time.clock', {
    'ap': ap,
    'h': h,
    'm': t.minute.toString().padLeft(2, '0'),
  });
}

/// 선물 칸 (연한 종이 바탕).
Widget _giftPanel(List<Widget> rows) => Container(
  margin: const EdgeInsets.only(top: 10),
  padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
  decoration: BoxDecoration(
    color: const Color(0xFFFFF3DA),
    borderRadius: BorderRadius.circular(14),
    border: Border.all(color: const Color(0xFFF0D9A0), width: 1.5),
  ),
  child: Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (i, r) in rows.indexed) ...[
        if (i > 0)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 7),
            child: Divider(height: 1, color: Color(0xFFF0D9A0)),
          ),
        r,
      ],
    ],
  ),
);

class _Chips extends StatelessWidget {
  const _Chips({
    required this.reward,
    this.extra = const [],
    this.small = false,
  });
  final TripReward reward;
  final List<String> extra;
  final bool small;
  @override
  Widget build(BuildContext context) {
    final r = reward;
    final items = [
      if (r.postcards > 0)
        // 작은 칩은 다른 선물처럼 그림 + 수 (독 · 튀 · 베 360 폭에서 두 줄이 되지 않게, D-407)
        small
            ? '[[$postcardIcon]]+${r.postcards}'
            : '[[$postcardIcon]]${tr('trip.postcard')} +${r.postcards}',
      if (r.coins > 0) '[[coin]]${fmt(r.coins)}',
      if (r.stars > 0) '[[star]]${r.stars}',
      if (r.xp > 0) '[[xp]]${r.xp}',
      if (r.energy > 0) '[[energy]]${r.energy}',
      if (r.gems > 0) '[[diamond]]${r.gems}',
      ...extra,
    ];
    return Wrap(
      alignment: small ? WrapAlignment.start : WrapAlignment.center,
      spacing: small ? 5 : 7,
      runSpacing: small ? 5 : 6,
      children: [
        for (final t in items)
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: small ? 8 : 10,
              vertical: small ? 3 : 4,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(13),
              boxShadow: const [BoxShadow(color: _line, offset: Offset(0, 2))],
            ),
            child: IconText(
              t,
              style: TextStyle(fontSize: small ? 15 : 16, color: _ink),
            ),
          ),
      ],
    );
  }
}

/// 지금 부르기 확인.
Future<void> showTripRecall(BuildContext context, GameState game, int slot) {
  final t = game.tripSlotsList[slot];
  if (t == null) return Future.value();
  return popDialog<void>(
    context: context,
    builder: (ctx) => GameDialog(
      bg: t.dest,
      title: IconText(tr('trip.recallTitle'), textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _TripScene(
            trip: (friend: t.friend, look: t.look, dest: t.dest),
            text: tripLine(TripLines.recall(t.friend), {
              'place': areaName(Garden.byId(t.dest)),
            }),
          ),
          SizedBox(height: MediaQuery.sizeOf(ctx).height < 640 ? 6 : 10),
          // 얼마나 다녀왔나
          Container(
            height: 24,
            decoration: BoxDecoration(
              color: const Color(0xFFEFE3CC),
              borderRadius: BorderRadius.circular(12),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: t.progress(game.now),
                  child: const ColoredBox(color: Color(0xFFF0A92A)),
                ),
                Center(
                  child: FitLine.oneLine(
                    tr('trip.recallDone', {
                      't': fmtDuration(game.now.difference(t.start)),
                    }),
                    style: const TextStyle(fontSize: 13, color: _ink),
                  ),
                ),
              ],
            ),
          ),
          _giftPanel([
            _GiftRow(
              label: tr('trip.recallNow'),
              reward: game.tripRewardNow(t),
            ),
            _GiftRow(
              label: tr('trip.recallFull'),
              reward: t.reward,
              extra: [
                if (t.first) '[[$tripBookIcon]]${tr('trip.bookPlus')}',
                '[[heart]]+${Trips.hearts}',
              ],
              dim: true,
            ),
          ]),
        ],
      ),
      actionsAlignment: MainAxisAlignment.center,
      stackActions: true,
      actions: [
        FilledButton(
          onPressed: () {
            Navigator.pop(ctx);
            final r = game.recallTrip(slot);
            if (r != null) showTripResult(context, game, r);
          },
          child: IconText(tr('trip.recall')),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: IconText(tr('trip.wait')),
        ),
      ],
    ),
  );
}

/// 엽서 모양 사진 (여행지 + 친구).
class TripPostcard extends StatelessWidget {
  const TripPostcard({super.key, required this.trip, this.stamp});
  final Trip trip;
  final String? stamp;
  @override
  Widget build(BuildContext context) {
    final area = Garden.byId(trip.dest);
    return Transform.rotate(
      angle: -0.05,
      child: Container(
        width: 250,
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(4),
          boxShadow: const [
            BoxShadow(
              color: Color(0x44000000),
              blurRadius: 10,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 150,
              child: Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.none,
                children: [
                  _areaBg(area, radius: 2),
                  Align(
                    alignment: const Alignment(0, 1.1),
                    child: ArtImage(
                      tripFriendArt(trip.friend, trip.look, pose: 'wave'),
                      size: 118,
                    ),
                  ),
                  // 첫 여행: 출석 도장 + 아래 글자 캡슐
                  if (stamp != null)
                    Positioned(
                      right: -22,
                      top: -24,
                      child: Transform.rotate(
                        angle: 0.18,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ArtImage(Art.icon('stamp'), size: 70),
                            Transform.translate(
                              offset: const Offset(0, -10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE2574C),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x44000000),
                                      blurRadius: 3,
                                      offset: Offset(0, 1),
                                    ),
                                  ],
                                ),
                                child: Text(
                                  stamp!,
                                  maxLines: 1,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: Colors.white,
                                    height: 1.15,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 5),
            FitLine.oneLine(
              '${friendName(trip.friend)} · ${areaName(area)}',
              style: const TextStyle(fontSize: 14, color: Color(0xFF7A5A3A)),
            ),
          ],
        ),
      ),
    );
  }
}

/// 여행 대사: 후보 키 중 문장이 있는 첫 것 (D-303).
/// 여행지 이름('Bukit Bintang', 'ひだまりの前庭')이 줄 끝에서 둘로 갈리지 않게 묶는다.
/// 일본어는 글자 사이를 묶고, 이름 앞에서는 줄을 바꿀 수 있게 (U+200B) 한다.
String tripPlace(String place) {
  if (place.length > 20) return place;
  if (L10n.instance.lang == 'ja')
    return '\u200b${place.split('').join('\u2060')}';
  return place.replaceAll(' ', '\u00a0');
}

String tripLine(List<String> keys, [Map<String, Object> args = const {}]) {
  final place = args['place'];
  if (place is String) args = {...args, 'place': tripPlace(place)};
  for (final k in keys) {
    if (L10n.instance.has(k)) return tr(k, args);
  }
  return tr(keys.last, args);
}

/// 돌아왔을 때 친구가 하는 말 (성격 × 여행지 × 옷 × 첫 여행 · 인기 여행지).
String tripDiary(TripResult r) => tripLine(
  TripLines.back(
    r.trip,
    first: r.firstRecorded,
    recalled: r.recalled,
    tale: r.newTale,
  ),
  {'place': areaName(Garden.byId(r.trip.dest))},
);

/// 다녀왔어요 (가방 열기) → 엽서 4장이면 사진 카드 뒤집기 (D-338, reveal_ui.dart).
Future<void> showTripResult(
  BuildContext context,
  GameState game,
  TripResult r,
) async {
  final c = r.card;
  final slot = game.tripMoreSlot;
  final more = await showTripReturn(
    context,
    r,
    c != null ? r.used : List.of(game.postcards[r.trip.dest] ?? const []),
    more: slot != null,
  );
  // 받자마자 이어서 보낸다 (D-405)
  if (more && slot != null && context.mounted) {
    return showTripSend(context, game, slot);
  }
  if (c is PhotoCard && context.mounted) {
    await showCardOpening(
      context,
      c,
      count: game.cards[c.key] ?? 1,
      owned: game.cards,
      used: r.used,
      dest: r.trip.dest,
      onAlbum: () => showCardAlbum(context, game),
    );
  }
}

/// 1.2.0 새 기능 큰 알림 (D-298). 배너 그림은 발주 전이라 여행지 + 친구로 대신 그린다.
const String tripBanner = 'assets/art/events/trip_banner.webp';

Future<void> showTripNotice(
  BuildContext context,
  GameState game, {
  VoidCallback? onGo,
}) {
  Analytics.instance.log('notice_view', {'id': 'new:trip'});
  // 소개와 설명이 같은 창이라 여행 창을 열 때 또 뜨지 않는다 (D-395)
  game.markTip(Explain.trip.tip);
  return showExplain(
    context,
    Explain.trip,
    tag: tr('trip.noticeTag'),
    cta: tr('trip.noticeGo'),
    go: onGo,
  );
}
