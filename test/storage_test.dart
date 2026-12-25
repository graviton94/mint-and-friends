import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';

/// 보관함은 없어졌다 (창 D-017, 남은 코드 D-401). 옛 저장에 맡겨 둔 것만 잃지 않으면 된다.
void main() {
  Map<String, dynamic> old(GameState g, List<Item?> kept) =>
      (jsonDecode(g.encode()) as Map<String, dynamic>)
        ..['store'] = [for (final it in kept) it?.toJson()];

  test('옛 저장의 보관함 아이템은 판으로 돌아오고, 산 칸 수만큼 보관 칸이 열린다', () {
    final j = old(GameState(), [Item(901, Chain.flower, 5), null, null]);
    final h = GameState()..load(jsonEncode(j));
    expect(h.storage.every((it) => it == null), isTrue);
    expect(h.storage.length, Storage.startSlots);
    expect(h.vaultOwned.length, 1);
    expect(
      h.board.any((x) => x?.chain == Chain.flower && x?.level == 5),
      isTrue,
    );
  });

  test('판이 가득하면 아이템을 들고 있다가 빈칸이 생기면 꺼낸다', () {
    final g = GameState();
    var id = 100;
    for (var i = 0; i < g.board.length; i++) {
      if (g.isCellOpen(i)) g.board[i] = Item(id++, Chain.snack, 1);
    }
    final h = GameState()
      ..load(jsonEncode(old(g, [Item(902, Chain.flower, 6), null])));
    bool out() => h.board.any((x) => x?.chain == Chain.flower && x?.level == 6);
    expect(out(), isFalse);
    expect(h.storage.where((it) => it != null).length, 1);
    h.board[h.board.indexWhere((x) => x != null)] = null;
    h.tick(1);
    expect(out(), isTrue);
    expect(h.storage.every((it) => it == null), isTrue);
  });
}
