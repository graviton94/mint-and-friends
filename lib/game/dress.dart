// 화면 꾸미기 (D-446): 배경 · 보드 세트, 아이콘 테두리, 오래 가꾼 사람만 받는 친구 옷.
// 사고팔지 않는다. 레벨 · 재단장 · 부탁 수 · 친구 레벨이 조건에 닿으면 저절로 받고, 게임 수치는 바꾸지 않는다.

enum DressKind { set, ring, outfit }

/// 무엇이 얼마가 되면 받는지: 논 날 · 레벨 · 재단장 횟수 · 지금까지 들어준 부탁 · 옷 주인의 친구 레벨.
enum DressBy { days, level, renew, orders, friend }

class DressDef {
  const DressDef(this.kind, this.id, this.by, this.need, {this.friend = ''});
  final DressKind kind;

  /// 세트 · 테두리 · 옷 id (그림 이름과 같다).
  final String id;
  final DressBy by;
  final int need;

  /// 옷이면 그 옷을 입는 친구.
  final String friend;

  String get key =>
      kind == DressKind.outfit ? 'outfit:$friend:$id' : '${kind.name}:$id';
  String get nameKey =>
      kind == DressKind.outfit ? 'outfit.$id' : 'dress.${kind.name}.$id';
  String get needKey => 'dress.by.${by.name}';
}

class Dress {
  /// 콘텐츠가 뜸해지는 사이사이에 하나씩 오게 놓았다 (docs/BALANCE.md '화면 꾸미기').
  static const List<DressDef> all = [
    // 배경 · 보드 세트
    welcome, // 둘째 날, 메뉴를 소개하며
    DressDef(DressKind.set, 'wood', DressBy.level, 35),
    DressDef(DressKind.set, 'pond', DressBy.orders, 3000),
    DressDef(DressKind.set, 'candy', DressBy.orders, 5000),
    DressDef(DressKind.set, 'beach', DressBy.renew, 9),
    DressDef(DressKind.set, 'night', DressBy.renew, 11),
    DressDef(DressKind.set, 'autumn', DressBy.renew, 12),
    DressDef(DressKind.set, 'snow', DressBy.orders, 12000),
    // 아이콘 테두리
    DressDef(DressKind.ring, 'sprout', DressBy.level, 10),
    DressDef(DressKind.ring, 'vine', DressBy.level, 20),
    DressDef(DressKind.ring, 'blossom', DressBy.level, 28),
    DressDef(DressKind.ring, 'sea', DressBy.level, 40),
    DressDef(DressKind.ring, 'candy', DressBy.level, 50),
    DressDef(DressKind.ring, 'night', DressBy.level, 58),
    DressDef(DressKind.ring, 'autumn', DressBy.level, 65),
    DressDef(DressKind.ring, 'snow', DressBy.level, 72),
    DressDef(DressKind.ring, 'crown', DressBy.level, 80),
    // 친구 옷
    DressDef(DressKind.outfit, 'cheer', DressBy.renew, 4, friend: 'kongtteok'),
    DressDef(DressKind.outfit, 'magic', DressBy.level, 55, friend: 'danpung'),
    DressDef(
      DressKind.outfit,
      'lantern',
      DressBy.level,
      60,
      friend: 'monggeul',
    ),
    DressDef(DressKind.outfit, 'guide', DressBy.level, 70, friend: 'bangul'),
    DressDef(DressKind.outfit, 'wind', DressBy.level, 75, friend: 'porong'),
    DressDef(DressKind.outfit, 'lab', DressBy.friend, 35, friend: 'danbi'),
    DressDef(DressKind.outfit, 'parade', DressBy.friend, 40, friend: 'malang'),
    DressDef(DressKind.outfit, 'news', DressBy.friend, 45, friend: 'dalong'),
  ];

  /// 둘째 날 메뉴가 열리며 받는 첫 세트 (D-447). 창으로 소개하고 쪽지에는 넣지 않는다.
  static const DressDef welcome = DressDef(
    DressKind.set,
    'flower',
    DressBy.days,
    2,
  );

  static List<DressDef> of(DressKind k) => [
    for (final d in all)
      if (d.kind == k) d,
  ];

  static DressDef? byKey(String key) =>
      all.where((d) => d.key == key).firstOrNull;

  /// 이 옷이 꾸미기 선물이면 그 조건.
  static DressDef? outfit(String friend, String id) =>
      byKey('outfit:$friend:$id');

  /// 공개 프로필의 아이콘 글(24자까지)에 테두리를 한 글자로 붙인다. 예전 앱은 테두리 없이 읽는다.
  static const Map<String, String> ringCode = {
    'sprout': 's',
    'vine': 'v',
    'blossom': 'b',
    'sea': 'w',
    'candy': 'c',
    'night': 'n',
    'autumn': 'a',
    'snow': 'i',
    'crown': 'k',
  };
  static String? ringOf(String? code) => ringCode.entries
      .where((e) => e.value == code)
      .map((e) => e.key)
      .firstOrNull;
}
