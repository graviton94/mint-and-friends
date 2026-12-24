import '../services/audio_service.dart';
import 'story_talk.dart';

/// 1.3.0 새 이야기 (D-360): 친구 두 번째 이야기의 시작 · 완성과, 다시 찾은 정원의 짧은 장면.
/// 그림은 모두 이미 있는 친구 · 장식 · 아이템 · 아이콘. 키: `ep2:<친구>:<0|3>` · `re:<정원>`.
const String _g = TalkScene.garden;

final List<TalkScene> laterScenes = [
  // ---------------------------------------------------------------- 라벤더의 밤 산책
  const TalkScene(
    key: 'ep2:nabi:0',
    prefix: 'eps2.nabi0',
    titleKey: 'ep2.nabi.t',
    picture: _g,
    area: 'starry_hill',
    speakers: ['nabi', 'nabi', 'bori'],
    focus: {},
    camera: [.26, .77, .62],
    calm: {1},
    set: StageSet(
      pieces: [StagePiece('d:lantern', .13, .49, .20, light: -.2)],
      motes: [.4, .5, .5],
      front: 'berry_bush',
    ),
    cues: {
      0: [(.25, Sfx.coin), (.6, Sfx.coin)],
    },
    stage: [
      // 등 돌린 채 걷다가 들켜서 돌아본다
      [
        StageItem(
          'nabi',
          .42,
          .69,
          .47,
          enter: StageEnter.fade,
          move: StageMove.look,
          face: 'left',
          beats: [
            StageBeat(.9, move: StageMove.jump, face: 'right'),
            StageBeat(1.9, move: StageMove.shy, face: 'left'),
          ],
        ),
      ],
      // 화면이 달 쪽으로 옮겨 가고, 달을 올려다보는 척
      [
        StageItem(
          'nabi',
          .52,
          .69,
          .49,
          face: 'right',
          move: StageMove.nod,
          beats: [StageBeat(2.8, move: StageMove.shy, face: 'left')],
        ),
      ],
      // 민트가 다가와 요리조리 살핀다
      [
        StageItem(
          'bori',
          .27,
          .69,
          .44,
          move: StageMove.look,
          beats: [StageBeat(1.5, move: StageMove.jump, pose: 'wave')],
        ),
        StageItem(
          'nabi',
          .72,
          .69,
          .43,
          face: 'right',
          move: StageMove.shy,
          beats: [StageBeat(1.7, move: StageMove.look, face: 'left')],
        ),
      ],
    ],
    goKey: 'ep2.go',
  ),
  const TalkScene(
    key: 'ep2:nabi:3',
    prefix: 'eps2.nabi3',
    titleKey: 'ep.done',
    picture: _g,
    area: 'starry_hill',
    speakers: ['nabi', 'bori', 'nabi'],
    focus: {},
    camera: [.62, .56, .70],
    calm: {0},
    set: StageSet(
      pieces: [StagePiece('d:camp_tent', .87, .49, .30, light: .05)],
      dusk: [.16, .12, .06],
      motes: [.4, .5, .9],
      front: 'berry_bush',
    ),
    // 방울 소리가 세 번이면 고맙다는 뜻 (편지)
    cues: {
      0: [(.3, Sfx.coin)],
      2: [(1.5, Sfx.coin), (1.85, Sfx.coin), (2.2, Sfx.coin)],
    },
    stage: [
      // 잠든 친구들을 살피다가 → 깜짝, 들켰다
      [
        StageItem(
          'dubu',
          .74,
          .70,
          .42,
          pose: 'sleep',
          enter: StageEnter.fade,
          move: StageMove.sway,
        ),
        StageItem(
          'nabi',
          .30,
          .69,
          .46,
          face: 'right',
          enter: StageEnter.fade,
          move: StageMove.look,
          beats: [
            StageBeat(1.1, move: StageMove.jump, face: 'left'),
            StageBeat(1.9, move: StageMove.shy),
          ],
        ),
      ],
      // 민트가 폴짝 뛰어온다
      [
        StageItem('dubu', .88, .71, .32, pose: 'sleep', move: StageMove.sway),
        StageItem(
          'bori',
          .24,
          .69,
          .45,
          move: StageMove.jump,
          pose: 'happy',
          beats: [StageBeat(1.7, move: StageMove.hop, pose: 'wave')],
        ),
        StageItem('nabi', .59, .69, .42, face: 'away>to', move: StageMove.shy),
      ],
      // 너까지 셋이 나란히: 딸랑 · 딸랑 · 딸랑
      [
        StageItem('dubu', .88, .71, .31, pose: 'sleep', move: StageMove.sway),
        StageItem(
          'bori',
          .17,
          .70,
          .36,
          pose: 'happy',
          beats: [StageBeat(1.5, move: StageMove.hop)],
        ),
        StageItem(
          'nabi',
          .49,
          .69,
          .48,
          face: 'right',
          move: StageMove.shy,
          beats: [StageBeat(1.3, move: StageMove.sway, face: 'left')],
        ),
        StageItem('k:heart', .50, .33, .13, move: StageMove.float, delay: 1.4),
      ],
    ],
    goKey: 'eps.thanks',
  ),
  ..._seconds,
  // ---------------------------------------------------------------- 다시 찾은 정원
  const TalkScene(
    key: 're:starry_hill',
    prefix: 're.starry_hill',
    picture: _g,
    area: 'starry_hill',
    speakers: ['kongtteok', 'danpung', 'kongtteok', 'danpung'],
    focus: {},
    camera: [.34, .62, .5, .70],
    calm: {3},
    set: StageSet(motes: [.4, .5, .5, 1], front: 'berry_bush'),
    cues: {
      0: [(1.55, Sfx.merge3)],
      1: [(.55, Sfx.place)],
    },
    stage: [
      // 하나하나 세다가 → 별 하나가 톡, 어?
      [
        StageItem(
          'kongtteok',
          .31,
          .69,
          .45,
          face: 'right',
          enter: StageEnter.fade,
          move: StageMove.nod,
          beats: [
            StageBeat(1.6, move: StageMove.jump, pose: 'happy'),
            StageBeat(2.4, move: StageMove.look, pose: 'idle'),
          ],
        ),
        StageItem(
          'k:star_jar',
          .80,
          .72,
          .29,
          enter: StageEnter.fade,
          shadow: true,
        ),
        StageItem(
          'i:stardust_04',
          .585,
          .82,
          .14,
          enter: StageEnter.drop,
          delay: 1.05,
        ),
      ],
      // 뒤에서 왁! 페퍼가 폴짝 놀란다
      [
        StageItem(
          'kongtteok',
          .25,
          .69,
          .40,
          beats: [
            StageBeat(.75, move: StageMove.jump),
            StageBeat(1.7, move: StageMove.shy),
          ],
        ),
        StageItem('i:stardust_04', .47, .83, .13),
        StageItem(
          'danpung',
          .73,
          .69,
          .47,
          pose: 'wave>happy',
          move: StageMove.jump,
          beats: [StageBeat(1.9, move: StageMove.laugh)],
        ),
      ],
      // 별을 가리키며 아까워한다
      [
        StageItem(
          'kongtteok',
          .29,
          .69,
          .45,
          move: StageMove.hop,
          pose: 'happy>idle',
          beats: [StageBeat(1.8, move: StageMove.look, pose: 'wave')],
        ),
        StageItem('i:stardust_04', .52, .83, .14, move: StageMove.hop),
        StageItem('danpung', .76, .69, .42, move: StageMove.nod),
      ],
      // 둘러보니 다들 여기 있다
      [
        StageItem(
          'danpung',
          .46,
          .69,
          .49,
          face: 'away>to',
          move: StageMove.shy,
          beats: [StageBeat(1.7, move: StageMove.sway, pose: 'happy')],
        ),
        StageItem(
          'kongtteok',
          .83,
          .70,
          .34,
          move: StageMove.nod,
          pose: 'happy',
        ),
        StageItem(
          'bori',
          .13,
          .70,
          .33,
          move: StageMove.jump,
          pose: 'happy',
          delay: .7,
        ),
        StageItem(
          'i:stardust_04',
          .46,
          .30,
          .13,
          move: StageMove.float,
          shadow: false,
        ),
      ],
    ],
    goKey: 're.go',
  ),
  ..._agains,
];

/// 땅에 선 친구 하나. [b] 는 한 줄 안에서 이어지는 연기.
StageItem _p(
  String id,
  double x,
  double w, {
  StageMove m = .still,
  String pose = 'idle',
  String face = 'to',
  StageEnter enter = .pop,
  double delay = 0,
  double? y,
  bool ripple = false,
  List<StageBeat> b = const [],
}) => StageItem(
  id,
  x,
  y ?? (w < .4 ? .70 : .69),
  w,
  move: m,
  pose: pose,
  face: face,
  enter: enter,
  delay: delay,
  ripple: ripple,
  beats: b,
);

/// 땅에 놓인 작은 것 (아이콘도 그림자가 지게).
StageItem _o(
  String id,
  double x,
  double y,
  double w, {
  StageMove m = .still,
  StageEnter enter = .pop,
  double delay = 0,
  double steam = 0,
}) => StageItem(
  id,
  x,
  y,
  w,
  move: m,
  enter: enter,
  delay: delay,
  steam: steam,
  shadow: true,
);

/// 하늘에 뜬 것.
StageItem _up(String id, double x, double y, double w, {double delay = 0}) =>
    StageItem(id, x, y, w, move: .float, delay: delay);

StageBeat _b(double at, {StageMove? m, String? pose, String? face}) =>
    StageBeat(at, move: m, pose: pose, face: face);

/// 친구 두 번째 이야기의 시작 (0) · 완성 (3).
TalkScene _two(
  String f,
  int part,
  String area, {
  String mate = 'bori',
  required List<double> cam,
  required List<List<StageItem>> stage,
  Set<int> calm = const {},
  StageSet? set,
  Map<int, List<StageCue>> cues = const {},
}) => TalkScene(
  key: 'ep2:$f:$part',
  prefix: 'eps2.$f$part',
  titleKey: part == 0 ? 'ep2.$f.t' : 'ep.done',
  picture: _g,
  area: area,
  speakers: part == 0 ? [f, f, mate] : [f, mate, f],
  focus: const {},
  camera: cam,
  calm: calm,
  set: set,
  cues: cues,
  stage: stage,
  goKey: part == 0 ? 'ep2.go' : 'eps.thanks',
);

/// 다시 찾은 정원.
TalkScene _again(
  String area,
  List<String> who, {
  required List<double> cam,
  required List<List<StageItem>> stage,
  Set<int> calm = const {},
  StageSet? set,
  Map<int, List<StageCue>> cues = const {},
}) => TalkScene(
  key: 're:$area',
  prefix: 're.$area',
  picture: _g,
  area: area,
  speakers: who,
  focus: const {},
  camera: cam,
  calm: calm,
  set: set,
  cues: cues,
  stage: stage,
  goKey: 're.go',
);

final List<TalkScene> _seconds = [
  // ---------------------------------------------------------------- 민트의 꽃길
  _two(
    'bori',
    0,
    'yard',
    mate: 'dubu',
    cam: [.36, .46, .40],
    calm: {1},
    cues: {
      0: [(1.05, Sfx.bubble)],
      1: [(.6, Sfx.bubble), (1.0, Sfx.bubble)],
    },
    stage: [
      // 물뿌리개 옆에서 싹이 쏙 → 깜짝
      [
        _p(
          'bori',
          .31,
          .46,
          m: .look,
          face: 'right',
          b: [_b(1.3, m: .jump, pose: 'happy')],
        ),
        _o('d:watering_can', .80, .73, .29, enter: .fade),
        _o('i:flower_02', .575, .83, .14, enter: .rise, delay: .8),
      ],
      // 흘린 자리마다 하나씩 더
      [
        _p('bori', .30, .46, m: .shy, face: 'right'),
        _o('d:watering_can', .82, .71, .27),
        _o('i:flower_02', .53, .83, .14),
        _o('i:flower_02', .69, .85, .13, enter: .rise, delay: .35),
        _o('i:flower_02', .85, .87, .12, enter: .rise, delay: .75),
      ],
      [
        _p(
          'bori',
          .23,
          .38,
          b: [_b(1.6, m: .hop, pose: 'happy')],
        ),
        _o('i:flower_02', .43, .84, .13),
        _o('i:flower_02', .57, .86, .12),
        _o('i:flower_02', .71, .87, .12),
        _p(
          'dubu',
          .71,
          .47,
          m: .yawn,
          b: [_b(2.1, m: .nod, pose: 'happy')],
        ),
      ],
    ],
  ),
  _two(
    'bori',
    3,
    'yard',
    mate: 'dubu',
    cam: [.52, .44, .56],
    cues: {
      0: [(.7, Sfx.place), (1.0, Sfx.place), (1.3, Sfx.place)],
    },
    stage: [
      [
        _p('bori', .28, .46, m: .jump, pose: 'happy', face: 'right'),
        _o('i:flower_06', .55, .82, .16, enter: .rise, delay: .3),
        _o('i:flower_07', .70, .79, .17, enter: .rise, delay: .5),
        _o('i:flower_11', .86, .76, .19, enter: .rise, delay: .7),
      ],
      [
        _p('bori', .22, .37, pose: 'happy'),
        _o('i:flower_06', .40, .85, .13),
        _o('i:flower_07', .53, .86, .13),
        _o('i:flower_11', .66, .87, .14),
        _p(
          'dubu',
          .71,
          .46,
          m: .nod,
          b: [_b(1.8, pose: 'happy')],
        ),
      ],
      // 꽃길을 앞에 두고 손짓한다
      [
        _p('bori', .44, .48, m: .hop, pose: 'happy>wave'),
        _p('dubu', .82, .35, m: .sway, pose: 'happy'),
        _o('i:flower_06', .13, .83, .15),
        _o('i:flower_07', .28, .87, .15),
        _o('i:flower_11', .62, .87, .16),
        _up('k:heart', .44, .32, .13, delay: 1.1),
      ],
    ],
  ),
  // ---------------------------------------------------------------- 세이지의 생일 약속
  _two(
    'dubu',
    0,
    'yard',
    cam: [.44, .56, .48],
    calm: {1},
    stage: [
      [
        _p(
          'dubu',
          .33,
          .48,
          m: .nod,
          face: 'right',
          b: [_b(1.9, m: .yawn)],
        ),
        _o('k:calendar', .78, .74, .28),
      ],
      // 꾸벅꾸벅 졸다가 화들짝
      [
        _p(
          'dubu',
          .38,
          .48,
          m: .sleepy,
          face: 'right',
          b: [
            _b(2.0, m: .jump),
            _b(2.7, m: .sad),
          ],
        ),
        _o('k:calendar', .81, .74, .25),
      ],
      [
        _p('bori', .27, .44, m: .jump, pose: 'wave>happy'),
        _p(
          'dubu',
          .72,
          .43,
          m: .nod,
          b: [_b(1.7, pose: 'happy')],
        ),
      ],
    ],
  ),
  _two(
    'dubu',
    3,
    'yard',
    cam: [.52, .44, .54],
    set: const StageSet(
      pieces: [StagePiece('d:lantern', .12, .49, .20, light: -.2)],
      dusk: [.20, .23, .27],
      motes: [.4, .5, .7],
      front: 'berry_bush',
    ),
    cues: {
      0: [(.75, Sfx.unlock)],
    },
    stage: [
      [
        _p('dubu', .33, .48, m: .proud, pose: 'happy', face: 'right'),
        _o('i:snack_14', .77, .72, .33, enter: .rise, delay: .4),
      ],
      // 두리번 → 나? → 깔깔
      [
        _p(
          'bori',
          .28,
          .44,
          m: .look,
          b: [
            _b(1.3, m: .jump),
            _b(2.1, m: .laugh, pose: 'happy'),
          ],
        ),
        _o('i:snack_14', .51, .81, .22),
        _p('dubu', .75, .42, m: .nod, pose: 'happy'),
      ],
      // 케이크 앞에서 다 같이 졸려진다
      [
        _p(
          'dubu',
          .47,
          .48,
          m: .yawn,
          b: [_b(2.2, m: .sway, pose: 'sleep')],
        ),
        _p('bori', .14, .35, m: .nod, pose: 'happy'),
        _o('i:snack_14', .83, .75, .27),
        _up('k:heart', .47, .32, .13, delay: 1.1),
      ],
    ],
  ),
  // ---------------------------------------------------------------- 바질의 수영 교실
  _two(
    'kwak',
    0,
    'pond',
    cam: [.42, .52, .46],
    calm: {1},
    cues: {
      0: [(.7, Sfx.splash)],
    },
    stage: [
      [
        _p(
          'kwak',
          .36,
          .46,
          y: .66,
          m: .proud,
          pose: 'happy',
          ripple: true,
          b: [_b(1.7, m: .jump, pose: 'wave')],
        ),
        const StageItem(
          'd:water_lily',
          .79,
          .57,
          .28,
          move: .float,
          ripple: true,
        ),
      ],
      // 둘러봐도 아무도 없다
      [
        _p(
          'kwak',
          .50,
          .47,
          y: .73,
          m: .look,
          b: [_b(1.8, m: .sad)],
        ),
      ],
      [
        _p('bori', .27, .44, y: .73, m: .jump, pose: 'wave>happy'),
        _p(
          'kwak',
          .72,
          .43,
          y: .73,
          b: [_b(1.0, m: .jump, pose: 'happy')],
        ),
      ],
    ],
  ),
  _two(
    'kwak',
    3,
    'pond',
    cam: [.52, .44, .54],
    cues: {
      0: [(.6, Sfx.splash), (1.6, Sfx.splash)],
    },
    stage: [
      [
        _p('kwak', .32, .43, y: .64, m: .proud, pose: 'happy', ripple: true),
        _p('bori', .72, .40, y: .60, m: .float, pose: 'happy', ripple: true),
      ],
      [
        _p(
          'bori',
          .31,
          .44,
          y: .65,
          m: .float,
          pose: 'wave>happy',
          ripple: true,
        ),
        _p(
          'kwak',
          .72,
          .41,
          y: .63,
          m: .float,
          face: 'to',
          ripple: true,
          b: [_b(1.6, m: .shy)],
        ),
      ],
      [
        _p('kwak', .47, .48, y: .73, m: .jump, pose: 'idle>wave'),
        _p('bori', .15, .35, y: .73, m: .nod, pose: 'happy'),
        _up('k:heart', .47, .32, .13, delay: 1.1),
      ],
    ],
  ),
  // ---------------------------------------------------------------- 넛멕의 이름표
  _two(
    'dotori',
    0,
    'greenhouse',
    cam: [.44, .54, .48],
    calm: {1},
    cues: {
      0: [(.75, Sfx.bubble), (1.0, Sfx.bubble), (1.25, Sfx.bubble)],
    },
    stage: [
      [
        _p('dotori', .30, .45, m: .hop, pose: 'wave>happy', face: 'right'),
        _o('i:flower_02', .57, .81, .14, enter: .rise, delay: .3),
        _o('i:flower_02', .72, .78, .14, enter: .rise, delay: .45),
        _o('i:flower_02', .87, .75, .14, enter: .rise, delay: .6),
      ],
      // 이게… 누구였더라
      [
        _p(
          'dotori',
          .32,
          .46,
          m: .look,
          face: 'right',
          b: [_b(1.8, m: .shy, face: 'left')],
        ),
        _o('i:flower_02', .59, .81, .15),
        _o('i:flower_02', .74, .78, .15),
        _o('i:flower_02', .89, .75, .15),
      ],
      [
        _p('bori', .27, .44, m: .jump, pose: 'wave>happy'),
        _p(
          'dotori',
          .72,
          .42,
          m: .nod,
          b: [_b(1.4, m: .hop, pose: 'happy')],
        ),
        _o('i:flower_02', .37, .87, .12),
        _o('i:flower_02', .50, .87, .12),
        _o('i:flower_02', .63, .87, .12),
      ],
    ],
  ),
  _two(
    'dotori',
    3,
    'greenhouse',
    cam: [.50, .56, .52],
    cues: {
      0: [(.9, Sfx.merge3)],
    },
    stage: [
      [
        _p('dotori', .28, .45, m: .hop, pose: 'wave', face: 'right'),
        _o('d:big_tree', .74, .62, .46, enter: .rise, delay: .45),
      ],
      // 이름표를 들여다보다가 → 어?
      [
        _p('dotori', .14, .34, m: .shy, face: 'right'),
        _p(
          'bori',
          .46,
          .43,
          m: .look,
          face: 'right',
          b: [_b(1.5, m: .jump, pose: 'happy')],
        ),
        _o('d:big_tree', .82, .62, .40),
      ],
      [
        _p('bori', .14, .35, m: .nod, pose: 'happy'),
        _p(
          'dotori',
          .46,
          .48,
          m: .proud,
          pose: 'happy',
          b: [_b(1.9, m: .hop, pose: 'wave')],
        ),
        _o('d:big_tree', .84, .63, .36),
        _up('k:heart', .46, .32, .13, delay: 1.1),
      ],
    ],
  ),
  // ---------------------------------------------------------------- 말차의 문밖 손님
  _two(
    'mochi',
    0,
    'greenhouse',
    cam: [.50, .60, .52],
    calm: {1},
    stage: [
      [
        _p('mochi', .33, .47, m: .nod, face: 'right'),
        _o('d:tea_table', .78, .73, .34),
      ],
      // 문 쪽을 내다보면 → 벌써 없다
      [
        _p(
          'mochi',
          .42,
          .48,
          m: .look,
          face: 'right',
          b: [_b(1.9, m: .nod, face: 'left')],
        ),
        _o('d:tea_table', .84, .74, .28),
      ],
      [
        _p(
          'bori',
          .27,
          .44,
          m: .look,
          b: [_b(1.4, m: .jump, pose: 'wave')],
        ),
        _p(
          'mochi',
          .72,
          .43,
          m: .nod,
          b: [_b(1.7, pose: 'happy')],
        ),
      ],
    ],
  ),
  _two(
    'mochi',
    3,
    'greenhouse',
    mate: 'nabi',
    cam: [.58, .50, .56],
    stage: [
      // 라벤더가 슬그머니 들어온다
      [
        _p('mochi', .29, .46, m: .nod, pose: 'happy', face: 'right'),
        _o('i:tea_06', .54, .83, .15, enter: .fade, steam: .5),
        _p(
          'nabi',
          .78,
          .42,
          m: .look,
          delay: .7,
          b: [_b(2.0, m: .shy)],
        ),
      ],
      [
        _p('mochi', .21, .37, m: .nod),
        _o('i:tea_06', .41, .85, .14, steam: .5),
        _p(
          'nabi',
          .67,
          .47,
          m: .shy,
          face: 'right',
          b: [_b(2.0, m: .look, face: 'left')],
        ),
      ],
      [
        _p('mochi', .44, .48, m: .nod, pose: 'happy>idle'),
        _p('nabi', .82, .35, m: .sway, pose: 'happy'),
        _o('i:tea_06', .14, .82, .17, delay: .5, steam: .5),
        _o('i:tea_06', .64, .87, .13, steam: .5),
        _up('k:heart', .44, .32, .13, delay: 1.3),
      ],
    ],
  ),
  // ---------------------------------------------------------------- 시나몬의 깜짝 작전
  _two(
    'danpung',
    0,
    'starry_hill',
    cam: [.40, .52, .46],
    calm: {1},
    cues: {
      0: [(.9, Sfx.place)],
    },
    stage: [
      // 민트는 눈만 끔뻑
      [
        _p(
          'bori',
          .74,
          .40,
          enter: .fade,
          b: [_b(2.0, m: .nod)],
        ),
        _p(
          'danpung',
          .32,
          .47,
          m: .jump,
          pose: 'wave',
          b: [_b(1.8, m: .look, pose: 'idle')],
        ),
      ],
      [
        _p('danpung', .44, .49, m: .sad, face: 'away>to'),
        _p('bori', .84, .33, m: .nod),
      ],
      [
        _p('bori', .28, .45, m: .laugh, pose: 'happy>wave'),
        _p(
          'danpung',
          .73,
          .43,
          m: .shy,
          b: [_b(1.8, m: .jump, pose: 'happy')],
        ),
      ],
    ],
  ),
  _two(
    'danpung',
    3,
    'starry_hill',
    cam: [.56, .50, .60],
    calm: {0},
    set: const StageSet(
      pieces: [StagePiece('d:camp_tent', .86, .49, .30, light: .05)],
      motes: [.4, .5, .9],
      front: 'berry_bush',
    ),
    cues: {
      1: [(.55, Sfx.place), (.75, Sfx.place), (1.0, Sfx.merge3)],
    },
    stage: [
      // 아무도 없다: 이쪽저쪽 두리번
      [
        _p(
          'danpung',
          .42,
          .48,
          m: .look,
          face: 'right',
          b: [
            _b(1.2, face: 'left'),
            _b(2.0, m: .sad, face: 'right'),
          ],
        ),
      ],
      // 양쪽에서 한꺼번에 왁!
      [
        _p('bori', .21, .42, m: .jump, pose: 'happy'),
        _p(
          'danpung',
          .52,
          .42,
          b: [
            _b(.7, m: .jump),
            _b(1.6, m: .shy, pose: 'happy'),
          ],
        ),
        _p('kongtteok', .83, .36, m: .jump, pose: 'happy'),
      ],
      [
        _p('bori', .15, .35, m: .laugh, pose: 'happy'),
        _p('danpung', .49, .48, m: .jump, pose: 'happy>wave'),
        _p('kongtteok', .84, .34, m: .laugh, pose: 'happy'),
        _up('k:heart', .49, .30, .13, delay: 1.1),
      ],
    ],
  ),
  // ---------------------------------------------------------------- 페퍼의 언덕 너머
  _two(
    'kongtteok',
    0,
    'yard',
    cam: [.60, .66, .60],
    calm: {1},
    stage: [
      [
        _p('kongtteok', .33, .43, m: .hop, pose: 'wave>happy', face: 'right'),
        _o('k:trip', .77, .75, .27),
      ],
      [
        _p('kongtteok', .40, .44, m: .sad, face: 'left'),
        _o('k:trip', .80, .75, .25),
      ],
      [
        _p('bori', .27, .44, m: .jump, pose: 'wave>happy'),
        _p(
          'kongtteok',
          .73,
          .40,
          b: [_b(1.4, m: .proud, pose: 'happy')],
        ),
        _o('k:trip', .50, .84, .17),
      ],
    ],
  ),
  _two(
    'kongtteok',
    3,
    'starry_hill',
    cam: [.58, .66, .74],
    // 언덕 저 아래로 정원이 조그맣게 보인다
    set: const StageSet(
      pieces: [
        StagePiece('d:big_tree', .59, .345, .085),
        StagePiece('d:hut', .69, .35, .10),
        StagePiece('d:fountain', .79, .355, .065),
        StagePiece('d:glasshouse', .885, .345, .09),
      ],
      motes: [.4, .5, .6],
      front: 'berry_bush',
    ),
    stage: [
      [
        _p(
          'kongtteok',
          .35,
          .45,
          m: .jump,
          pose: 'happy',
          b: [_b(1.8, m: .proud, pose: 'wave')],
        ),
        _o('k:trip', .77, .77, .24),
      ],
      // 민트가 뒤쪽을 가리키고 → 페퍼가 돌아선다
      [
        _p('bori', .30, .44, m: .hop, pose: 'wave'),
        _p(
          'kongtteok',
          .73,
          .41,
          face: 'left',
          b: [
            _b(1.3, m: .look, face: 'right'),
            _b(2.1, m: .jump, pose: 'happy'),
          ],
        ),
      ],
      [
        _p('bori', .15, .35, m: .nod, pose: 'happy'),
        _p('kongtteok', .48, .46, m: .hop, pose: 'happy>wave'),
        _o('k:trip', .82, .79, .2),
        _up('k:heart', .48, .34, .13, delay: 1.1),
      ],
    ],
  ),
  // ---------------------------------------------------------------- 로즈마리의 답장
  _two(
    'bogeul',
    0,
    'seaside',
    cam: [.30, .38, .34],
    cues: {
      0: [(.7, Sfx.splash)],
      1: [(.5, Sfx.open)],
    },
    stage: [
      // 편지가 물결을 타고 밀려온다
      [
        _p('bogeul', .31, .46, m: .hop, pose: 'happy', face: 'right'),
        _o('k:letter', .75, .78, .24, enter: .slide, delay: .3),
      ],
      // 봉투에서 그림엽서가 나온다
      [
        _p('bogeul', .32, .47, m: .look, face: 'right'),
        _o('k:postcard', .76, .73, .33, enter: .rise, delay: .3),
      ],
      [
        _p(
          'bori',
          .27,
          .44,
          m: .look,
          b: [_b(1.5, m: .jump, pose: 'happy')],
        ),
        _p('bogeul', .73, .43, m: .nod, pose: 'happy'),
        _o('k:postcard', .50, .84, .2),
      ],
    ],
  ),
  _two(
    'bogeul',
    3,
    'yard',
    cam: [.40, .34, .44],
    stage: [
      // 그림엽서와 진짜 언덕을 나란히
      [
        _p('bogeul', .31, .47, m: .hop, pose: 'happy', face: 'right'),
        _up('k:postcard', .75, .40, .34),
      ],
      [
        _p(
          'bori',
          .29,
          .45,
          m: .look,
          face: 'right',
          b: [_b(1.2, m: .jump, pose: 'happy')],
        ),
        _up('k:postcard', .52, .32, .26),
        _p('bogeul', .75, .41, m: .nod, pose: 'happy'),
      ],
      [
        _p('bori', .15, .35, m: .jump, pose: 'happy'),
        _p('bogeul', .48, .48, m: .sway, pose: 'happy>wave'),
        _o('k:postcard', .83, .77, .24),
        _up('k:heart', .48, .32, .13, delay: 1.1),
      ],
    ],
  ),
  // ---------------------------------------------------------------- 바닐라의 초대장
  _two(
    'pposong',
    0,
    'snow_village',
    cam: [.42, .50, .46],
    calm: {0, 1},
    cues: {
      1: [(.5, Sfx.place), (.75, Sfx.place), (1.0, Sfx.place)],
    },
    stage: [
      [
        _p('pposong', .33, .44, m: .shy, face: 'right'),
        _o('d:cocoa_stand', .77, .67, .40, enter: .fade),
      ],
      // 쓴 초대장이 한 장, 두 장, 세 장
      [
        _p(
          'pposong',
          .33,
          .45,
          m: .shy,
          face: 'right',
          b: [_b(1.8, m: .sad, face: 'left')],
        ),
        _o('k:invite', .64, .81, .16, delay: .2),
        _o('k:invite', .79, .77, .16, delay: .4),
        _o('k:invite', .87, .85, .16, delay: .6),
      ],
      [
        _p('bori', .27, .44, m: .jump, pose: 'wave>happy'),
        _p(
          'pposong',
          .73,
          .41,
          m: .shy,
          b: [_b(1.6, m: .nod, pose: 'happy')],
        ),
        _o('k:invite', .50, .84, .15),
      ],
    ],
  ),
  _two(
    'pposong',
    3,
    'snow_village',
    cam: [.46, .42, .52],
    stage: [
      [
        _p('pposong', .32, .45, m: .jump, pose: 'wave>happy', face: 'right'),
        _o('d:cocoa_stand', .77, .66, .42, enter: .fade),
      ],
      [
        _p('bori', .20, .39, m: .jump, pose: 'happy'),
        _p('pposong', .52, .42, m: .shy, face: 'left'),
        _p('dubu', .82, .35, m: .nod, pose: 'happy'),
      ],
      // 마지막 한 장을 이쪽으로
      [
        _p('bori', .13, .33, m: .sway, pose: 'happy'),
        _p(
          'pposong',
          .45,
          .46,
          m: .shy,
          b: [_b(1.7, m: .nod, pose: 'happy')],
        ),
        const StageItem(
          'k:invite',
          .73,
          .56,
          .2,
          move: .float,
          enter: .fade,
          shadow: false,
          keys: [
            StageKey(.5, -.2, .1, op: 0, size: .4),
            StageKey(.7, -.18, .08, size: .5),
            StageKey(1.5, 0, 0, size: 1.15),
          ],
        ),
      ],
    ],
  ),
  // ---------------------------------------------------------------- 캐모마일의 울타리
  _two(
    'monggeul',
    0,
    'yard',
    cam: [.0, .04, .08],
    calm: {1},
    stage: [
      [_p('monggeul', .52, .48, m: .nod, face: 'left')],
      [
        _p(
          'monggeul',
          .48,
          .49,
          m: .look,
          face: 'left',
          b: [_b(1.8, m: .nod, face: 'right')],
        ),
      ],
      [
        _p('bori', .27, .44, m: .jump, pose: 'wave>happy'),
        _p('monggeul', .73, .44, m: .nod, pose: 'idle>happy'),
      ],
    ],
  ),
  _two(
    'monggeul',
    3,
    'yard',
    cam: [.0, .0, .0],
    stage: [
      // 하얀 울타리 앞에 꽃이 환하다
      [
        _p('monggeul', .58, .48, m: .nod, pose: 'happy', face: 'left'),
        _o('i:flower_06', .14, .80, .17, enter: .rise, delay: .3),
        _o('i:flower_07', .30, .84, .17, enter: .rise, delay: .5),
      ],
      // 울타리 쪽을 살피다가 → 저기!
      [
        _p('monggeul', .78, .40, m: .nod, face: 'left'),
        _p(
          'bori',
          .38,
          .45,
          m: .look,
          face: 'left',
          b: [_b(1.5, m: .jump, pose: 'wave')],
        ),
      ],
      [
        _p('monggeul', .53, .49, m: .nod, pose: 'happy>wave'),
        _p('bori', .19, .36, m: .hop, pose: 'happy'),
        _up('k:heart', .53, .32, .13, delay: 1.1),
      ],
    ],
  ),
  // ---------------------------------------------------------------- 타임의 마지막 등불
  _two(
    'bangul',
    0,
    'mushroom_forest',
    cam: [.40, .48, .44],
    calm: {1},
    set: const StageSet(
      pieces: [StagePiece('d:acorn_lamp', .84, .52, .34, light: -.16)],
      motes: [.3, .4, .5],
      front: 'berry_bush',
    ),
    stage: [
      [_p('bangul', .36, .48, m: .hop, pose: 'wave>happy', face: 'right')],
      [
        _p(
          'bangul',
          .42,
          .49,
          m: .look,
          face: 'left',
          b: [_b(1.7, m: .sad, face: 'right')],
        ),
      ],
      [
        _p('bori', .27, .44, m: .jump, pose: 'wave>happy'),
        _p('bangul', .72, .44, m: .nod, pose: 'idle>happy'),
      ],
    ],
  ),
  _two(
    'bangul',
    3,
    'yard',
    cam: [.94, .90, .96],
    // 해 질 녘 정원 길목. 마지막 줄에서 더 어두워지고 등불이 더 환해 보인다
    set: const StageSet(
      pieces: [StagePiece('d:acorn_lamp', .84, .50, .36, light: -.16)],
      dusk: [.22, .26, .32],
      motes: [.4, .5, .9],
      front: 'berry_bush',
    ),
    cues: {
      0: [(.8, Sfx.merge3)],
    },
    stage: [
      [_p('bangul', .36, .48, m: .hop, pose: 'happy>wave', face: 'right')],
      [
        _p('bori', .28, .44, m: .jump, pose: 'happy', face: 'right'),
        _p('bangul', .66, .42, m: .nod, pose: 'happy'),
      ],
      [
        _p('bori', .14, .35, m: .sway, pose: 'happy'),
        _p('bangul', .47, .49, m: .nod, pose: 'happy>wave'),
        _up('k:heart', .47, .31, .13, delay: 1.1),
      ],
    ],
  ),
  // ---------------------------------------------------------------- 레몬밤의 첫 배달
  _two(
    'porong',
    0,
    'cloud_garden',
    cam: [.44, .54, .48],
    calm: {1},
    stage: [
      [
        _p('porong', .32, .45, m: .hop, pose: 'wave>happy', face: 'right'),
        _o('k:letter', .57, .84, .15),
        _o('d:weather_vane', .82, .67, .32, enter: .fade),
      ],
      // 편지가 엉뚱한 쪽으로 날아간다
      [
        _p(
          'porong',
          .46,
          .46,
          face: 'right',
          b: [
            _b(.8, m: .jump, face: 'left'),
            _b(1.9, m: .sad),
          ],
        ),
        const StageItem(
          'k:letter',
          .66,
          .56,
          .17,
          enter: .fade,
          shadow: false,
          keys: [
            StageKey(.3, 0, 0),
            StageKey(1.1, -.2, -.22, turn: -.2),
            StageKey(2.2, -.95, -.3, turn: -.9),
          ],
        ),
        _o('d:weather_vane', .86, .67, .28),
      ],
      [
        _p('bori', .27, .44, m: .jump, pose: 'wave>happy'),
        _p(
          'porong',
          .72,
          .42,
          m: .nod,
          b: [_b(1.5, m: .hop, pose: 'happy')],
        ),
      ],
    ],
  ),
  _two(
    'porong',
    3,
    'cloud_garden',
    cam: [.52, .48, .56],
    cues: {
      0: [(.7, Sfx.place)],
    },
    stage: [
      [
        _p('porong', .32, .46, m: .jump, pose: 'happy', face: 'right'),
        _o('k:letter', .57, .84, .16),
        _o('d:mailbox', .82, .69, .32, enter: .fade),
      ],
      // 받는 사람을 들여다보다가 → 어?
      [
        _p(
          'bori',
          .29,
          .45,
          m: .bow,
          face: 'right',
          b: [
            _b(1.3, m: .jump),
            _b(1.9, m: .hop, pose: 'happy'),
          ],
        ),
        _o('k:letter', .53, .82, .19),
        _p('porong', .76, .41, m: .shy, face: 'right'),
      ],
      // 편지가 이쪽으로 다가온다
      [
        _p('bori', .13, .33, m: .nod, pose: 'happy'),
        _p(
          'porong',
          .44,
          .47,
          m: .shy,
          face: 'away>to',
          b: [_b(1.8, m: .nod, pose: 'happy')],
        ),
        const StageItem(
          'k:letter',
          .75,
          .52,
          .24,
          move: .float,
          enter: .fade,
          shadow: false,
          keys: [
            StageKey(.5, -.2, .14, op: 0, size: .4),
            StageKey(.7, -.18, .12, size: .5),
            StageKey(1.6, 0, 0, size: 1.15),
          ],
        ),
      ],
    ],
  ),
  // ---------------------------------------------------------------- 진저의 차 이름
  _two(
    'danbi',
    0,
    'bamboo_garden',
    mate: 'mochi',
    cam: [.46, .56, .50],
    stage: [
      [
        _p('danbi', .32, .47, m: .proud, pose: 'happy', face: 'right'),
        _o('d:tea_set', .78, .74, .34, enter: .fade, steam: .5),
      ],
      [
        _p(
          'danbi',
          .36,
          .48,
          m: .laugh,
          pose: 'happy>idle',
          b: [_b(1.9, m: .shy)],
        ),
        _o('d:tea_set', .82, .74, .30, steam: .5),
      ],
      [
        _p('mochi', .28, .46, m: .nod, pose: 'idle>happy'),
        _o('i:tea_06', .50, .85, .16, steam: .5),
        _p('danbi', .73, .43, m: .nod, pose: 'happy'),
      ],
    ],
  ),
  _two(
    'danbi',
    3,
    'bamboo_garden',
    mate: 'mochi',
    cam: [.52, .46, .56],
    cues: {
      0: [(.8, Sfx.merge3)],
    },
    stage: [
      [
        _p('danbi', .32, .48, m: .jump, pose: 'happy>wave', face: 'right'),
        _o('i:tea_06', .76, .74, .28, enter: .rise, delay: .4, steam: .8),
      ],
      [
        _p('mochi', .29, .46, m: .nod, pose: 'idle>happy'),
        _o('i:tea_06', .51, .85, .17, steam: .6),
        _p('danbi', .74, .42, m: .laugh, pose: 'happy'),
      ],
      // 네 잔도 하나
      [
        _p('mochi', .14, .36, m: .nod, pose: 'happy'),
        _p('danbi', .47, .48, m: .proud, pose: 'wave>happy'),
        _o('i:tea_06', .81, .80, .20, delay: .6, steam: .7),
        _up('k:heart', .81, .40, .13, delay: 1.3),
      ],
    ],
  ),
  // ---------------------------------------------------------------- 히비스커스의 별점
  _two(
    'malang',
    0,
    'candy_village',
    cam: [.44, .54, .48],
    calm: {1},
    stage: [
      [
        _p('malang', .33, .47, m: .hop, pose: 'wave>happy', face: 'right'),
        _o('i:snack_06', .76, .78, .24),
      ],
      [
        _p('malang', .42, .48, m: .shy, face: 'right'),
        _up('i:stardust_04', .77, .38, .18),
      ],
      [
        _p('bori', .27, .44, m: .jump, pose: 'wave>happy'),
        _o('i:snack_06', .50, .85, .16),
        _p(
          'malang',
          .73,
          .43,
          m: .nod,
          b: [_b(1.4, m: .hop, pose: 'happy')],
        ),
      ],
    ],
  ),
  _two(
    'malang',
    3,
    'candy_village',
    cam: [.52, .46, .56],
    calm: {2},
    cues: {
      0: [(.7, Sfx.place), (.9, Sfx.place), (1.1, Sfx.place)],
      1: [
        (1.1, Sfx.merge2),
        (1.35, Sfx.merge2),
        (1.6, Sfx.merge3),
        (1.85, Sfx.merge3),
        (2.1, Sfx.merge4),
      ],
    },
    stage: [
      [
        _p(
          'malang',
          .31,
          .47,
          m: .jump,
          pose: 'happy',
          face: 'right',
          b: [_b(1.9, m: .shy, pose: 'idle')],
        ),
        _o('i:snack_06', .62, .83, .17, delay: .3),
        _o('i:snack_07', .77, .78, .18, delay: .5),
        _o('i:snack_08', .89, .84, .17, delay: .7),
      ],
      // 별이 하나씩 다섯 개
      [
        _p(
          'bori',
          .29,
          .45,
          m: .nod,
          b: [_b(1.0, m: .hop, pose: 'wave')],
        ),
        _p(
          'malang',
          .74,
          .43,
          m: .look,
          b: [_b(2.2, m: .jump, pose: 'happy')],
        ),
        for (final (i, (x, y)) in const [
          (.15, .30),
          (.32, .24),
          (.50, .21),
          (.68, .24),
          (.85, .30),
        ].indexed)
          _up('i:stardust_04', x, y, .13, delay: .8 + i * .25),
      ],
      [
        _p('bori', .14, .35, m: .laugh, pose: 'happy'),
        _p(
          'malang',
          .49,
          .49,
          m: .shy,
          face: 'away>to',
          b: [_b(1.7, m: .laugh, pose: 'happy')],
        ),
        for (final (x, y) in const [
          (.15, .30),
          (.32, .24),
          (.50, .21),
          (.68, .24),
          (.85, .30),
        ])
          _up('i:stardust_04', x, y, .13),
      ],
    ],
  ),
  // ---------------------------------------------------------------- 루이보스의 비밀
  _two(
    'dalong',
    0,
    'hot_spring',
    mate: 'nabi',
    cam: [.44, .54, .48],
    calm: {1},
    stage: [
      [
        _p('dalong', .33, .47, m: .jump, pose: 'wave>happy', face: 'right'),
        _o('d:steam_rocks', .79, .75, .31, enter: .fade, steam: .6),
      ],
      // 누가 듣나 이쪽저쪽 살핀다
      [
        _p(
          'dalong',
          .40,
          .48,
          m: .look,
          face: 'left',
          b: [
            _b(1.0, face: 'right'),
            _b(1.9, m: .shy, face: 'left'),
          ],
        ),
        _o('d:steam_rocks', .82, .75, .29, steam: .6),
      ],
      [
        _p(
          'nabi',
          .27,
          .44,
          m: .look,
          b: [_b(1.7, m: .nod)],
        ),
        _p(
          'dalong',
          .60,
          .42,
          m: .nod,
          b: [_b(1.6, m: .hop, pose: 'happy')],
        ),
        _o('d:steam_rocks', .87, .77, .23, steam: .5),
      ],
    ],
  ),
  _two(
    'dalong',
    3,
    'hot_spring',
    mate: 'nabi',
    cam: [.52, .46, .56],
    cues: {
      0: [(.7, Sfx.unlock)],
    },
    stage: [
      [
        _p('dalong', .30, .47, m: .jump, pose: 'happy>wave', face: 'right'),
        _o('i:snack_14', .59, .82, .19, delay: .5),
        _o('d:fireworks', .81, .67, .36, enter: .rise, delay: .3),
      ],
      [
        _p(
          'nabi',
          .28,
          .45,
          m: .nod,
          b: [_b(1.8, m: .shy, face: 'left')],
        ),
        _o('i:snack_14', .51, .84, .19),
        _p('dalong', .75, .43, m: .proud, pose: 'happy'),
      ],
      [
        _p('nabi', .15, .35, m: .sway, pose: 'happy'),
        _p('dalong', .49, .48, m: .laugh, pose: 'happy>wave'),
        _p('bori', .84, .34, m: .jump, pose: 'happy'),
        _up('k:party', .49, .30, .15, delay: 1.0),
      ],
    ],
  ),
];

final List<TalkScene> _agains = [
  _again(
    'yard',
    ['bori', 'dubu', 'bori'],
    cam: [.0, .06, .04],
    calm: {1},
    cues: {
      0: [(1.15, Sfx.bubble)],
    },
    stage: [
      // 울타리 앞을 지나다가 → 어?
      [
        _p(
          'bori',
          .60,
          .46,
          m: .look,
          face: 'left',
          b: [_b(1.5, m: .jump, pose: 'happy')],
        ),
        _o('i:flower_06', .23, .79, .19, enter: .rise, delay: .8),
      ],
      [
        _o('i:flower_06', .13, .82, .16),
        _p('bori', .33, .38, b: [_b(1.7, m: .jump)]),
        _p(
          'dubu',
          .74,
          .46,
          m: .yawn,
          b: [_b(2.0, m: .nod)],
        ),
      ],
      // 모르는 척
      [
        _o('i:flower_06', .15, .82, .17),
        _p(
          'bori',
          .46,
          .48,
          m: .shy,
          face: 'away>to',
          b: [_b(1.9, m: .laugh, pose: 'happy')],
        ),
        _p('dubu', .84, .35, m: .nod, pose: 'happy'),
      ],
    ],
  ),
  _again(
    'pond',
    ['kwak', 'nabi', 'kwak'],
    cam: [.46, .52, .48],
    calm: {2},
    cues: {
      0: [(1.1, Sfx.splash)],
    },
    stage: [
      [
        _p(
          'kwak',
          .30,
          .46,
          y: .73,
          m: .hop,
          pose: 'happy>wave',
          face: 'right',
        ),
        const StageItem(
          'd:water_lily',
          .60,
          .47,
          .23,
          move: .float,
          enter: .fade,
          ripple: true,
        ),
        const StageItem(
          'd:water_lily',
          .78,
          .60,
          .27,
          move: .float,
          enter: .rise,
          delay: .8,
          ripple: true,
        ),
      ],
      [
        _p('kwak', .24, .38, y: .73, b: [_b(1.8, m: .jump)]),
        const StageItem(
          'd:water_lily',
          .36,
          .43,
          .2,
          move: .float,
          ripple: true,
        ),
        const StageItem(
          'd:water_lily',
          .56,
          .47,
          .22,
          move: .float,
          ripple: true,
        ),
        _p(
          'nabi',
          .70,
          .45,
          y: .73,
          m: .look,
          b: [_b(1.9, m: .nod, pose: 'happy')],
        ),
      ],
      [
        _p(
          'kwak',
          .45,
          .48,
          y: .73,
          m: .shy,
          face: 'away>to',
          b: [_b(1.9, m: .nod, pose: 'happy')],
        ),
        const StageItem(
          'd:water_lily',
          .20,
          .43,
          .2,
          move: .float,
          ripple: true,
        ),
        const StageItem(
          'd:water_lily',
          .40,
          .40,
          .2,
          move: .float,
          ripple: true,
        ),
        _p('nabi', .84, .35, y: .73, m: .sway, pose: 'happy'),
      ],
    ],
  ),
  _again(
    'greenhouse',
    ['dotori', 'mochi', 'dotori'],
    cam: [.46, .52, .48],
    cues: {
      0: [
        (.7, Sfx.bubble),
        (.9, Sfx.bubble),
        (1.1, Sfx.bubble),
        (1.3, Sfx.bubble),
      ],
    },
    stage: [
      [
        _p(
          'dotori',
          .28,
          .45,
          m: .look,
          face: 'right',
          b: [_b(1.5, m: .jump, pose: 'happy')],
        ),
        for (final (i, (x, y)) in const [
          (.52, .84),
          (.65, .81),
          (.78, .78),
          (.90, .75),
        ].indexed)
          _o('i:flower_02', x, y, .13, enter: .rise, delay: .3 + i * .2),
      ],
      [
        _p('dotori', .23, .38, m: .shy),
        for (final x in const [.38, .50, .62, .74])
          _o('i:flower_02', x, .87, .11),
        _p('mochi', .70, .46, m: .nod, pose: 'idle>happy'),
      ],
      [
        _p(
          'dotori',
          .46,
          .48,
          m: .shy,
          face: 'away>to',
          b: [_b(1.7, m: .laugh, pose: 'happy')],
        ),
        for (final x in const [.12, .24, .70, .82])
          _o('i:flower_02', x, .87, .11),
        _p('mochi', .84, .36, m: .nod, pose: 'happy'),
      ],
    ],
  ),
  _again(
    'seaside',
    ['bogeul', 'bori', 'bogeul'],
    cam: [.26, .32, .28],
    cues: {
      2: [(.9, Sfx.splash)],
    },
    stage: [
      [
        _p('bogeul', .30, .46, m: .hop, pose: 'happy', face: 'right'),
        _o('d:sandcastle', .75, .69, .42, enter: .fade),
      ],
      [
        _p('bogeul', .16, .36, m: .nod, pose: 'happy'),
        _p(
          'bori',
          .48,
          .43,
          m: .look,
          face: 'right',
          b: [_b(1.3, m: .jump, pose: 'happy')],
        ),
        _o('d:sandcastle', .83, .71, .33),
      ],
      [
        _p('bori', .13, .34, m: .hop, pose: 'happy'),
        _p('bogeul', .45, .47, m: .sway, pose: 'happy>wave'),
        _o('d:sandcastle', .82, .71, .34),
      ],
    ],
  ),
  _again(
    'snow_village',
    ['bori', 'pposong', 'nabi', 'pposong'],
    cam: [.44, .50, .46, .54],
    calm: {1},
    stage: [
      [
        _p(
          'bori',
          .30,
          .45,
          m: .look,
          face: 'right',
          b: [_b(1.2, m: .jump, pose: 'happy')],
        ),
        _o('d:snowman', .76, .66, .42, enter: .fade),
      ],
      [
        _p('bori', .15, .35, pose: 'happy'),
        _p('pposong', .47, .43, m: .shy, face: 'away>to'),
        _o('d:snowman', .83, .67, .34),
      ],
      [
        _p(
          'nabi',
          .22,
          .42,
          m: .look,
          b: [_b(1.7, m: .nod, pose: 'happy')],
        ),
        _p('pposong', .54, .41, m: .nod),
        _o('d:snowman', .84, .68, .30),
      ],
      [
        _p('nabi', .14, .34, m: .sway, pose: 'happy'),
        _p('pposong', .46, .46, m: .jump, pose: 'happy>wave'),
        _o('d:snowman', .83, .67, .34),
      ],
    ],
  ),
  _again(
    'orchard',
    ['monggeul', 'bori', 'monggeul'],
    cam: [.42, .50, .46],
    stage: [
      [
        _p('monggeul', .30, .47, m: .nod, face: 'right'),
        _o('d:apple_tree', .75, .61, .46, enter: .fade),
      ],
      [
        _p('monggeul', .16, .36, m: .nod, pose: 'happy'),
        _p(
          'bori',
          .48,
          .43,
          m: .look,
          face: 'right',
          b: [_b(1.6, m: .jump)],
        ),
        _o('d:apple_tree', .83, .62, .38),
      ],
      [
        _p('bori', .13, .34, m: .hop, pose: 'happy'),
        _p('monggeul', .45, .48, m: .nod, pose: 'happy'),
        _o('d:apple_tree', .83, .61, .40),
      ],
    ],
  ),
  _again(
    'mushroom_forest',
    ['bangul', 'bori', 'bangul'],
    cam: [.40, .48, .44],
    set: const StageSet(
      pieces: [StagePiece('d:fairy_ring', .72, .50, .42, light: 0)],
      dusk: [.06],
      motes: [.4, .8, 1],
      front: 'berry_bush',
    ),
    cues: {
      1: [(.9, Sfx.merge3)],
    },
    stage: [
      [
        _p(
          'bangul',
          .34,
          .48,
          m: .look,
          face: 'right',
          b: [_b(1.6, m: .jump, pose: 'happy')],
        ),
      ],
      [
        _p('bori', .28, .45, m: .hop, pose: 'wave>happy', face: 'right'),
        _p('bangul', .74, .43, m: .look, pose: 'happy'),
      ],
      [
        _p('bori', .15, .35, m: .sway, pose: 'happy'),
        _p('bangul', .49, .49, m: .nod, pose: 'happy>wave'),
      ],
    ],
  ),
  _again(
    'cloud_garden',
    ['porong', 'kwak', 'porong'],
    cam: [.46, .52, .48],
    stage: [
      [
        _p('porong', .33, .46, m: .proud, pose: 'happy>wave', face: 'right'),
        _o('d:weather_vane', .80, .66, .36, enter: .fade),
      ],
      [
        _p(
          'kwak',
          .28,
          .45,
          m: .look,
          b: [_b(1.6, m: .nod)],
        ),
        _p('porong', .72, .43, m: .shy),
      ],
      [
        _p('kwak', .15, .35, m: .hop, pose: 'happy'),
        _p(
          'porong',
          .47,
          .47,
          m: .shy,
          b: [_b(1.6, m: .jump, pose: 'happy')],
        ),
        _o('d:weather_vane', .84, .67, .30),
      ],
    ],
  ),
  _again(
    'bamboo_garden',
    ['mochi', 'danbi', 'mochi', 'danbi'],
    cam: [.46, .52, .48, .54],
    stage: [
      // 찻잔이 하나, 둘, 셋, 넷
      [
        _p(
          'mochi',
          .27,
          .46,
          m: .look,
          face: 'right',
          b: [_b(1.7, m: .nod)],
        ),
        for (final (i, (x, y)) in const [
          (.53, .84),
          (.67, .81),
          (.80, .84),
          (.91, .80),
        ].indexed)
          _o('i:tea_06', x, y, .15, delay: .2 + i * .22, steam: .5),
      ],
      [
        _p('mochi', .21, .38, m: .nod),
        for (final x in const [.38, .51, .64, .77])
          _o('i:tea_06', x, .87, .12, steam: .4),
        _p('danbi', .69, .46, m: .proud, pose: 'happy'),
      ],
      [
        _p('mochi', .28, .46, m: .nod, pose: 'happy'),
        for (final x in const [.38, .51, .64, .77])
          _o('i:tea_06', x, .87, .12, steam: .4),
        _p('danbi', .74, .42, m: .shy, face: 'right'),
      ],
      [
        _p('mochi', .15, .36, m: .nod, pose: 'happy'),
        _p(
          'danbi',
          .48,
          .48,
          m: .shy,
          face: 'away>to',
          b: [_b(1.8, m: .laugh, pose: 'happy')],
        ),
        for (final x in const [.30, .66, .78, .90])
          _o('i:tea_06', x, .87, .12, steam: .4),
      ],
    ],
  ),
  _again(
    'candy_village',
    ['malang', 'dubu', 'malang'],
    cam: [.44, .52, .48],
    cues: {
      2: [
        for (var i = 0; i < 10; i++)
          (.9 + i * .12, i < 5 ? Sfx.merge2 : Sfx.merge3),
      ],
    },
    stage: [
      [
        _p(
          'malang',
          .45,
          .48,
          m: .look,
          face: 'right',
          b: [
            _b(1.2, face: 'left'),
            _b(1.9, m: .jump),
          ],
        ),
      ],
      [
        _p('malang', .24, .38, m: .look),
        _p(
          'dubu',
          .68,
          .47,
          m: .yawn,
          b: [_b(2.0, m: .nod, pose: 'happy')],
        ),
      ],
      // 별 열 개
      [
        _p('malang', .36, .47, m: .jump, pose: 'happy>wave'),
        _p(
          'dubu',
          .80,
          .39,
          m: .shy,
          b: [_b(1.8, m: .nod, pose: 'happy')],
        ),
        for (var i = 0; i < 10; i++)
          _up(
            'i:stardust_04',
            .14 + (i % 5) * .18,
            i < 5 ? .22 : .31,
            .11,
            delay: .6 + i * .12,
          ),
      ],
    ],
  ),
  _again(
    'hot_spring',
    ['dalong', 'bori', 'dalong'],
    cam: [.46, .52, .48],
    stage: [
      [
        _p('dalong', .31, .47, m: .jump, pose: 'wave>happy', face: 'right'),
        _o('d:wash_buckets', .78, .74, .36, enter: .fade),
      ],
      [
        _p(
          'bori',
          .28,
          .44,
          m: .look,
          b: [_b(1.6, m: .jump)],
        ),
        _o('d:wash_buckets', .51, .83, .21),
        _p('dalong', .74, .43, m: .nod),
      ],
      [
        _p('bori', .14, .35, m: .laugh, pose: 'happy'),
        _p(
          'dalong',
          .47,
          .48,
          m: .shy,
          face: 'away>to',
          b: [_b(1.9, m: .laugh, pose: 'happy')],
        ),
        _o('d:wash_buckets', .83, .75, .29),
      ],
    ],
  ),
];
