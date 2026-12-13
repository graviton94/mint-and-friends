// 친구 사진 카드 (D-239): 친구 × 옷 × 배경 × 등급 × 효과. 모을수록 효과가 쌓인다.
// 확률로 나오는 것은 출석 도장 7개 · 재단장 선물뿐 (무료). 결제 묶음에 넣는 카드는 미리 정해 보여 준다 (확률 없음).
import 'dart:math';

import 'config.dart';

/// 카드 등급: 일반 · 반짝 · 황금 · 무지개.
enum CardGrade { normal, shiny, gold, rainbow }

/// 카드 효과. 기존 효과 자리(꾸밈 세트 효과와 같은 곳)에 더해진다.
enum CardEffect {
  coins, // 코인 보상 +%
  energyRegen, // 에너지 회복 속도 +%
  energyCap, // 에너지 최대치 +n
  offline, // 방치 수입 한도 +분
  lucky, // 행운(바구니 한 단계 위) +%p
  orderStars, // 별 부탁 별 +%
  visitorCoins, // 손님 코인 +%
  sparkle, // 반짝 아이템 확률 +%p
}

class PhotoCard {
  final String friend;
  final String look; // '' = 기본 옷, 아니면 의상 id
  final String bg; // 구역 id (또는 이벤트 정원 id)
  final CardGrade grade;
  final CardEffect effect;
  const PhotoCard(this.friend, this.look, this.bg, this.grade, this.effect);

  /// 저장 · 겹침 판단 키. 다섯 가지가 모두 같아야 같은 카드 (×n).
  String get key => '$friend|$look|$bg|${grade.index}|${effect.index}';

  static PhotoCard? parse(String k) {
    final p = k.split('|');
    if (p.length != 5) return null;
    final g = int.tryParse(p[3]) ?? -1;
    final e = int.tryParse(p[4]) ?? -1;
    if (g < 0 || g >= CardGrade.values.length) return null;
    if (e < 0 || e >= CardEffect.values.length) return null;
    return PhotoCard(
      p[0],
      p[1],
      p[2],
      CardGrade.values[g],
      CardEffect.values[e],
    );
  }

  /// 같은 장면(친구 · 옷 · 배경)인지: 도감에서 '모은 장면' 수를 셀 때.
  String get scene => '$friend|$look|$bg';

  double get value => PhotoCards.amount(effect, grade);
}

class PhotoCards {
  /// 등급 확률 (출석 · 재단장 무료 카드만). 합 100.
  static const List<int> gradeWeights = [62, 28, 9, 1];

  /// 일반 카드가 이만큼 이어지면 다음은 반짝 이상.
  static const int pity = 4;

  /// 효과 크기: [효과][등급]. 코인 등 퍼센트는 0.001 = 0.1%.
  static const Map<CardEffect, List<double>> table = {
    CardEffect.coins: [0.001, 0.002, 0.005, 0.012],
    CardEffect.energyRegen: [0.002, 0.004, 0.01, 0.025],
    CardEffect.energyCap: [1, 2, 4, 10],
    CardEffect.offline: [2, 4, 10, 25],
    CardEffect.lucky: [0.0005, 0.001, 0.0025, 0.006],
    CardEffect.orderStars: [0.002, 0.004, 0.01, 0.025],
    CardEffect.visitorCoins: [0.004, 0.008, 0.02, 0.05],
    CardEffect.sparkle: [0.0005, 0.001, 0.0025, 0.006],
  };

  static double amount(CardEffect e, CardGrade g) => table[e]![g.index];

  /// 카드 장면이 될 수 있는 배경: 그림이 있는 구역.
  static List<String> backgrounds() => [
    for (final a in Garden.areas)
      if (Garden.ready(a)) a.id,
  ];

  /// 무료 카드 하나 뽑기. [looks] 는 친구마다 그림이 있는 옷 목록 ('' 포함),
  /// [normalStreak] 는 지금까지 이어진 일반 카드 수 (보장용).
  static PhotoCard roll(
    Random rng,
    Map<String, List<String>> looks,
    List<String> bgs, {
    int normalStreak = 0,
  }) {
    final friends = looks.keys.toList();
    final f = friends[rng.nextInt(friends.length)];
    final ls = looks[f]!;
    final look = ls[rng.nextInt(ls.length)];
    final bg = bgs[rng.nextInt(bgs.length)];
    var g = _pick(rng, gradeWeights);
    if (normalStreak >= pity - 1 && g == 0) g = 1;
    final e = CardEffect.values[rng.nextInt(CardEffect.values.length)];
    return PhotoCard(f, look, bg, CardGrade.values[g], e);
  }

  static int _pick(Random rng, List<int> w) {
    var r = rng.nextInt(w.fold(0, (a, b) => a + b));
    for (var i = 0; i < w.length; i++) {
      if (r < w[i]) return i;
      r -= w[i];
    }
    return 0;
  }

  /// 모은 카드(키 → 장 수)의 효과 합계 (상한 없음: 모을수록 계속 쌓인다).
  static Map<CardEffect, double> totals(Map<String, int> owned) {
    final t = <CardEffect, double>{};
    for (final e in owned.entries) {
      final c = PhotoCard.parse(e.key);
      if (c == null) continue;
      t[c.effect] = (t[c.effect] ?? 0) + c.value * e.value;
    }
    return t;
  }
}
