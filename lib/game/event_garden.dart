// 이벤트 정원 (D-240): 그달 이벤트에만 꾸미는 정원. 메인 화면 정원 창에서 다른 구역처럼 넘겨 보고
// 별로 장식 8개를 놓는다. 구역 번호와 따로 E-01, E-02 … 로 관리 (구역 번호 자리는 1000 + n).
// 순환 구역 밖이라 재단장해도, 달이 지나도 그대로 남는다 (놓은 장식 · 매력 · 완성 카드).
import 'config.dart';
import 'event_pass.dart';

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
  /// 장식 값 (별). 구역 진행과 상관없이 같다: 하루 별 약 120 (보통 유저) 기준 하루 한 개쯤,
  /// 합 1040 ≈ 8~9일치. 그만큼 본 구역 진도가 살짝 늦춰진다.
  static const List<int> costs = [60, 80, 100, 120, 140, 160, 180, 200];

  /// 정원 창 구역 번호의 시작 (E-01 = 1001).
  static const int viewBase = 1000;
  static bool isView(int area) => area > viewBase;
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
      ('pool', 0.50, 0.60),
      ('tea', 0.27, 0.68),
      ('yuzu', 0.72, 0.68),
      ('snowbunny', 0.13, 0.86),
      ('lantern', 0.88, 0.52),
      ('bamboo', 0.12, 0.60),
      ('bench', 0.45, 0.88),
      ('camellia', 0.76, 0.90),
    ]),
  ];

  /// 배경 · 장식 그림이 모두 들어왔는지 (Art.init 이 연결). 그림이 없으면 정원을 열지 않는다.
  static bool Function(EventGardenDef g) ready = (_) => true;

  static EventGardenDef? of(String event) =>
      all.where((g) => g.event == event).firstOrNull;

  static EventGardenDef? forEvent(EventDef? d) => d == null ? null : of(d.id);
}
