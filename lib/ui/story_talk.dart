import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/event_garden.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import '../services/audio_service.dart';
import '../services/story_voice.dart';
import 'guest_scenes.dart';
import 'later_scenes.dart';
import 'small_scenes.dart';
import 'story_fx.dart';
import 'story_scenes.dart';
import 'story_stage.dart';
import 'widgets/fit_line.dart';
import 'widgets/frame_box.dart';
import 'widgets/icon_text.dart';
import 'widgets/prose_text.dart';
import 'widgets/typed_text.dart';

export 'story_fx.dart'
    show
        StageCue,
        StageEase,
        StageKey,
        StageLight,
        StagePiece,
        StageSteam,
        StageSet;
export 'story_stage.dart'
    show StageArt, StageBeat, StageEnter, StageItem, StageMove;

/// 이야기 장면 (첫 만남 · 재회): 화면 전체가 그림이고, 아래 대화창에서 친구들이 번갈아 말한다.
/// 그림은 말하는 친구 쪽으로 천천히 옮겨 가고, 그림이 아직 없으면 그 정원 배경 위에 친구들을 세운다.
class TalkScene {
  const TalkScene({
    required this.key,
    required this.prefix,
    required this.picture,
    required this.area,
    required this.speakers,
    required this.focus,
    this.goKey,
    this.titleKey,
    this.titleFriend,
    this.pictures,
    this.props,
    this.replay,
    this.stage,
    this.camera,
    this.calm = const {},
    this.sounds = const {},
    this.set,
    this.cues = const {},
    this.choiceAt,
    this.drops = const {},
    this.around = const [],
  });

  /// 줄마다 깔리는 둘레 소리 (모자라면 마지막 값).
  final List<Around?> around;

  /// 이 줄에서 유저가 대답을 고른다 ('$prefix.c0' · 'c1'). 다음 줄(마지막)은 고른 대답에 맞는 말 ('r0' · 'r1').
  final int? choiceAt;

  /// 줄마다 떨어지는 물방울: (줄이 시작된 뒤의 초, 가로, 세로).
  final Map<int, List<(double, double, double)>> drops;

  /// 본 표시 키 (eventStorySeen).
  final String key;

  /// 글 키 앞부분: '$prefix.t' 제목, '$prefix.0~3' 대사.
  final String prefix;

  /// 여러 장면이 같이 쓰는 제목 키 ({name} = [titleFriend]). 없으면 '$prefix.t'.
  final String? titleKey, titleFriend;
  String get title => titleKey == null
      ? tr('$prefix.t')
      : tr(titleKey!, {if (titleFriend case final f?) 'name': friendName(f)});

  /// assets/art/story/ 그림 이름.
  final String picture;

  /// 그림이 없을 때 쓸 배경 구역.
  final String area;

  /// 줄마다 말하는 친구. 빈 글자면 해설 (얼굴 · 이름표 없음).
  final List<String> speakers;

  /// 그림 안에서 친구가 서 있는 가로 위치 (0 왼쪽 ~ 1 오른쪽).
  final Map<String, double> focus;

  /// 마지막 버튼 글 키 (없으면 '확인').
  final String? goKey;

  /// 줄마다 다른 그림 (없으면 [picture]). [garden] 은 그 정원 배경만.
  final List<String>? pictures;

  /// 줄마다 그림 위에 놓는 일기 소품 (없으면 없음).
  final List<TalkProp>? props;

  /// 그 장을 일기장에서 다시 볼 때 이어 보여 줄 장면들 (없으면 [chapter] 가 찾는다).
  final List<String>? replay;

  /// 이 첫 만남이 여는 장의 장면들: 첫 만남 → 중간 이야기 → 마무리 (12장은 끝 이야기까지).
  List<String> chapter(GameState? game) =>
      replay ??
      [
        key,
        for (final (_, k)
            in GameState.midScenes[area] ?? const <(int, String)>[])
          k,
        ?GameState.endScenes[area],
        if (area == GameState.lastChapter) ...[
          ...GameState.epilogue,
          // 모두의 꽃이 핀 뒤의 이야기는 본 사람에게만
          if (game?.endingSeen ?? false) ...GameState.bloomScenes,
        ],
      ];

  /// 줄마다 그림 위에 세우는 것들 (떠 있는 종이 · 친구, D-317). 없으면 없음.
  final List<List<StageItem>>? stage;

  /// 줄마다 그림의 가로 위치 (0 ~ 1). 없으면 [focus].
  final List<double>? camera;

  /// 얼굴이 웃지 않는 줄 (망설이거나 놀랄 때).
  final Set<int> calm;

  /// 그 줄이 시작될 때 나는 소리.
  final Map<int, Sfx> sounds;

  /// 무대 장치 (불빛 · 김 · 뒤의 장식 · 저무는 정도). 없으면 정원마다 정해 둔 것.
  final StageSet? set;

  /// 줄마다 행동에 맞춰 나는 소리: (줄이 시작된 뒤의 초, 소리).
  final Map<int, List<StageCue>> cues;

  static const String garden = '*garden';

  /// 구역 중간 이야기 (D-317): 장식 3개째 사건 → 5개째 단서 → 완성에 일기를 찾는다.
  /// 언제 나오는지는 [GameState.midScenes] · [GameState.endScenes].
  static const List<TalkScene> mids = [...pondMids, ...chapterMids];

  static const List<TalkScene> pondMids = [
    TalkScene(
      key: 'mid:pond:1',
      prefix: 'story.pond1',
      picture: garden,
      area: 'pond',
      speakers: ['bori', 'kwak', 'nabi', 'bori'],
      focus: {},
      pictures: [garden, 'meet_2', garden, garden],
      camera: [.36, .46, .36, .36],
      calm: {2, 3},
      stage: [
        [
          StageItem(
            StageArt.leaf,
            .34,
            .50,
            .13,
            move: StageMove.float,
            ripple: true,
          ),
          StageItem(
            StageArt.leaf,
            .70,
            .42,
            .11,
            move: StageMove.float,
            ripple: true,
          ),
          StageItem(
            StageArt.leaf,
            .62,
            .58,
            .14,
            move: StageMove.float,
            ripple: true,
          ),
          StageItem(
            'bori',
            .24,
            .73,
            .38,
            move: StageMove.jump,
            pose: 'idle>wave',
          ),
        ],
        [],
        [
          StageItem(
            StageArt.page,
            .62,
            .50,
            .24,
            move: StageMove.float,
            ripple: true,
          ),
          StageItem(
            'nabi',
            .72,
            .73,
            .39,
            move: StageMove.look,
            pose: 'idle>wave',
          ),
          StageItem('bori', .24, .73, .38, move: StageMove.look),
        ],
        [
          StageItem(
            StageArt.page,
            .62,
            .50,
            .24,
            move: StageMove.float,
            ripple: true,
          ),
          StageItem(
            'bori',
            .24,
            .73,
            .38,
            move: StageMove.jump,
            pose: 'wave>idle',
          ),
          StageItem('nabi', .72, .73, .39, move: StageMove.nod),
        ],
      ],
      goKey: 'story.pond1.go',
    ),
    TalkScene(
      key: 'mid:pond:2',
      prefix: 'story.pond2',
      picture: garden,
      area: 'pond',
      speakers: ['bori', 'kwak', 'nabi', 'kwak'],
      focus: {},
      camera: [.36, .04, .04, .04],
      calm: {1, 2},
      stage: [
        [
          StageItem(
            StageArt.page,
            .62,
            .46,
            .22,
            move: StageMove.float,
            ripple: true,
          ),
          StageItem('bori', .26, .72, .40, move: StageMove.hop, pose: 'wave'),
          StageItem('kwak', .74, .72, .42),
        ],
        [
          StageItem('bori', .26, .72, .38, move: StageMove.look),
          StageItem('kwak', .72, .72, .44, move: StageMove.jump),
        ],
        [
          StageItem(
            'nabi',
            .27,
            .72,
            .41,
            move: StageMove.look,
            pose: 'idle>wave',
          ),
          StageItem('kwak', .72, .72, .42, move: StageMove.shy),
        ],
        [
          StageItem('nabi', .27, .72, .38, move: StageMove.nod),
          StageItem(
            'kwak',
            .72,
            .72,
            .44,
            move: StageMove.shy,
            pose: 'idle>wave',
          ),
        ],
      ],
      goKey: 'story.pond2.go',
    ),
    TalkScene(
      key: 'end:pond',
      prefix: 'story.pondEnd',
      picture: 'ch2',
      area: 'pond',
      speakers: ['kwak', 'bori', 'kwak', '', '', '', 'kwak', 'bori'],
      focus: {},
      // 헤엄치는 순간은 첫 만남 그림, 일기는 글에 나오는 친구부터: 바질 → 찻잎 띄우는 정원사 → 모여드는 친구 (D-358)
      pictures: [garden, 'meet_2', garden, 'ch2', 'ch2', 'ch2', garden, garden],
      camera: [.36, .42, .36, .64, .06, .92, .36, .92],
      stage: [
        // 저 멀리 뜬 종이 → 부르르 떨다가 가슴을 편다
        [
          StageItem(
            StageArt.page,
            .52,
            .43,
            .19,
            move: StageMove.float,
            ripple: true,
          ),
          StageItem(
            'bori',
            .22,
            .71,
            .37,
            beats: [StageBeat(1.7, move: StageMove.jump, pose: 'happy')],
          ),
          StageItem(
            'kwak',
            .69,
            .70,
            .46,
            move: StageMove.shy,
            beats: [StageBeat(1.2, move: StageMove.proud, pose: 'happy')],
          ),
        ],
        [],
        // 종이를 물고 돌아온다
        [
          StageItem('bori', .17, .71, .34, move: StageMove.hop, pose: 'happy'),
          StageItem(
            'kwak',
            .50,
            .70,
            .46,
            move: StageMove.hop,
            pose: 'happy',
            beats: [StageBeat(2.2, move: StageMove.laugh)],
          ),
          StageItem(StageArt.page, .83, .74, .24, hold: 'kwak'),
        ],
        [],
        [],
        [],
        [
          StageItem(
            'bori',
            .19,
            .71,
            .35,
            beats: [StageBeat(1.3, move: StageMove.laugh, pose: 'happy')],
          ),
          StageItem(
            'kwak',
            .50,
            .69,
            .43,
            move: StageMove.proud,
            pose: 'happy',
          ),
          StageItem(
            'nabi',
            .86,
            .72,
            .30,
            beats: [StageBeat(1.6, move: StageMove.nod)],
          ),
        ],
        [
          StageItem(StageArt.leaf, .30, .30, .12, move: StageMove.float),
          StageItem(StageArt.leaf, .56, .22, .11, move: StageMove.float),
          StageItem(StageArt.leaf, .80, .32, .13, move: StageMove.float),
          StageItem(
            'bori',
            .30,
            .71,
            .42,
            move: StageMove.look,
            pose: 'idle>wave',
          ),
          StageItem(
            'kwak',
            .72,
            .71,
            .38,
            move: StageMove.look,
            beats: [StageBeat(1.4, move: StageMove.jump, pose: 'happy')],
          ),
        ],
      ],
      sounds: {1: Sfx.splash},
      goKey: 'story.pondEnd.go',
    ),
  ];

  /// 첫날 이야기 (D-315): 여는 이야기 → 세이지 만남(meet:1) → 찢어진 종이 → 조각 맞추기.
  static const TalkScene opening = TalkScene(
    key: 'open',
    prefix: 'story.open',
    picture: 'meet_1',
    area: 'yard',
    speakers: ['', '', 'bori', 'bori'],
    focus: {'bori': .14},
    pictures: ['ch1', garden, 'meet_1', 'meet_1'],
    props: [TalkProp.none, TalkProp.page, TalkProp.none, TalkProp.none],
    goKey: 'story.open.go',
  );
  static const TalkScene scrap = TalkScene(
    key: 'scrap',
    prefix: 'story.scrap',
    picture: garden,
    area: 'yard',
    speakers: ['bori', 'bori', 'dubu', 'bori'],
    focus: {'bori': .2, 'dubu': .2},
    props: [TalkProp.peek, TalkProp.torn, TalkProp.torn, TalkProp.torn],
    goKey: 'story.scrap.go',
  );
  static const TalkScene join = TalkScene(
    key: 'join',
    prefix: 'story.join',
    picture: garden,
    area: 'yard',
    speakers: ['bori'],
    focus: {'bori': .45},
    props: [TalkProp.joined],
    goKey: 'story.join.go',
  );

  static const List<TalkScene> all = [
    TalkScene(
      key: 'meet:1',
      prefix: 'story.meet1',
      picture: 'meet_1',
      area: 'yard',
      speakers: ['dubu', 'bori', 'dubu'],
      focus: {'bori': .27, 'dubu': .7},
      replay: ['open', 'meet:1', 'scrap', 'join'],
      goKey: 'story.meet1.go',
    ),
    TalkScene(
      key: 'meet:2',
      prefix: 'story.meet2',
      picture: 'meet_2',
      area: 'pond',
      speakers: ['bori', 'kwak', 'nabi', 'kwak'],
      focus: {'bori': .18, 'kwak': .47, 'nabi': .82},
      goKey: 'story.meet2.go',
    ),
    TalkScene(
      key: 'meet:3',
      prefix: 'story.meet3',
      picture: 'meet_3',
      area: 'greenhouse',
      speakers: ['bori', 'dotori', 'mochi', 'dotori'],
      focus: {'bori': .47, 'dotori': .2, 'mochi': .83},
      goKey: 'story.meet3.go',
    ),
    TalkScene(
      key: 'meet:4',
      prefix: 'story.meet4',
      picture: 'meet_4',
      area: 'starry_hill',
      speakers: ['bori', 'danpung', 'kongtteok', 'danpung'],
      focus: {'bori': .47, 'danpung': .22, 'kongtteok': .72},
      goKey: 'story.meet4.go',
    ),
    TalkScene(
      key: 'meet:5',
      prefix: 'story.meet5',
      picture: 'meet_5',
      area: 'seaside',
      speakers: ['bori', 'bogeul', 'bori', 'bogeul'],
      focus: {'bori': .62, 'bogeul': .25},
      goKey: 'story.meet5.go',
    ),
    TalkScene(
      key: 'meet:6',
      prefix: 'story.meet6',
      picture: 'meet_6',
      area: 'snow_village',
      speakers: ['bori', 'pposong', 'bori', 'pposong'],
      focus: {'bori': .65, 'pposong': .35},
      goKey: 'story.meet6.go',
    ),
    TalkScene(
      key: 'reunion:7',
      prefix: 'story.reunion',
      picture: 'reunion_7',
      area: 'orchard',
      speakers: ['bori', 'monggeul', 'monggeul', 'monggeul'],
      focus: {'bori': .3, 'monggeul': .7},
    ),
    TalkScene(
      key: 'meet:8',
      prefix: 'story.meet8',
      picture: 'meet_8',
      area: 'mushroom_forest',
      speakers: ['bori', 'bangul', 'monggeul', 'bangul'],
      focus: {'bori': .12, 'bangul': .46, 'monggeul': .86},
    ),
    TalkScene(
      key: 'meet:9',
      prefix: 'story.meet9',
      picture: 'meet_9',
      area: 'cloud_garden',
      speakers: ['bori', 'porong', 'danpung', 'porong'],
      focus: {'bori': .18, 'danpung': .4, 'porong': .8},
    ),
  ];

  static TalkScene? byKey(String key) {
    for (final s in [
      ...smallScenes,
      ...laterScenes,
      ...guestScenes,
      opening,
      scrap,
      join,
      ...mids,
      ...all,
      ...laterMeets,
      ...laterMids,
    ]) {
      if (s.key == key) return s;
    }
    return null;
  }

  /// 일기 페이지(0부터) → 그 장의 장면.
  static TalkScene? forDiaryPage(int page) =>
      page >= 0 && page < all.length + laterMeets.length
      ? [...all, ...laterMeets][page]
      : null;
}

/// 장면 그림 위에 놓는 일기 소품 (D-315).
enum TalkProp { none, page, peek, torn, joined }

/// 친구 이름표 색.
const Map<String, Color> _nameColors = {
  'bori': Color(0xFF5F9E3C),
  'dubu': Color(0xFF9A6534),
  'kwak': Color(0xFF3C7FB8),
  'nabi': Color(0xFFE08A2E),
  'dotori': Color(0xFFB0683A),
  'mochi': Color(0xFF5E7F4A),
  'danpung': Color(0xFFE0662E),
  'kongtteok': Color(0xFFD9962E),
  'bogeul': Color(0xFF8C6A4E),
  'pposong': Color(0xFF5C7FA8),
  'monggeul': Color(0xFFC57B93),
  'bangul': Color(0xFFC9773F),
  'porong': Color(0xFFD08A14),
  'danbi': Color(0xFFC8622A),
  'malang': Color(0xFFD9607F),
  'dalong': Color(0xFF8A7488),
  'visitor': Color(0xFFA85F3E),
  'yuja': Color(0xFFB07A12),
  'jasmine': Color(0xFF9170BC),
  'clove': Color(0xFF4C5C92),
};
Color friendTagColor(String id) => _nameColors[id] ?? const Color(0xFF8A6A48);

/// 장면을 끝까지 보면 true (중간에 닫혀도 마지막 줄까지 갔으면 true).
/// [lines]: 줄 번호 → 이번에만 바꿔 말할 글 키. [area]: 장면의 정원에 아직 못 가 봤을 때 대신할 정원.
Future<bool> showTalkScene(
  BuildContext context,
  TalkScene scene, {
  Map<int, String> lines = const {},
  String? area,
}) async {
  sfx(Sfx.unlock);
  final done = await AudioService.instance.duringStory(
    () => showGeneralDialog<bool>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0xFF2B2118),
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (ctx, _, _) => Material(
        type: MaterialType.transparency,
        child: _TalkView(scene: scene, lines: lines, area: area),
      ),
      transitionBuilder: (ctx, a, _, child) =>
          FadeTransition(opacity: a, child: child),
    ),
    place: area ?? scene.area,
  );
  return done ?? false;
}

AreaDef _areaOf(String id) =>
    EventGardens.all.where((g) => g.id == id).firstOrNull?.area ??
    Garden.byId(id);

class _TalkView extends StatefulWidget {
  const _TalkView({required this.scene, this.lines = const {}, this.area});
  final String? area;
  final TalkScene scene;
  final Map<int, String> lines;

  @override
  State<_TalkView> createState() => _TalkViewState();
}

class _TalkViewState extends State<_TalkView> with TickerProviderStateMixin {
  int _i = 0;
  late final AnimationController _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  )..repeat(reverse: true);
  late final AnimationController _bob = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);
  TalkScene get s => widget.scene;
  String get _at => widget.area ?? s.area;
  int get _n => s.speakers.length;
  bool get _last => _i == _n - 1;
  int? _pick;
  bool get _asking => _i == s.choiceAt && _pick == null;
  String get _textKey => _last && s.choiceAt != null
      ? '${s.prefix}.r${_pick ?? 0}'
      : widget.lines[_i] ?? '${s.prefix}.$_i';
  String get _who => s.speakers[_i];
  String get _picture => s.pictures?[_i] ?? s.picture;
  static final RegExp _past = RegExp(r'^ch[1-6]$');
  TalkProp get _prop => s.props?[_i] ?? TalkProp.none;

  @override
  void dispose() {
    StoryVoice.instance.stop();
    AudioService.instance.endAround(this);
    _drift.dispose();
    _bob.dispose();
    super.dispose();
  }

  StageSet get _set => s.set ?? StageSet.of(_at);

  /// 말하는 친구가 무대에서 입은 옷 (얼굴 그림도 같은 옷).
  String? _lookOf(int i) => [
    ...?s.stage?[i],
    for (final x in s.stage ?? const <List<StageItem>>[]) ...x,
  ].where((it) => it.id == s.speakers[i]).firstOrNull?.look;

  void _next() {
    if (_last || _asking) return;
    sfx(Sfx.tap);
    setState(() => _i++);
    _sound();
    _voice();
  }

  void _answer(int k) {
    sfx(Sfx.tap);
    setState(() {
      _pick = k;
      _i++;
    });
    _sound();
    _voice();
  }

  void _skip() {
    if (_last || _asking) return;
    setState(() => _i = s.choiceAt ?? _n - 1);
    _voice();
  }

  /// 대사가 한 글자씩 나오는 동안 나는 소리.
  void _voice() {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    StoryVoice.instance.say(_who, TypedText.time(keepBreaks(tr(_textKey))));
  }

  /// 정원 배경의 가로 자리. 한 장면 안에서는 조금씩만 옮긴다
  /// (서 있는 친구들 발밑으로 땅이 미끄러져 보이지 않게).
  double _panOf(int i) {
    double at(int n) =>
        s.camera?[n] ??
        s.focus[s.speakers[n]] ??
        (s.speakers[n].isEmpty ? .12 : .45);
    if (s.set != null) return at(i);
    var first = 0;
    while (first < i && (s.pictures?[first] ?? s.picture) != TalkScene.garden) {
      first++;
    }
    return at(first) + (at(i) - at(first)) * .25;
  }

  /// 첫 컷 그림을 다 읽었는지. 뒤 컷 그림도 미리 읽어 둔다 (친구가 빈 채로 뛰어 들어오지 않게).
  bool _ready = false, _warm = false;

  @override
  void initState() {
    super.initState();
    unawaited(
      AudioService.instance.prepare([
        for (final cues in s.cues.values)
          for (final (_, sound) in cues) sound,
      ]),
    );
    _sound();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_warm) return;
    _warm = true;
    Future<void> load(Iterable<ArtRef> arts) => Future.wait([
      for (final p in {
        for (final a in arts)
          if (a.available) a.path,
      })
        precacheImage(AssetImage(p), context),
    ]);
    Iterable<ArtRef> cut(int i) => [
      for (final it in s.stage?[i] ?? const <StageItem>[])
        for (final p in it.allPoses) it.artOf(p),
      if (s.speakers[i].isNotEmpty)
        Art.friend(
          Friends.byId(s.speakers[i]),
          happy: !s.calm.contains(i),
          outfit: _lookOf(i),
        ),
      if ((s.pictures?[i] ?? s.picture) == TalkScene.garden)
        Art.areaBackground(_areaOf(_at))
      else
        Art.story(s.pictures?[i] ?? s.picture),
      for (final p in _set.pieces) StageItem(p.id, 0, 0, 0).artOf(''),
    ];
    _voice();
    load(cut(0)).then((_) {
      if (!mounted) return;
      setState(() => _ready = true);
      load([for (var i = 1; i < _n; i++) ...cut(i)]);
    });
  }

  /// 깜짝 놀라면 '뽁', 따로 정한 소리가 있으면 그것.
  void _sound() {
    if (s.around.isNotEmpty) {
      AudioService.instance.around(
        this,
        s.around[min(_i, s.around.length - 1)],
      );
    }
    final set = s.sounds[_i];
    if (set != null) return sfx(set);
    final items = s.stage?[_i] ?? const <StageItem>[];
    if (items.any((i) => i.id == _who && i.move == StageMove.jump)) {
      sfx(Sfx.bubble);
    }
  }

  /// 이야기 그림 한 장: 위 70% 에 두고 천천히 다가간다. 아래는 어두운 바탕으로 녹아든다.
  Widget _painted(ArtRef pic, double width, double artH, bool wide) {
    // 1부 일기 그림은 정원사의 지난 기억: 살짝 바랜 색 (D-129)
    final memory = s != TalkScene.opening && _past.hasMatch(_picture);
    final who = _who, camera = s.camera;
    return ColoredBox(
      key: ValueKey(pic.available ? _picture : 'cast'),
      color: const Color(0xFF2B2118),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: artH,
            child: ClipRect(
              child: AnimatedBuilder(
                animation: _drift,
                builder: (_, child) => Transform.scale(
                  scale: 1.02 + .06 * Curves.easeInOut.transform(_drift.value),
                  child: child,
                ),
                child: !pic.available
                    ? _CastLayer(scene: s, who: who, height: artH)
                    : TweenAnimationBuilder<double>(
                        tween: Tween(
                          // 해설로 여는 그림은 오른쪽 정원사에서 왼쪽 울타리로 천천히
                          begin: who.isEmpty && camera == null ? .66 : null,
                          end:
                              camera?[_i] ??
                              s.focus[who] ??
                              (who.isEmpty ? .12 : .45),
                        ),
                        duration: Duration(
                          milliseconds: who.isEmpty
                              ? (camera == null ? 4500 : 2200)
                              : 1000,
                        ),
                        curve: Curves.easeInOutCubic,
                        builder: (_, x, _) {
                          final image = Image.asset(
                            pic.path,
                            fit: BoxFit.cover,
                            alignment: Alignment(x * 2 - 1, 0),
                            width: width,
                            height: artH,
                          );
                          return memory
                              ? ColorFiltered(
                                  colorFilter: const ColorFilter.matrix(
                                    StoryTone.faded,
                                  ),
                                  child: image,
                                )
                              : image;
                        },
                      ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: artH * (wide ? .66 : .86),
            height: artH * (wide ? .34 : .14) + 1,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x002B2118), Color(0xFF2B2118)],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final bare = _picture == TalkScene.garden;
    final pic = bare ? Art.areaBackground(_areaOf(_at)) : Art.story(_picture);
    // 대화창(246) 뒤까지 그림이 이어지게
    final artH = max(
      size.height * .7,
      size.height - pad.bottom - 18 - 246 + 40,
    );
    final stage = s.stage?[_i] ?? const <StageItem>[];
    return PopScope(
      canPop: _last,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _skip();
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _next,
        child: ColoredBox(
          color: const Color(0xFF2B2118),
          child: Stack(
            children: [
              // 무대: 정원은 화면 끝까지, 이야기 그림은 위 70%
              Positioned.fill(
                // 무대는 매 프레임 움직인다: 대화창 · 제목까지 다시 그리지 않게 따로 둔다
                child: RepaintBoundary(
                  child: ClipRect(
                    child: StoryStage(
                      items: stage,
                      cut: _i,
                      ready: _ready,
                      who: _who,
                      size: Size(size.width, artH),
                      pan: bare && pic.available ? _panOf(_i) : null,
                      set: _set,
                      cues: s.cues[_i] ?? const [],
                      drops: s.drops[_i] ?? const [],
                      air: s.key.startsWith('ending')
                          ? StageAir.petal
                          : StageAir.of(_at),
                      back: bare && pic.available
                          ? StageBackdrop(
                              key: ValueKey(_picture),
                              path: pic.path,
                              size: Size(size.width, artH),
                            )
                          : _painted(pic, size.width, artH, stage.isEmpty),
                    ),
                  ),
                ),
              ),
              // 위 그늘 (리본 글자가 그림에 묻히지 않게)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: artH * .22,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x73281A0C), Color(0x00281A0C)],
                    ),
                  ),
                ),
              ),
              // 정원 장면의 대화창 둘레: 계절 빛으로 짙어진다
              Positioned(
                left: 0,
                right: 0,
                top: artH * .84,
                bottom: 0,
                child: IgnorePointer(
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 600),
                    opacity: bare ? 1 : 0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0, .45, 1],
                          colors: _set.frost
                              ? const [
                                  Color(0x002C2F63),
                                  Color(0x662C2F63),
                                  Color(0xB32C2F63),
                                ]
                              : const [
                                  Color(0x002B2118),
                                  Color(0x662B2118),
                                  Color(0xB32B2118),
                                ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // 일기 소품: 리본 아래 ~ 대화창 위에 맞춘다
              if (_prop != TalkProp.none)
                Positioned(
                  left: 24,
                  right: 24,
                  top: pad.top + 74,
                  bottom: pad.bottom + 18 + 246,
                  child: _PropLayer(prop: _prop),
                ),
              // 제목 리본
              Positioned(
                left: 0,
                right: 0,
                top: pad.top + 10,
                child: Center(
                  child: GameRibbon(
                    gold: true,
                    child: Text(s.title, maxLines: 1),
                  ),
                ),
              ),
              // 대화창
              Positioned(
                left: 12,
                right: 12,
                bottom: pad.bottom + 18,
                child: RepaintBoundary(
                  child: _TalkBox(
                    key: ValueKey(_i),
                    who: _who,
                    look: _lookOf(_i),
                    text: tr(_textKey),
                    choices: _asking
                        ? [tr('${s.prefix}.c0'), tr('${s.prefix}.c1')]
                        : null,
                    onChoice: _answer,
                    happy: !s.calm.contains(_i),
                    index: _i,
                    count: _n,
                    bob: _bob,
                    onSkip: _skip,
                    button: _last ? tr(s.goKey ?? 'common.ok') : null,
                    onButton: () => Navigator.of(context).pop(true),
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

/// 지난 기억의 색: 따뜻하게 살짝 바랜 색 (원본 70% + 세피아 30%).
abstract final class StoryTone {
  static const List<double> faded = [
    0.82, 0.20, 0.05, 0, 0, //
    0.10, 0.84, 0.05, 0, 0, //
    0.08, 0.15, 0.62, 0, 8, //
    0, 0, 0, 1, 0,
  ];
}

/// 그림이 없을 때: 정원 배경 위에 친구들을 세운다. 말하는 친구는 크게, 나머지는 살짝 작고 어둡게.
class _CastLayer extends StatelessWidget {
  const _CastLayer({
    required this.scene,
    required this.who,
    required this.height,
  });
  final TalkScene scene;
  final String who;
  final double height;

  @override
  Widget build(BuildContext context) {
    final cast = <String>[];
    for (final id in scene.speakers) {
      if (id.isNotEmpty && !cast.contains(id)) cast.add(id); // '' = 해설
    }
    cast.sort((a, b) => (scene.focus[a] ?? .5).compareTo(scene.focus[b] ?? .5));
    final bg = Art.areaBackground(_areaOf(scene.area));
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final fh = min(height * .42, w / (cast.length + .4));
        return Stack(
          fit: StackFit.expand,
          children: [
            if (bg.available)
              Image.asset(
                bg.path,
                fit: BoxFit.cover,
                alignment: const Alignment(0, .4),
              )
            else
              const ColoredBox(color: Color(0xFFBFDDA0)),
            for (var k = 0; k < cast.length; k++)
              AnimatedPositioned(
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeOutBack,
                left: w * (k + .5) / cast.length - fh / 2,
                bottom: height * .3 + (cast[k] == who ? fh * .06 : 0),
                width: fh,
                height: fh,
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.easeOutBack,
                  alignment: Alignment.bottomCenter,
                  scale: cast[k] == who ? 1.08 : .88,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 300),
                    opacity: cast[k] == who ? 1 : .8,
                    child: ArtImage(
                      Art.friend(Friends.byId(cast[k]), happy: cast[k] == who),
                      size: fh,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// 일기 소품 (D-315): 떨어지는 일기 한 장 · 풀숲에 삐죽 나온 종이 · 찢어진 위 조각 · 맞춰진 두 조각.
class _PropLayer extends StatelessWidget {
  const _PropLayer({required this.prop});
  final TalkProp prop;

  @override
  Widget build(BuildContext context) => switch (prop) {
    TalkProp.none => const SizedBox.shrink(),
    TalkProp.page => Align(
      alignment: const Alignment(0, .5),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1500),
        curve: Curves.easeOutCubic,
        builder: (_, v, child) => Opacity(
          opacity: min(1, v * 3),
          child: Transform.translate(
            offset: Offset(46 * sin(v * pi * 2) * (1 - v), -220 * (1 - v)),
            child: Transform.rotate(
              angle: -.16 + .5 * sin(v * pi * 2) * (1 - v),
              child: child,
            ),
          ),
        ),
        child: ArtImage(Art.icon('diary_page'), size: 150),
      ),
    ),
    TalkProp.peek => Align(
      alignment: const Alignment(.1, .75),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1400),
        builder: (_, v, child) => Transform.rotate(
          angle: .24 + .1 * sin(v * pi * 6) * (1 - v),
          child: child,
        ),
        child: SizedBox(
          width: 150,
          child: Image.asset(Art.story('diary_top').path),
        ),
      ),
    ),
    TalkProp.torn || TalkProp.joined => FittedBox(
      fit: BoxFit.scaleDown,
      child: TornDiary(
        key: const ValueKey('torn'),
        joined: prop == TalkProp.joined,
      ),
    ),
  };
}

/// 찢어진 첫 일기 (D-315). [joined] 면 아래 조각이 올라와 찢긴 선이 맞물린다.
class TornDiary extends StatelessWidget {
  const TornDiary({super.key, required this.joined, this.animate = true});
  final bool joined;
  final bool animate;

  // 그림 크기 760 기준 (위 470 · 아래 566, 아래 조각은 404 에서 테두리가 겹친다)
  static const double width = 300;
  static const double _k = width / 760;
  static const double topH = 470 * _k;
  static const double bottomH = 566 * _k;
  static const double bottomAt = 404 * _k;

  static Widget _text(String s, {double size = 17}) => LayoutBuilder(
    builder: (_, c) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: SizedBox(
        width: c.maxWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ProseText(
              s,
              style: TextStyle(
                fontSize: size,
                height: 1.55,
                color: const Color(0xFF5B412A),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final top = Stack(
      children: [
        Positioned.fill(child: Image.asset(Art.story('diary_top').path)),
        Positioned(
          left: 34,
          right: 22,
          top: 20,
          bottom: 34,
          child: _text(tr('story.scrap.top'), size: 19),
        ),
      ],
    );
    final bottom = Stack(
      children: [
        Positioned.fill(child: Image.asset(Art.story('diary_bottom').path)),
        Positioned(
          left: 34,
          right: 22,
          top: 32,
          bottom: 60,
          child: _text(tr('story.scrap.bottom')),
        ),
        Positioned(
          left: 66,
          right: 24,
          bottom: 26,
          child: FitLine(
            tr('diary.sign'),
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 14, color: Color(0xFF8A6A48)),
          ),
        ),
      ],
    );
    return SizedBox(
      width: width,
      height: joined ? bottomAt + bottomH : topH,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (joined)
            Positioned(
              left: 0,
              top: bottomAt,
              width: width,
              height: bottomH,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: animate ? 0 : 1, end: 1),
                duration: const Duration(milliseconds: 1500),
                curve: const Interval(.4, 1, curve: Curves.easeOutBack),
                builder: (_, v, child) => Opacity(
                  opacity: v.clamp(0, 1),
                  child: Transform.translate(
                    offset: Offset(0, 90 * (1 - v)),
                    child: Transform.rotate(angle: .09 * (1 - v), child: child),
                  ),
                ),
                child: bottom,
              ),
            ),
          Positioned(
            left: 0,
            top: 0,
            width: width,
            height: topH,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: animate ? 0 : 1, end: 1),
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeOut,
              builder: (_, v, child) => Opacity(
                opacity: v,
                child: Transform.translate(
                  offset: Offset(0, 20 * (1 - v)),
                  child: child,
                ),
              ),
              child: top,
            ),
          ),
        ],
      ),
    );
  }
}

/// 줄을 직접 나눈 글('\n')은 짧은 문장끼리 붙여 둔다 ('하암…' 이 혼자 한 줄이 되지 않게, D-315).
/// 문장 사이 빈칸을 안 끊기는 빈칸으로 바꾸고, 빈칸 없는 일본어에는 이음 글자를 넣는다.
String keepBreaks(String s) => !s.contains('\n')
    ? s
    : s
          .replaceAllMapped(RegExp(r'([.!?…]+)[ \t]+'), (m) => '${m[1]}\u00A0')
          .replaceAllMapped(
            RegExp(r'([。！？]+)(?=[^\s」』）。！？])'),
            (m) => '${m[1]}\uFEFF',
          );

/// 말을 시작할 때 얼굴이 잠깐 통통 튄다.
class _Chatter extends StatelessWidget {
  const _Chatter({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 1900),
    builder: (_, v, child) => Transform.translate(
      offset: Offset(0, -5 * sin(v * 6 * pi).abs() * (1 - v)),
      child: child,
    ),
    child: child,
  );
}

class _TalkBox extends StatelessWidget {
  const _TalkBox({
    super.key,
    required this.who,
    required this.text,
    this.look,
    this.happy = true,
    required this.index,
    required this.count,
    required this.bob,
    required this.onSkip,
    required this.button,
    required this.onButton,
    this.choices,
    this.onChoice,
  });
  final List<String>? choices;
  final ValueChanged<int>? onChoice;
  final String who;
  final String text;
  final String? look;
  final bool happy;
  final int index;
  final int count;
  final Animation<double> bob;
  final VoidCallback onSkip;
  final String? button;
  final VoidCallback onButton;

  static const _brown = Color(0xFFB88A55);
  static const _gold = Color(0xFFC98A2A);

  @override
  Widget build(BuildContext context) {
    final color = _nameColors[who] ?? const Color(0xFF8A6A48);
    final narrator = who.isEmpty;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 52),
          padding: EdgeInsets.fromLTRB(18, narrator ? 22 : 36, 18, 14),
          constraints: const BoxConstraints(minHeight: 178),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF8E6),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _brown, width: 3),
            boxShadow: const [
              BoxShadow(color: Color(0xFF7A5530), offset: Offset(0, 6)),
              BoxShadow(
                color: Color(0x4D000000),
                blurRadius: 26,
                offset: Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 84),
                child: TypedText(
                  text: keepBreaks(text),
                  child: ProseText(
                    keepBreaks(text),
                    textAlign: narrator ? TextAlign.center : TextAlign.start,
                    style: const TextStyle(
                      fontSize: 17,
                      height: 1.6,
                      color: Color(0xFF4E3B29),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              if (choices case final c?)
                Row(
                  children: [
                    for (final (k, label) in c.indexed) ...[
                      if (k > 0) const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          style: framedButton(
                            FilledButton.styleFrom(
                              minimumSize: const Size(0, 50),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                            ),
                            'button_green',
                          ),
                          onPressed: () => onChoice!(k),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              label,
                              maxLines: 1,
                              style: const TextStyle(fontSize: 16),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                )
              else if (button == null)
                Row(
                  children: [
                    for (var k = 0; k < count; k++)
                      Container(
                        margin: const EdgeInsets.only(right: 6),
                        width: k == index ? 18 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: k == index ? _gold : const Color(0xFFEAD9B5),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: onSkip,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: FitLine.oneLine(
                                    tr('story.skip'),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: Color(0xFFA0825C),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 2),
                                const Icon(
                                  Icons.fast_forward_rounded,
                                  size: 17,
                                  color: Color(0xFFA0825C),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    AnimatedBuilder(
                      animation: bob,
                      builder: (_, child) => Transform.translate(
                        offset: Offset(0, 4 * bob.value),
                        child: child,
                      ),
                      child: CustomPaint(
                        size: const Size(16, 11),
                        painter: _DownArrow(),
                      ),
                    ),
                  ],
                )
              else
                Center(
                  child: FilledButton(
                    style: framedButton(
                      FilledButton.styleFrom(minimumSize: const Size(170, 50)),
                      'button_green',
                    ),
                    onPressed: onButton,
                    child: IconText(
                      button!,
                      style: const TextStyle(fontSize: 18),
                    ),
                  ),
                ),
            ],
          ),
        ),
        // 얼굴 동그라미
        if (!narrator)
          Positioned(
            left: 14,
            top: 0,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: .3, end: 1),
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOutBack,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(
                    center: Alignment(0, -.3),
                    colors: [Color(0xFFFFFDF5), Color(0xFFFFE7B3)],
                  ),
                  border: Border.all(color: Colors.white, width: 4),
                  boxShadow: const [
                    BoxShadow(color: _brown, spreadRadius: 3),
                    BoxShadow(
                      color: Color(0xFF7A5530),
                      spreadRadius: 3,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipOval(
                  child: OverflowBox(
                    maxWidth: 96,
                    maxHeight: 96,
                    alignment: const Alignment(0, -.2),
                    child: _Chatter(
                      child: ArtImage(
                        Art.friend(
                          Friends.byId(who),
                          happy: happy,
                          outfit: look,
                        ),
                        size: 96,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        // 이름표
        if (!narrator)
          Positioned(
            left: 104,
            top: 36,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 3, 16, 4),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: const [
                  BoxShadow(color: Color(0x40000000), offset: Offset(0, 3)),
                ],
              ),
              child: Text(
                friendName(who),
                style: const TextStyle(fontSize: 17, color: Colors.white),
              ),
            ),
          ),
      ],
    );
  }
}

class _DownArrow extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(p, Paint()..color = const Color(0xFFC98A2A));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
