import '../game/config.dart';
import '../game/econ.dart';
import 'l10n.dart';

/// 게임 콘텐츠(id) → 현재 언어 이름. 화면 코드는 이 함수들만 쓰고 직접 키를 만들지 않는다.

String itemName(ItemDef d) => tr(d.key);

String friendName(String id) => tr('friend.$id.name');
String friendSpecies(String id) => tr('friend.$id.species');
String friendLine(String id) => tr('friend.$id.line');

String decorName(DecorDef d) => tr(d.key);

String areaName(AreaDef a) {
  final base = tr(a.key);
  return a.round <= 1 ? base : tr('area.round', {'name': base, 'n': a.round});
}

String featureName(Feature f) => tr('feature.${f.name}');

String upgradeTitle(UpgradeType t) => tr('upgrade.${t.name}');

/// 0.012 → '1.2' · 0.03 → '3'.
String pct1(double v) =>
    (v * 100).toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');

/// 강화 효과 값만 (짧게): '150초', '×1.10', '8%' … [star] 는 이번 회차에만 남는 옛 부탁 별 몫 (D-443).
String upgradeValue(UpgradeType t, int lv, {double star = 0}) {
  switch (t) {
    case UpgradeType.energyRegen:
      return tr('unit.sec', {'n': Upgrades.energyRegenSeconds(lv).round()});
    case UpgradeType.income:
      return '×${Upgrades.incomeMultiplier(lv).toStringAsFixed(2)}';
    case UpgradeType.autoMerge:
      final i = Upgrades.autoMergeInterval(lv);
      return i == null
          ? tr('upgrade.autoMerge.off')
          : tr('unit.secF', {'n': i.toStringAsFixed(1)});
    case UpgradeType.autoSpawn:
      final i = Upgrades.autoSpawnInterval(lv);
      return i == null
          ? tr('upgrade.autoMerge.off')
          : tr('unit.secF', {'n': i.toStringAsFixed(1)});
    case UpgradeType.spawnLevel:
      return '${((GameConfig.luckySpawnChance + Upgrades.qualityChance(lv)) * 100).toStringAsFixed(1)}%';
    case UpgradeType.orderStars:
      return '+${pct1(Econ.orderStars(lv) + star)}%';
    case UpgradeType.offlineCap:
      final d = Upgrades.offlineCap(lv);
      return d.inMinutes % 60 == 0
          ? tr('unit.hour', {'n': d.inHours})
          : tr('time.hm', {'h': d.inHours, 'm': d.inMinutes % 60});
    case UpgradeType.flowerPower:
    case UpgradeType.snackPower:
    case UpgradeType.teaPower:
    case UpgradeType.stardustPower:
    case UpgradeType.fruitPower:
    case UpgradeType.mochiPower:
      return '×${Upgrades.chainPower(lv).toStringAsFixed(2)}';
    case UpgradeType.basketTier:
      return lvText(1 + lv);
    case UpgradeType.flowerSpark:
    case UpgradeType.snackSpark:
    case UpgradeType.teaSpark:
    case UpgradeType.stardustSpark:
    case UpgradeType.fruitSpark:
    case UpgradeType.mochiSpark:
      return tr('upgrade.spark.value', {
        'g': ((GameConfig.specialGiftChance + Upgrades.sparkGift(lv)) * 100)
            .toStringAsFixed(2),
        'r':
            ((GameConfig.specialRainbowChance + Upgrades.sparkRainbow(lv)) *
                    100)
                .toStringAsFixed(2),
      });
  }
}

/// 강화 한 줄 설명: '[[energy]]회복 150초 → 144초'.
String upgradeLine(
  UpgradeType t,
  int lv, {
  bool maxed = false,
  double star = 0,
}) {
  // 반짝 강화: 두 확률을 한 줄로 (화살표를 붙이면 두 줄로 끊겼다, D-151)
  if (Upgrades.sparkOf(Chain.flower) == t ||
      Upgrades.sparkOf(Chain.snack) == t ||
      Upgrades.sparkOf(Chain.tea) == t ||
      Upgrades.sparkOf(Chain.stardust) == t ||
      Upgrades.sparkOf(Chain.fruit) == t ||
      Upgrades.sparkOf(Chain.mochi) == t) {
    return upgradeValue(t, lv);
  }
  final head = tr('upgrade.${t.name}.short');
  final now = upgradeValue(t, lv, star: star);
  return maxed
      ? '$head $now'
      : '$head $now → ${upgradeValue(t, lv + 1, star: star)}';
}

String buffText(FriendDef f, int level) {
  final v = f.perLevel * Friends.effectiveLevel(level) * 100;
  final s = v.toStringAsFixed(v == v.roundToDouble() ? 0 : 1);
  return tr('buff.${f.buff.name}', {'v': s});
}

String chainName(Chain c) => tr('chain.${c.name}');

String fmtDuration(Duration d) {
  // 딱 떨어지는 시간은 '0분'을 붙이지 않는다 (D-157)
  if (d.inHours > 0 && d.inMinutes % 60 == 0)
    return tr('unit.hour', {'n': d.inHours});
  if (d.inHours > 0)
    return tr('time.hm', {'h': d.inHours, 'm': d.inMinutes % 60});
  // '15분 0초' 대신 '15분' (D-322)
  if (d.inMinutes > 0 && d.inSeconds % 60 == 0)
    return tr('boost.minutes', {'n': d.inMinutes});
  if (d.inMinutes > 0)
    return tr('time.ms', {'m': d.inMinutes, 's': d.inSeconds % 60});
  return tr('time.s', {'s': d.inSeconds});
}
