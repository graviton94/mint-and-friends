// 정원 완성 = 장식 8개 + 랜드마크 (D-394).
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';

void main() {
  final readyBefore = Garden.ready;
  setUp(() {
    Garden.ready = (_) => true;
    Garden.visited = [];
  });
  tearDown(() => Garden.ready = readyBefore);
  GameState at(int area, {int? best, int placed = 0}) => GameState()
    ..tutorial = 99
    ..level = 60
    ..currentArea = area
    ..areaBest = best ?? area
    ..stars = 1 << 30
    ..placed = {for (var i = 0; i < placed; i++) i};
  Map<String, dynamic> copy(GameState g) =>
      jsonDecode(jsonEncode(g.toJson())) as Map<String, dynamic>;
  GameState load(Map<String, dynamic> j) => GameState()..loadJson(j);

  test('장식 8개만으로는 완성이 아니고, 랜드마크를 세우면 완성', () async {
    final g = at(1, placed: 7);
    final seen = <GameEvent>[];
    final sub = g.events.listen(seen.add);
    expect((g.areaBuilt(1), g.areaTotal(1)), (7, 9));
    expect(g.canBuildLandmark(1), isFalse);
    g.placeDecor(7);
    await Future<void>.delayed(Duration.zero);
    expect(g.landmarkDue, isTrue);
    expect(g.areaFull, isFalse);
    expect(g.canBuildPath, isFalse);
    expect(seen.whereType<AreaCompletedEvent>(), isEmpty);
    expect(seen.whereType<LandmarkDueEvent>(), hasLength(1));
    // 꾸미기 단추 · 손 힌트가 다음 살 것으로 랜드마크를 가리킨다
    expect(g.nextDecorCost, g.landmarkBuildStars(1));
    expect(g.buildLandmark(1), isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(g.areaFull, isTrue);
    expect((g.areaBuilt(1), g.areaTotal(1)), (9, 9));
    expect(seen.whereType<LandmarkEvent>().single.finishes, isTrue);
    expect(seen.whereType<AreaCompletedEvent>().single.first, isTrue);
    expect(g.diaryFound, contains(1));
    expect(g.buildPath(), isTrue);
    await sub.cancel();
  });

  test('랜드마크가 이미 있으면 (재단장 뒤) 장식 8개에서 바로 완성', () async {
    final g = at(1, best: 4, placed: 7)..landmarks[1] = 6;
    final seen = <GameEvent>[];
    final sub = g.events.listen(seen.add);
    expect((g.areaBuilt(1), g.areaTotal(1)), (8, 9));
    g.placeDecor(7);
    await Future<void>.delayed(Duration.zero);
    expect(seen.whereType<AreaCompletedEvent>(), hasLength(1));
    expect(seen.whereType<LandmarkDueEvent>(), isEmpty);
    await sub.cancel();
  });

  test('이 규칙 전에 이미 완성한 정원은 랜드마크가 없어도 그대로 완성', () {
    final old = copy(at(2, placed: 8))..remove('lmRule');
    final g = load(old);
    expect(g.areaFull, isTrue);
    expect((g.areaBuilt(2), g.areaTotal(2)), (8, 8));
    // 다시 저장하고 불러와도
    final h = load(copy(g));
    expect(h.areaFull, isTrue);
    // 원하면 세울 수 있고, 완성 축하가 또 나오지는 않는다
    expect(h.canBuildLandmark(2), isTrue);
    expect(h.buildPath(), isTrue);
    expect(h.bareArea, isNull);
    // 다음 정원부터는 새 규칙
    expect(h.areaTotal(3), 9);
  });

  test('새 규칙으로 저장한 정원은 불러와도 랜드마크가 남아 있다', () {
    final g = load(copy(at(2, placed: 8)));
    expect(g.landmarkDue, isTrue);
    expect(g.areaFull, isFalse);
  });

  test('꾸미다 만 예전 저장은 새 규칙을 따른다', () {
    final g = load(copy(at(2, placed: 5))..remove('lmRule'));
    expect(g.areaTotal(2), 9);
    for (var i = 5; i < 8; i++) {
      g.placeDecor(i);
    }
    expect(g.landmarkDue, isTrue);
  });

  test('랜드마크 없이 재단장한 정원은 끝낸 정원이 아니다: 첫 완성 이야기가 남는다', () {
    GardenSnap snap(bool? f) => GardenSnap(
      run: 1,
      areas: 3,
      placed: const [0, 1, 2, 3, 4, 5, 6, 7],
      finished: f,
      day: '2026-12-25',
      styles: const {},
    );
    GardenSnap again(GardenSnap s) =>
        GardenSnap.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map);
    expect(again(snap(false)).done, isFalse);
    expect(again(snap(true)).done, isTrue);
    expect(again(snap(null)).done, isTrue); // 예전 기록
  });

  test('앞 회차에 와 본 정원은 랜드마크도 장식처럼 싸다', () {
    final g = at(1, best: 4, placed: 8);
    final full = g.landmarkBuildStars(1);
    g.renewCount = 2;
    expect(g.revisitArea, isTrue);
    expect(g.landmarkBuildStars(1), (full * Renewal.revisitDecorCost).round());
  });

  test('첫 정원의 랜드마크는 가장 싼 장식 값', () {
    expect(at(0).landmarkBuildStars(0), Garden.decorCost(0, 0));
  });
}
