// 이벤트 정원 (D-240): 그달 이벤트에만 꾸미는 정원. 메인 화면 정원 창에서 다른 구역처럼 넘겨 보고
// 별로 장식 8개를 놓는다. 구역 번호와 따로 E-01, E-02 … 로 관리 (구역 번호 자리는 1000 + n).
// 순환 구역 밖이라 재단장해도, 달이 지나도 그대로 남는다 (놓은 장식 · 매력 · 완성 카드).
import 'dart:math';

import 'config.dart';
import 'event_pass.dart';
import 'tuning.dart';

class EventGardenDef {
  final String event; // EventDef.id
  /// 장식 8개: id (그림 `assets/art/decor/ev_<event>_<id>.webp` · 문구 `evg.decor.<id>`), 자리 (씬 0~1).
  final List<(String, double, double)> decor;

  /// 친구들이 걸어 다니는 눈밭 (씬 0~1).
  final List<WalkZone> walk;
  const EventGardenDef(
    this.event,
    this.decor, {
    this.walk = const [WalkZone(0.12, 0.48, 0.85, 0.92)],
  });

  String get id => 'ev_$event';

  /// 이벤트 정원 번호 (E-01 …): 구역 번호와 따로.
  int get number => EventGardens.all.indexOf(this) + 1;
  String get code => 'E-${number.toString().padLeft(2, '0')}';

  /// 정원 창 · 정원 씬이 쓰는 구역 번호 (1000 + n). 일반 구역 번호와 겹치지 않는다.
  int get view => EventGardens.viewBase + number;

  /// 정원 씬이 그리는 구역 모양: 그림 경로는 일반 구역과 같은 규칙
  /// (`areas/ev_<event>_bg` · `decor/ev_<event>_<id>` · `icons/area_ev_<event>`).
  AreaDef get area => AreaDef(id, '', 0xFFE9E4F5, 0xFFF4F2FA, [
    for (final d in decor) DecorDef('${id}_${d.$1}', '', d.$2, d.$3),
  ], walk: walk);
  String decorArt(int i) => 'assets/art/decor/${id}_${decor[i].$1}.webp';
  String get background => 'assets/art/areas/${id}_bg.webp';
}

class EventGardens {
  /// 장식 값 = 기준(유저의 하루 별 수입) × [step] → 누구나 하루 하나 넘게, 일주일 안에 완성 (D-355 → D-472, 사용자 결정).
  /// 그만큼 본 구역 진도가 조용히 늦춰진다. 다음 장식 값은 앞 장식을 놓을 때의 별 수입으로 정하고, 그 뒤로는 내려가기만 한다.
  static const int count = 8;

  /// 장식 하나가 하루 별 수입의 몇 배인가 (D-472: 0.8 → 0.6, 원격 `event_share`).
  static double get step => Tuning.eventShare;

  /// 이벤트 정원이 하루 별 수입을 붙잡는 몫 (D-432). 처음 온 사람은 엿새 동안 본 정원이 멈춰 있어 절반,
  /// 6회차부터는 본 정원이 새로 열리기를 기다리며 별이 쌓이기만 해서 1.75배 (열흘 남짓 꾸민다).
  static double shareOf(int run) => run <= 1
      ? 2 / 3
      : run < Renewal.fadeRun
      ? 1
      : 1.75;

  /// 기준 하한 · 상한 (막 시작한 유저 · 튀는 날 대비).
  static const int baseMin = 80, baseMax = 200000;

  /// 본 정원에 쓰려고 모아 둔 별이 많으면 그 절반을 다음 장식 값에 얹는다 (D-355): 하루 수입의 몇 배를
  /// 들고 시작한 유저도 하루 이틀 만에 끝나지 않게. 두세 개 놓으면 모아 둔 별이 줄어 보통 값이 된다.
  static const double savedShare = 0.5;

  /// 하루 수입만큼은 누구나 들고 있으니 얹지 않는다 (D-464): 첫 장식만 유난히 비싸 보이던 것.
  static int baseOf(int dailyStars, {int saved = 0}) =>
      (dailyStars + max(0, saved - dailyStars) * savedShare / step)
          .round()
          .clamp(baseMin, baseMax);

  /// 본 정원 다음 장식의 몇 배로 맞추나 (D-475): 조금 싸 보이게.
  static const double underHome = 0.9;

  /// 장식 값 (5 단위). 몇 번째든 같다.
  static int costAt(int base) => max(5, (base * step / 5).round() * 5);

  /// 정원 창 구역 번호의 시작 (E-01 = 1001).
  static const int viewBase = 1000;
  static bool isView(int area) => area > viewBase && area < viewBase + 1000;
  static EventGardenDef? byView(int area) {
    final i = area - viewBase - 1;
    return i >= 0 && i < all.length ? all[i] : null;
  }

  /// 장식 하나마다 코인 보상 (정원 매력). 8개 = +4%.
  static const double charm = 0.005;

  /// 이 레벨부터 들어간다 (이벤트와 같이).
  static const int minLevel = 3;

  static const List<EventGardenDef> all = [
    EventGardenDef('onsen', [
      // 부탁 든 친구 셋은 x 0.18 · 0.5 · 0.82 에 서고 말풍선이 그 위를 덮는다 → 장식은 그 사이 줄(0.34 · 0.66)과
      // 앞줄에. 앞줄 양 끝은 왼쪽 · 오른쪽 아래 칸(이벤트 · 저금통)에 가리지 않게 안쪽으로
      ('pool', 0.50, 0.86),
      ('tea', 0.35, 0.68),
      ('yuzu', 0.65, 0.68),
      ('snowbunny', 0.73, 0.89),
      ('lantern', 0.34, 0.48),
      ('bamboo', 0.66, 0.48),
      ('bench', 0.27, 0.89),
      ('camellia', 0.09, 0.78),
    ]),
    // 2월 코코아 겨울 카페 (E-02, D-245): 자리는 온천과 같은 규칙. 그림이 들어오면 열린다
    EventGardenDef('cocoa', [
      ('stand', 0.50, 0.86),
      ('table', 0.35, 0.68),
      ('marsh', 0.65, 0.68),
      ('snowman', 0.73, 0.89),
      ('lamp', 0.34, 0.48),
      ('heart', 0.66, 0.48),
      ('bench', 0.27, 0.89),
      ('cookies', 0.09, 0.78),
    ]),
    // 3월 첫 꽃봉오리 소풍 (E-03, D-383): 자리는 온천과 같은 규칙. 그림(발주 1043 ~ 1045)이 들어오면 열린다
    EventGardenDef('bloom', [
      ('tree', 0.50, 0.86),
      ('mat', 0.35, 0.68),
      ('buds', 0.65, 0.68),
      ('honey', 0.73, 0.89),
      ('pinwheel', 0.09, 0.78),
      ('tea', 0.27, 0.89),
      ('arch', 0.34, 0.48),
      ('lamp', 0.66, 0.48),
    ]),
    // 4월 비 온 뒤 연못 음악회 (E-04)
    EventGardenDef('rain', [
      ('stage', 0.50, 0.86),
      ('xylo', 0.35, 0.68),
      ('horn', 0.65, 0.68),
      ('boots', 0.73, 0.89),
      ('bells', 0.09, 0.78),
      ('umbrella', 0.27, 0.89),
      ('barrel', 0.34, 0.48),
      ('frog', 0.66, 0.48),
    ]),
    // 5월 초록빛 온실 정원사 (E-05)
    EventGardenDef('leafy', [
      ('potting', 0.50, 0.86),
      ('seedbox', 0.35, 0.68),
      ('sprinkler', 0.65, 0.68),
      ('basket', 0.73, 0.89),
      ('ladder', 0.09, 0.78),
      ('topiary', 0.27, 0.89),
      ('fern', 0.34, 0.48),
      ('peas', 0.66, 0.48),
    ]),
    // 6월 구름 위 무지개 산책 (E-06)
    EventGardenDef('rainbow', [
      ('puddle', 0.50, 0.86),
      ('cushions', 0.35, 0.68),
      ('bubbles', 0.65, 0.68),
      ('hydrangea', 0.73, 0.89),
      ('harp', 0.09, 0.78),
      ('steps', 0.27, 0.89),
      ('balloon', 0.34, 0.48),
      ('slide', 0.66, 0.48),
    ]),
    EventGardenDef('beach', [
      ('juicebar', 0.5, 0.86),
      ('pool', 0.35, 0.68),
      ('hammock', 0.65, 0.68),
      ('melon', 0.73, 0.89),
      ('shipbell', 0.09, 0.78),
      ('tidepool', 0.27, 0.89),
      ('bottle', 0.34, 0.48),
      ('chest', 0.66, 0.48),
    ]),
    EventGardenDef('meteor', [
      ('dome', 0.5, 0.86),
      ('blanket', 0.35, 0.68),
      ('globe', 0.65, 0.68),
      ('books', 0.73, 0.89),
      ('wishtree', 0.09, 0.78),
      ('firefly', 0.27, 0.89),
      ('orrery', 0.34, 0.48),
      ('starstone', 0.66, 0.48),
    ]),
    EventGardenDef('moon', [
      ('pavilion', 0.5, 0.86),
      ('mortar', 0.35, 0.68),
      ('brazier', 0.65, 0.68),
      ('songpyeon', 0.73, 0.89),
      ('pampas', 0.09, 0.78),
      ('jars', 0.27, 0.89),
      ('persimmon', 0.34, 0.48),
      ('screen', 0.66, 0.48),
    ]),
    EventGardenDef('harvest', [
      ('wagon', 0.5, 0.86),
      ('trophy', 0.35, 0.68),
      ('oven', 0.65, 0.68),
      ('bobbing', 0.73, 0.89),
      ('pumpkins', 0.09, 0.78),
      ('hay', 0.27, 0.89),
      ('bunting', 0.34, 0.48),
      ('jam', 0.66, 0.48),
    ]),
    EventGardenDef('camp', [
      ('camper', 0.5, 0.86),
      ('stove', 0.35, 0.68),
      ('sweetpotato', 0.65, 0.68),
      ('backpack', 0.73, 0.89),
      ('lamps', 0.09, 0.78),
      ('leaves', 0.27, 0.89),
      ('quilt', 0.34, 0.48),
      ('firewood', 0.66, 0.48),
    ]),
    EventGardenDef('snowfest', [
      ('arch', 0.5, 0.86),
      ('fireplace', 0.35, 0.68),
      ('punch', 0.65, 0.68),
      ('gifts', 0.73, 0.89),
      ('wreath', 0.09, 0.78),
      ('train', 0.27, 0.89),
      ('bells', 0.34, 0.48),
      ('icestar', 0.66, 0.48),
    ]),
  ];

  /// 배경 · 장식 그림이 모두 들어왔는지 (Art.init 이 연결). 그림이 없으면 정원을 열지 않는다.
  static bool Function(EventGardenDef g) ready = (_) => true;

  static EventGardenDef? of(String event) =>
      all.where((g) => g.event == event).firstOrNull;

  static EventGardenDef? forEvent(EventDef? d) => d == null ? null : of(d.id);
}
