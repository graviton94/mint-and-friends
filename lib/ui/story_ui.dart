import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/event_pass.dart';
import '../game/game_state.dart';
import '../i18n/names.dart';
import '../i18n/l10n.dart';
import '../services/audio_service.dart';
import 'sheets.dart';
import 'story_talk.dart';
import 'widgets/frame_box.dart';
import 'widgets/reward_popup.dart';
import 'widgets/fit_line.dart';
import 'widgets/icon_text.dart';
import 'widgets/prose_text.dart';

/// 정원사의 일기 (D-119): 구역을 완성할 때마다 한 장씩 찾는 이야기.

ArtRef get _diaryIcon =>
    Art.icon('diary').available ? Art.icon('diary') : Art.icon('book');

/// 종이 한 장: 제목 · 본문 · (마지막 장) 서명.
class DiaryPaper extends StatelessWidget {
  const DiaryPaper({super.key, required this.page});
  final int page;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF8E6),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFD9BE8F), width: 2),
      boxShadow: const [
        BoxShadow(
          color: Color(0x22000000),
          blurRadius: 6,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IconText(
          tr('diary.p$page.t'),
          style: const TextStyle(fontSize: 18, color: Color(0xFF5A3A22)),
        ),
        const SizedBox(height: 8),
        ProseText(
          tr('diary.p$page'),
          style: const TextStyle(
            fontSize: 15,
            height: 1.6,
            color: Color(0xFF5E4A36),
          ),
        ),
        if (page == GameState.part1Last || page >= GameState.mapPage) ...[
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              tr('diary.sign'),
              style: const TextStyle(fontSize: 14, color: Color(0xFF8A6A48)),
            ),
          ),
        ],
      ],
    ),
  );
}

/// 찾은(또는 다시 읽는) 페이지 창.
Future<void> showDiaryPage(
  BuildContext context,
  int page, {
  bool found = false,
  bool replay = false,
}) {
  final scene = replay ? TalkScene.forDiaryPage(page) : null;
  if (found) sfx(Sfx.unlock);
  return showDialog<void>(
    context: context,
    builder: (ctx) => GameDialog(
      banner: 'gold',
      title: IconText(
        found ? tr('diary.found') : tr('diary.title'),
        textAlign: TextAlign.center,
      ),
      onClose: () => Navigator.pop(ctx),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 장 일러스트가 들어왔으면 큰 그림, 아니면 일기장 아이콘
          if (Art.story('ch${page + 1}').available)
            StoryPicture(
              Art.story('ch${page + 1}'),
              memory: page <= GameState.part1Last,
            )
          else
            ArtImage(_diaryIcon, size: 64),
          const SizedBox(height: 8),
          DiaryPaper(page: page),
          // 그 장의 첫 만남 장면 다시 보기 (D-283)
          if (scene != null) ...[
            const SizedBox(height: 10),
            FilledButton(
              style: framedButton(
                FilledButton.styleFrom(minimumSize: const Size(170, 46)),
                'button_green',
              ),
              onPressed: () async {
                Navigator.pop(ctx);
                for (final k in scene.chapter) {
                  if (!context.mounted) return;
                  await showTalkScene(context, TalkScene.byKey(k)!);
                }
              },
              child: IconText(
                tr('story.replay'),
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ],
          if (found) ...[
            const SizedBox(height: 10),
            // 보상 줄은 한 줄로 (숫자만 다음 줄로 넘어가지 않게)
            FitLine(
              '${tr('diary.reward')}  [[energy]] +${GameState.diaryReward(page).energy}'
              '${GameState.diaryReward(page).gems > 0 ? '  [[diamond]] +${GameState.diaryReward(page).gems}' : ''}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, color: Color(0xFF5A3A22)),
            ),
          ],
        ],
      ),
    ),
  );
}

/// 일기장: 찾은 페이지는 제목 · 누르면 읽기, 못 찾은 페이지는 잠김.
Future<void> showDiarySheet(BuildContext context, GameState game) =>
    showGameSheet(
      context,
      game,
      () => SheetFrame(
        title: tr('diary.title'),
        icon: 'diary',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Text(
                tr('diary.count', {
                  'n': game.diaryFound.length,
                  'all': game.diaryPageCount,
                }),
                style: const TextStyle(fontSize: 15, color: Color(0xFF8A7660)),
              ),
            ),
            const SizedBox(height: 10),
            if (game.hasSeedMap) ...[
              _SeedMapBox(game: game),
              const SizedBox(height: 10),
            ],
            for (var i = 0; i < game.diaryPageCount; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: GestureDetector(
                  onTap: game.diaryFound.contains(i)
                      ? () => showDiaryPage(context, i, replay: true)
                      : null,
                  child: Container(
                    height: 58,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: game.diaryFound.contains(i)
                          ? const Color(0xFFFFF8E6)
                          : const Color(0xFFF1EBDD),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFFD9BE8F),
                        width: 1.5,
                      ),
                    ),
                    child: Row(
                      children: [
                        Text(
                          '${i + 1}',
                          style: const TextStyle(
                            fontSize: 18,
                            color: Color(0xFFB08A5E),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FitLine(
                            game.diaryFound.contains(i)
                                ? tr('diary.p$i.t')
                                : tr('diary.locked'),
                            style: TextStyle(
                              fontSize: 16,
                              color: game.diaryFound.contains(i)
                                  ? const Color(0xFF5A3A22)
                                  : const Color(0xFFB0A28C),
                            ),
                          ),
                        ),
                        ArtImage(
                          game.diaryFound.contains(i)
                              ? (Art.icon('diary_page').available
                                    ? Art.icon('diary_page')
                                    : Art.icon('letter'))
                              : Art.lock,
                          size: 26,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

/// 이야기 큰 그림 (가로 3:2, 둥근 모서리).
/// [memory]: 1부 일기 그림은 정원사의 '지난 기억'이라, 빛바랜 사진처럼 종이 테두리 · 살짝 바랜 색 · 기울기.
class StoryPicture extends StatelessWidget {
  const StoryPicture(this.art, {super.key, this.memory = false});
  final ArtRef art;
  final bool memory;

  @override
  Widget build(BuildContext context) {
    // 키 작은 폰(<720)은 그림을 납작하게 잘라 글 자리를 넓힌다 (D-202)
    final short = MediaQuery.sizeOf(context).height < 720;
    final pic = AspectRatio(
      aspectRatio: short ? 2.1 : 3 / 2,
      child: Image.asset(art.path, fit: BoxFit.cover),
    );
    if (!memory) {
      return ClipRRect(borderRadius: BorderRadius.circular(14), child: pic);
    }
    return Transform.rotate(
      angle: -0.025,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 22),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBF0),
          borderRadius: BorderRadius.circular(6),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: ColorFiltered(
            colorFilter: const ColorFilter.matrix(StoryTone.faded),
            child: pic,
          ),
        ),
      ),
    );
  }
}

/// 씨앗 지도 (7장 ~): 빈 지도 + 조각 다섯 칸. 그림이 오기 전엔 점선 칸.
class _SeedMapBox extends StatelessWidget {
  const _SeedMapBox({required this.game});
  final GameState game;

  @override
  Widget build(BuildContext context) {
    final n = game.seedMapPieces;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFD9BE8F), width: 1.5),
      ),
      child: Column(
        children: [
          Row(
            children: [
              ArtImage(
                Art.icon('seed_map').available
                    ? Art.icon('seed_map')
                    : Art.icon('letter'),
                size: 30,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tr('diary.map'),
                  style: const TextStyle(
                    fontSize: 16,
                    color: Color(0xFF5A3A22),
                  ),
                ),
              ),
              Text(
                tr('diary.mapCount', {'n': n}),
                style: const TextStyle(fontSize: 14, color: Color(0xFF8A7660)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 1; i <= 5; i++) ...[
                if (i > 1) const SizedBox(width: 6),
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Container(
                      decoration: BoxDecoration(
                        color: i <= n
                            ? const Color(0xFFFFFDF4)
                            : const Color(0xFFF1EBDD),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFFD9BE8F),
                          width: 1.5,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: i <= n && Art.icon('seed_map_$i').available
                          ? ArtImage(Art.icon('seed_map_$i'), size: 40)
                          : Text(
                              '?',
                              style: const TextStyle(
                                fontSize: 18,
                                color: Color(0xFFC9B89A),
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// 장 첫 만남 · 7장 재회 (D-128 · D-280 · D-283): 그 구역에 처음 들어오면 화면 가득한 이야기 장면.
bool _reunionOpen = false;

Future<void> showReunionScene(BuildContext context, GameState game) async {
  if (_reunionOpen) return;
  final scene = TalkScene.byKey(game.pendingScene ?? 'reunion:7');
  if (scene == null) return;
  _reunionOpen = true;
  final done = await showTalkScene(context, scene);
  // 끝까지 본 뒤에 표시한다: 중간에 앱이 꺼지면 다음에 처음부터 다시 (D-140)
  _reunionOpen = false;
  if (done && context.mounted) game.markReunionSeen(scene.key);
}

/// 졸업 정원 소개 (D-267): 민트와 넛멕이 네 마디로 알려 준다. 마지막 '가 보기' 를 누르면 true.
bool _fieldIntroOpen = false;

Future<bool> showFieldIntro(BuildContext context, GameState game) async {
  if (_fieldIntroOpen) return false;
  _fieldIntroOpen = true;
  sfx(Sfx.unlock);
  final scene = Art.story('field_open');
  var go = false;
  for (var i = 0; i < 4; i++) {
    if (!context.mounted) {
      _fieldIntroOpen = false;
      return false;
    }
    final speaker = i.isEven ? 'bori' : 'dotori';
    final last = i == 3;
    var pressed = false;
    await showStoryScene(
      context,
      title: i == 0 ? tr('story.field.t') : friendName(speaker),
      art: Art.friend(Friends.byId(speaker), happy: true),
      text: tr('story.field.$i'),
      button: tr(last ? 'story.field.go' : 'story.next'),
      onButton: () => pressed = true,
      picture: i == 0 && scene.available ? scene : null,
    );
    if (last) go = pressed;
  }
  // 끝까지 본 뒤에 표시 (중간에 꺼지면 다음에 처음부터)
  _fieldIntroOpen = false;
  if (context.mounted) game.markFieldIntroSeen();
  return go;
}

/// 이야기 한 장면 창: 친구 그림 + 말풍선처럼 한두 줄 + 버튼 (첫 만남 · 에피소드 · 이벤트 이야기 공용).
Future<void> showStoryScene(
  BuildContext context, {
  required String title,
  required ArtRef art,
  required String text,
  String? button,
  String? reward,
  Widget? extra,
  ArtRef? picture,
  VoidCallback? onButton,
}) => showDialog<void>(
  context: context,
  builder: (ctx) => GameDialog(
    banner: 'gold',
    title: IconText(title, textAlign: TextAlign.center),
    onClose: () => Navigator.pop(ctx),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 특별 장면 그림이 있으면 그 그림, 아니면 친구 그림
        if (picture != null)
          StoryPicture(picture)
        else
          ArtImage(art, size: 110),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF8E6),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFD9BE8F), width: 2),
          ),
          child: ProseText(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              height: 1.55,
              color: Color(0xFF5E4A36),
            ),
          ),
        ),
        ?extra,
        if (reward != null) ...[
          const SizedBox(height: 10),
          IconText(
            reward,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, color: Color(0xFF5A3A22)),
          ),
        ],
      ],
    ),
    actionsAlignment: MainAxisAlignment.center,
    actions: [
      if (button != null)
        FilledButton(
          style: framedButton(
            FilledButton.styleFrom(minimumSize: const Size(160, 48)),
            'button_green',
          ),
          onPressed: () {
            onButton?.call();
            Navigator.pop(ctx);
          },
          child: IconText(button, style: const TextStyle(fontSize: 17)),
        ),
    ],
  ),
);

/// 여는 이야기 (D-122 → D-283 → D-315): 튜토리얼 앞에서 정원사와 일기 이야기를 먼저.
Future<void> showStoryIntro(BuildContext context, GameState game) async {
  game.markIntroSeen();
  await showTalkScene(context, TalkScene.opening);
}

/// 앞마당에서 세이지를 만난다 (D-315).
Future<void> showSageScene(BuildContext context, GameState game) async {
  game.markReunionSeen('meet:1');
  await showTalkScene(context, TalkScene.byKey('meet:1')!);
}

/// 찢어진 일기의 위 조각을 찾는다 (D-315).
Future<void> showScrapScene(BuildContext context, GameState game) async {
  game.markReunionSeen('scrap');
  await showTalkScene(context, TalkScene.scrap);
}

/// 앞마당을 다 꾸며 두 조각을 맞춘다. 위 조각을 못 봤으면(예전 저장) 원래 일기 창.
Future<void> showFirstDiary(BuildContext context, GameState game) async {
  if (!game.eventStorySeen.contains('scrap')) {
    return showDiaryPage(context, 0, found: true);
  }
  await showTalkScene(context, TalkScene.join);
  if (!context.mounted) return;
  RewardPopup.show(
    context,
    GameState.diaryReward(0),
    title: tr('diary.reward'),
  );
}

/// 구역 중간 이야기 (D-317). 끝까지 본 뒤에 표시한다.
Future<void> showMidScene(
  BuildContext context,
  GameState game,
  String key,
) async {
  final scene = TalkScene.byKey(key);
  if (scene == null) return;
  final done = await showTalkScene(context, scene);
  if (done) game.markEventStorySeen(key);
}

/// 구역을 다 꾸며 일기를 찾았을 때: 마무리 장면이 있으면 장면 → 선물, 없으면 일기 창 (D-317).
Future<void> showChapterEnd(
  BuildContext context,
  GameState game,
  int page,
) async {
  if (page == 0) return showFirstDiary(context, game);
  final scene = TalkScene.byKey(
    GameState.endScenes[GameState.diaryAreas[page]] ?? '',
  );
  if (scene == null) return showDiaryPage(context, page, found: true);
  await showTalkScene(context, scene);
  game.markEventStorySeen(scene.key);
  if (!context.mounted) return;
  // 마지막 장이면 1권 끝 이야기까지 이어서 (D-318)
  if (scene.area == GameState.lastChapter) {
    for (final k in GameState.epilogue) {
      await showTalkScene(context, TalkScene.byKey(k)!);
      game.markEventStorySeen(k);
      if (!context.mounted) return;
    }
  }
  RewardPopup.show(
    context,
    GameState.diaryReward(page),
    title: tr('diary.reward'),
  );
}

/// 새 친구 환영 창 (장식을 놓아 친구가 합류할 때, D-206).
Future<void> showFriendJoined(BuildContext context, String friendId) {
  sfx(Sfx.unlock);
  final name = friendName(friendId);
  return showStoryScene(
    context,
    title: tr('friend.joinTitle', {'name': name}),
    art: Art.friend(Friends.byId(friendId), happy: true),
    text: tr('friend.$friendId.line'),
    button: tr('common.ok'),
    reward: tr('friend.joinSub', {'name': name}),
  );
}

/// 친구 에피소드 시작 · 완성 창 (중간 단계는 위 알림으로).
Future<void> showEpisodeScene(
  BuildContext context,
  String friendId,
  int step, {
  bool done = false,
}) {
  sfx(done ? Sfx.levelup : Sfx.unlock);
  return showStoryScene(
    context,
    title: done
        ? tr('ep.done')
        : tr('ep.title', {'name': friendName(friendId)}),
    art: Art.friend(Friends.byId(friendId), happy: done),
    text: tr('ep.$friendId.${done ? 3 : 0}'),
    button: tr('common.ok'),
    reward: done
        ? '[[energy]] +${GameState.episodeReward.energy}'
        : tr('ep.hint', {'name': friendName(friendId)}),
  );
}

/// 월간 이벤트 이야기 (시작 · 10칸 · 20칸).
Future<void> showEventStory(
  BuildContext context,
  GameState game,
  EventDef def,
  int act,
) {
  game.markEventStorySeen('${def.id}:$act');
  final outfit = Art.outfitArt(Friends.byId(def.friend), def.outfit);
  return showStoryScene(
    context,
    title: tr('event.name.${def.id}'),
    art: outfit.available ? outfit : Art.friend(Friends.byId(def.friend)),
    text: tr('event.story.${def.id}.$act'),
    button: tr('common.ok'),
  );
}
