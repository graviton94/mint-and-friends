import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/tuning.dart';

/// D-128: 구역 순서는 저장본마다 고정. 7장 과수원이 열려도 이미 꾸민 구역은 그대로,
/// 새로 연 과수원은 '다음' 구역으로 끼어든다.
void main() {
  final readyBefore = Garden.ready;
  setUp(() {
    Garden.ready = (_) => true; // 그림이 다 들어온 상태
    Tuning.orchardOpen = false;
    Garden.visited = [];
  });
  tearDown(() {
    Garden.ready = readyBefore;
    Tuning.orchardOpen = false;
    Garden.visited = [];
  });
  List<String> ids(int n) => [for (var i = 0; i < n; i++) Garden.areaAt(i).id];
  GameState make() => GameState(random: Random(1));

  test('닫혀 있으면 예전처럼 6구역 뒤 순환', () {
    expect(ids(8), [
      'yard',
      'pond',
      'greenhouse',
      'starry_hill',
      'seaside',
      'snow_village',
      'yard',
      'pond',
    ]);
    expect(Garden.areaAt(6).round, 2);
  });

  test('열리면 처음 가는 사람은 6구역 다음이 과수원', () {
    Tuning.orchardOpen = true;
    expect(ids(8).sublist(5), ['snow_village', 'orchard', 'yard']);
    expect(Garden.areaAt(6).round, 1);
    expect(Landmarks.idOf(6), 'barn');
    expect(Garden.areaAt(6).decor.first.bringsFriend, 'monggeul');
  });

  test('이미 두 바퀴째인 저장본: 꾸미던 구역은 그대로, 다음이 과수원', () {
    final g = make()..currentArea = 7; // 앞마당 2바퀴 · 연못 2바퀴 꾸미는 중
    final saved = g.toJson()..remove('areaIds'); // 예전 저장본
    Tuning.orchardOpen = true;
    final h = make()..loadJson(saved);
    expect(h.currentArea, 7);
    expect(Garden.areaAt(6).id, 'yard');
    expect(Garden.areaAt(7).id, 'pond');
    expect(Garden.areaAt(7).round, 2);
    expect(Garden.areaAt(8).id, 'orchard');
    expect(Garden.areaAt(8).round, 1);
    expect(Garden.areaAt(9).id, 'greenhouse');
    // 저장하고 다시 불러와도 같은 순서
    final again = make()..loadJson(h.toJson());
    expect(again.currentArea, 7);
    expect([for (var i = 0; i < 10; i++) Garden.areaAt(i).id], ids(10));
    expect(Garden.areaAt(8).id, 'orchard');
  });

  test('과수원을 닫아도(되돌려도) 이미 지나온 과수원은 그대로', () {
    Tuning.orchardOpen = true;
    final g = make()..currentArea = 7;
    final h = make()..loadJson(g.toJson());
    expect(Garden.areaAt(6).id, 'orchard');
    Tuning.orchardOpen = false;
    expect(Garden.areaAt(6).id, 'orchard');
    expect(h.currentArea, 7);
  });
}
