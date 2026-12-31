// 모두의 꽃과 엔딩 (D-436 · D-437): 물 주기 → 추억 사진 → 활짝 → 엔딩 장면 → 만든 사람들 → 발자취.
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'widgets/pop_dialog.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/finale.dart';
import '../game/format.dart';
import '../game/game_state.dart';
import '../game/photo_cards.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import '../services/audio_service.dart';
import 'cards_ui.dart' show PhotoCardView;
import 'story_talk.dart';
import 'widgets/fit_line.dart';
import 'widgets/prose_text.dart';
import 'widgets/rich_dialog.dart';

const _ink = Color(0xFF4A2F1B);
const _soft = Color(0xFF7A5A33);
const _barrier = Color(0xAA1E1A14);

String _pic(String name) => 'assets/art/story/$name.webp';

Widget _photo(String path, {Alignment at = Alignment.center, int? cache}) =>
    Image.asset(
      path,
      fit: BoxFit.cover,
      alignment: at,
      cacheWidth: cache,
      filterQuality: FilterQuality.medium,
    );

/// 모두의 꽃 창. 물을 주면 true.
Future<bool> showBloom(BuildContext context, GameState game) async {
  sfx(Sfx.open);
  return await popDialog<bool>(
        context: context,
        barrierColor: _barrier,
        builder: (_) => BloomDialog(game: game),
      ) ??
      false;
}

/// 물을 준 순간: 그 정원의 친구가 찾아와 추억 사진이 한 장 붙는다.
Future<void> showPour(BuildContext context, int n) => popDialog<void>(
  context: context,
  barrierDismissible: false,
  barrierColor: _barrier,
  builder: (_) => PourDialog(n: n),
);

/// 꽃이 피려고 한다: 엔딩을 보러 가면 true.
Future<bool> showBloomReady(BuildContext context) async =>
    await popDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: _barrier,
      builder: (_) => const BloomReadyDialog(),
    ) ??
    false;

/// 엔딩: 이야기 장면 둘 → 만든 사람들 → 발자취와 엔딩 카드.
Future<void> showEnding(BuildContext context, GameState game) async {
  await AudioService.instance.duringStory(() async {
    for (final k in GameState.bloomScenes) {
      if (!context.mounted) return;
      await showTalkScene(context, TalkScene.byKey(k)!);
    }
    if (!context.mounted) return;
    await Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 700),
        reverseTransitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, _, _) => const CreditsScreen(),
        transitionsBuilder: (_, a, _, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
  });
  if (!context.mounted) return;
  game.finishEnding();
  sfx(Sfx.levelup);
  final again = await popDialog<bool>(
    context: context,
    barrierDismissible: false,
    barrierColor: _barrier,
    builder: (_) => FinaleDialog(game: game),
  );
  if (again == true && context.mounted) await showEnding(context, game);
}

/// 모은 추억 사진 열두 칸.
class BloomAlbum extends StatelessWidget {
  const BloomAlbum({super.key, required this.n, this.now = false});
  final int n;

  /// 마지막 사진을 방금 붙였다.
  final bool now;

  Widget _cell(int i) {
    final on = i < n, last = now && i == n - 1;
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 2.5),
        padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(
          color: on ? Colors.white : const Color(0xFFF3E8CC),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: last
                ? const Color(0xFFF0A92B)
                : on
                ? const Color(0xFFE2CFA2)
                : const Color(0xFFE6D7B2),
            width: last ? 2.5 : 1.5,
          ),
        ),
        child: AspectRatio(
          aspectRatio: 1.12,
          child: on
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(last ? 4 : 5),
                  child: _photo(_pic(Bloom.guests[i].$2), cache: 160),
                )
              : Center(
                  child: Text(
                    '${i + 1}',
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1,
                      color: Color(0xFFA98F5C),
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var r = 0; r < 2; r++)
        Padding(
          padding: EdgeInsets.only(top: r == 0 ? 0 : 6),
          child: Row(children: [for (var i = 0; i < 6; i++) _cell(r * 6 + i)]),
        ),
    ],
  );
}

class PourDialog extends StatefulWidget {
  const PourDialog({super.key, required this.n});
  final int n;
  @override
  State<PourDialog> createState() => _PourDialogState();
}

class _PourDialogState extends State<PourDialog> {
  @override
  void initState() {
    super.initState();
    sfx(Sfx.splash);
    haptic(Haptic.big);
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.n;
    final (who, art) = Bloom.guests[n - 1];
    return RichDialog(
      bandRatio: MediaQuery.sizeOf(context).height < 700 ? 1.7 : 1.32,
      fadeFrom: 0.92,
      closable: false,
      band: _photo(_pic(art)),
      title: tr('bloom.water', {'name': friendName(who)}),
      titleSize: 26,
      body: [
        const SizedBox(height: 4),
        ProseText(
          tr('bloom.say.$n'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, height: 1.4, color: _ink),
        ),
        const SizedBox(height: 14),
        BloomAlbum(n: n, now: true),
        const SizedBox(height: 14),
      ],
      cta: tr('bloom.thanks'),
      onCta: () => Navigator.pop(context),
    );
  }
}

class BloomDialog extends StatelessWidget {
  const BloomDialog({super.key, required this.game});
  final GameState game;
  @override
  Widget build(BuildContext context) {
    final n = game.bloom;
    final cost = Bloom.price.toDouble(), can = game.canWater;
    return RichDialog(
      bandRatio: MediaQuery.sizeOf(context).height < 700 ? 2.1 : 1.5,
      fadeFrom: 0.9,
      band: _photo(_pic('ch1')),
      title: tr('bloom.title'),
      titleSize: 26,
      subtitle: tr('bloom.sub'),
      body: [
        const SizedBox(height: 10),
        BloomAlbum(n: n),
        const SizedBox(height: 10),
        // FitLine 은 높이를 미리 잴 수 없어 두 칸의 높이를 정해 둔다
        SizedBox(
          height: 20 + MediaQuery.textScalerOf(context).scale(48),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _Gift(
                  card: Bloom.goldCard,
                  done: n >= Bloom.cardAt,
                  title: tr('bloom.gift1'),
                  sub: tr('bloom.gift1Sub'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Gift(
                  card: Bloom.endCard,
                  done: false,
                  title: tr('bloom.gift2'),
                  sub: tr('bloom.gift2Sub'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
      ],
      cta: tr('bloom.go'),
      ctaSub: can
          ? '[[star]] ${fmt(cost)}'
          : '[[star]] ${fmt(game.stars.toDouble())}/${fmt(cost)}',
      onCta: can ? () => Navigator.pop(context, true) : null,
      later: tr('renew.startLater'),
    );
  }
}

class _Gift extends StatelessWidget {
  const _Gift({
    required this.card,
    required this.done,
    required this.title,
    required this.sub,
  });
  final PhotoCard card;
  final bool done;
  final String title, sub;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(7, 6, 7, 6),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF6D8),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFE9C25A), width: 2),
    ),
    child: Row(
      children: [
        PhotoCardView(card: card, width: 46),
        const SizedBox(width: 7),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FitLine.oneLine(
                done ? '[[check]] $title' : title,
                style: const TextStyle(fontSize: 14, height: 1.15, color: _ink),
              ),
              const SizedBox(height: 2),
              FitLine(
                sub,
                maxLines: 2,
                style: const TextStyle(fontSize: 12, height: 1.2, color: _soft),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// 열두 번째 물을 준 순간 (엔딩 그림은 아직 보여 주지 않는다).
class BloomReadyDialog extends StatelessWidget {
  const BloomReadyDialog({super.key});
  @override
  Widget build(BuildContext context) => RichDialog(
    bandRatio: MediaQuery.sizeOf(context).height < 700 ? 1.4 : 1.0,
    fadeFrom: 0.9,
    party: true,
    closable: false,
    band: LayoutBuilder(
      builder: (_, c) {
        final w = c.maxWidth, h = c.maxHeight, z = w < h ? w : h;
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned.fill(
              child: _photo('assets/art/frames/renew_party_bg.webp'),
            ),
            SizedBox(
              width: z * .88,
              height: z * .88,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Color(0xF2FFF7C9),
                      Color(0x80FFF3B0),
                      Color(0x00FFF3A8),
                    ],
                    stops: [0, .5, 1],
                  ),
                ),
              ),
            ),
            Image.asset(
              'assets/art/frames/renew_done.webp',
              width: z * .76,
              filterQuality: FilterQuality.medium,
            ),
          ],
        );
      },
    ),
    title: tr('bloom.ready'),
    titleSize: 28,
    subtitle: tr('bloom.readySub'),
    body: const [SizedBox(height: 14)],
    cta: tr('bloom.ending'),
    onCta: () => Navigator.pop(context, true),
    later: tr('bloom.later'),
  );
}

/// 만든 사람들: 봄 정원 위로 친구들을 처음 만난 날의 사진이 올라간다. 25초쯤, 건너뛸 수 있다.
class CreditsScreen extends StatefulWidget {
  const CreditsScreen({super.key, this.at});

  /// 시험 · 사진용: 이 자리(0 ~ 1)에 멈춘다.
  final double? at;

  static const Duration length = Duration(seconds: 25);

  /// 정원마다 만난 친구들.
  static List<String> friendsOf(AreaDef a) => [
    for (final f in Friends.all)
      if (f.id == 'bori'
          ? a.id == 'yard'
          : a.decor.any((d) => d.bringsFriend == f.id))
        f.id,
  ];

  @override
  State<CreditsScreen> createState() => _CreditsScreenState();
}

class _CreditsScreenState extends State<CreditsScreen>
    with SingleTickerProviderStateMixin {
  final _scroll = ScrollController();
  late final Ticker _tick;
  Duration _last = Duration.zero;
  bool _touch = false, _gone = false;
  double _rest = 0;

  @override
  void initState() {
    super.initState();
    _tick = createTicker(_step);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _tick.start();
    });
  }

  void _step(Duration t) {
    final dt = (t - _last).inMicroseconds / 1e6;
    _last = t;
    if (_touch || !_scroll.hasClients) return;
    final end = _scroll.position.maxScrollExtent;
    // 그림이 다 뜨면 길이가 늘어나므로 매번 그 자리로
    if (widget.at case final at?) return _scroll.jumpTo(end * at);
    if (_scroll.offset >= end) {
      // 마지막 이름을 잠깐 보고 스스로 넘어간다
      if ((_rest += dt) > 3) _leave();
      return;
    }
    if (t < const Duration(milliseconds: 1200)) return;
    final v = end / CreditsScreen.length.inSeconds;
    _scroll.jumpTo((_scroll.offset + v * dt).clamp(0.0, end));
  }

  void _leave() {
    if (_gone) return;
    _gone = true;
    Navigator.pop(context);
  }

  @override
  void dispose() {
    _tick.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Widget _frame(int i, double w) {
    final a = Garden.areas[i];
    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Transform.rotate(
        angle: i.isEven ? -.028 : .028,
        child: Container(
          width: w,
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFDF6),
            borderRadius: BorderRadius.circular(10),
            boxShadow: const [
              BoxShadow(
                color: Color(0x4D4A2F1B),
                blurRadius: 16,
                offset: Offset(0, 7),
              ),
            ],
          ),
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: AspectRatio(
                  aspectRatio: 1.5,
                  child: _photo(_pic(Bloom.guests[i].$2)),
                ),
              ),
              const SizedBox(height: 11),
              FitLine.oneLine(
                CreditsScreen.friendsOf(a).map(friendName).join(' · '),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 21, height: 1.1, color: _ink),
              ),
              const SizedBox(height: 4),
              FitLine.oneLine(
                areaName(a),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, height: 1.1, color: _soft),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _paper(double w, List<Widget> children, {double pad = 18}) =>
      Container(
        width: w,
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: pad),
        decoration: BoxDecoration(
          color: const Color(0xF2FFFDF6),
          borderRadius: BorderRadius.circular(24),
          boxShadow: const [
            BoxShadow(
              color: Color(0x334A2F1B),
              blurRadius: 14,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Column(children: children),
      );

  Widget _line(String s, double size, Color c) => FitLine.oneLine(
    s,
    textAlign: TextAlign.center,
    style: TextStyle(fontSize: size, height: 1.15, color: c),
  );

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context),
        pad = MediaQuery.paddingOf(context);
    final w = size.width.clamp(0.0, 460.0);
    final logo = ArtRef('assets/art/title/logo_${L10n.instance.lang}.webp', '');
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (done, _) {
        if (!done) _leave();
      },
      child: Material(
        color: const Color(0xFFFFF6E2),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _photo('assets/art/title/bg_spring.webp'),
            const ColoredBox(color: Color(0x4DFFF3DC)),
            Listener(
              onPointerDown: (_) => _touch = true,
              onPointerUp: (_) => _touch = false,
              onPointerCancel: (_) => _touch = false,
              child: SingleChildScrollView(
                controller: _scroll,
                child: Column(
                  children: [
                    SizedBox(height: size.height * .13),
                    Image.asset(
                      logo.available
                          ? logo.path
                          : 'assets/art/title/logo_en.webp',
                      width: w * .78,
                      filterQuality: FilterQuality.medium,
                    ),
                    const SizedBox(height: 22),
                    _paper(w * .7, [
                      _line(tr('credits.friends'), 20, _ink),
                    ], pad: 10),
                    const SizedBox(height: 40),
                    for (var i = 0; i < Bloom.guests.length; i++)
                      _frame(i, w * .8),
                    const SizedBox(height: 60),
                    _paper(w * .86, [
                      _line(tr('credits.and'), 16, _soft),
                      const SizedBox(height: 6),
                      _line(tr('credits.you'), 32, _ink),
                      const SizedBox(height: 16),
                      Image.asset(
                        'assets/art/frames/loading_parade.webp',
                        width: w * .76,
                        filterQuality: FilterQuality.medium,
                      ),
                      const SizedBox(height: 14),
                      _line(tr('credits.thanks'), 17, _soft),
                    ], pad: 24),
                    const SizedBox(height: 34),
                    _paper(w * .86, [
                      _line(tr('credits.studio'), 22, _ink),
                      const SizedBox(height: 7),
                      _line('JY Choi', 14, _soft),
                    ]),
                    SizedBox(height: size.height * .3),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: IgnorePointer(
                child: Image.asset(
                  'assets/art/title/fg_spring.webp',
                  fit: BoxFit.fitWidth,
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ),
            Positioned(
              right: 12,
              top: 12 + pad.top,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  sfx(Sfx.tap);
                  _leave();
                },
                child: Container(
                  constraints: const BoxConstraints(minHeight: 40),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0x99402A18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    tr('credits.skip'),
                    style: const TextStyle(fontSize: 14, color: Colors.white),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 만든 사람들 다음: 엔딩 그림 · 발자취 · 엔딩 카드. 닫으면 정원으로 돌아간다.
class FinaleDialog extends StatelessWidget {
  const FinaleDialog({super.key, required this.game});
  final GameState game;

  @override
  Widget build(BuildContext context) {
    final steps = [
      (
        'calendar',
        tr('unit.day', {'n': game.stats[Stat.daysPlayed] ?? 1}),
        tr('finale.days'),
      ),
      (
        'renew',
        tr('finale.times', {'n': game.renewCount - 1}),
        tr('finale.renew'),
      ),
      (
        'friends',
        tr('finale.count', {'n': game.friends.length}),
        tr('finale.friends'),
      ),
    ];
    return RichDialog(
      bandRatio: MediaQuery.sizeOf(context).height < 700 ? 1.7 : 1.32,
      fadeFrom: 0.86,
      party: true,
      closable: false,
      band: _photo(_pic('ending'), at: const Alignment(0, .1)),
      title: tr('way.finTitle'),
      titleSize: 25,
      subtitle: tr('way.finSub'),
      body: [
        const SizedBox(height: 10),
        Row(
          children: [
            for (final (i, (icon, v, l)) in steps.indexed) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(4, 7, 4, 7),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFE8D3A0),
                      width: 2,
                    ),
                  ),
                  child: Column(
                    children: [
                      ArtImage(Art.icon(icon), size: 30),
                      const SizedBox(height: 2),
                      FitLine.oneLine(
                        v,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 18, color: _ink),
                      ),
                      FitLine.oneLine(
                        l,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 12.5, color: _soft),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF6D8),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE9C25A), width: 2),
          ),
          child: Row(
            children: [
              const PhotoCardView(card: Bloom.endCard, width: 84),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FitLine.oneLine(
                      tr('bloom.title'),
                      style: const TextStyle(fontSize: 19, color: _ink),
                    ),
                    const SizedBox(height: 4),
                    ProseText(
                      tr('finale.card'),
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.3,
                        color: _soft,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
      cta: tr('finale.back'),
      onCta: () => Navigator.pop(context, false),
      later: tr('story.replay'),
      onClose: () => Navigator.pop(context, true),
    );
  }
}
