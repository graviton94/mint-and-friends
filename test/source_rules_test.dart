import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 소스 규칙 (D-139): 글이 잘리거나 '...' 으로 끝나는 화면은 상품에서 금지.
/// 칸이 좁으면 FitLine(조금 줄이고, 더 필요하면 나눔) · FitLine.oneLine · ProseText 를 쓴다.
void main() {
  test('lib/ 에 글 자르기(ellipsis · fade) 없음', () {
    final bad = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (RegExp(r'TextOverflow\.(ellipsis|fade)').hasMatch(lines[i])) {
          bad.add('${f.path}:${i + 1}');
        }
      }
    }
    expect(bad, isEmpty, reason: '글이 잘리는 곳: FitLine 으로 바꿔 주세요');
  });

  // 다이아를 쓰는 곳은 모두 한 번 확인한다 (D-143). 확인 없이 쓰면 바구니를 누르다 뜬 창에서
  // 이어진 누름으로 다이아가 나갈 수 있다. 새 다이아 소비를 만들면 confirmPurchase 를 거치게.
  test('다이아 소비는 모두 확인 창을 거친다', () {
    const spends = [
      'buyEnergyRefill',
      'popBubbleWithGems',
      'buyBoost',
      'buyCoinPack',
      'buySurprise',
      'buyEffect',
      'buySeasonSet',
      'buySpecialSet',
      'buyOutfitSet',
      'buyOutfit(',
      'setStyle',
      'wearOutfit',
      'buyOffer(index',
    ];
    // 이 창 자체가 값을 보여 주고 '열기'를 누르게 하는 확인 창이다
    const ownDialog = ['buyVault'];
    final bad = <String>[];
    for (final f in Directory('lib/ui').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final l = lines[i];
        if (ownDialog.any((m) => l.contains('game.$m('))) continue;
        if (!spends.any((m) => l.contains('game.$m'))) continue;
        final from = i - 40 < 0 ? 0 : i - 40;
        final before = lines.sublist(from, i + 1).join('\n');
        if (before.contains('confirmPurchase') || before.contains('confirm:')) {
          continue;
        }
        bad.add('${f.path}:${i + 1}');
      }
    }
    expect(bad, isEmpty, reason: '확인 없이 다이아를 쓰는 곳');
  });

  // 제목 띠는 GameRibbon 하나만 (D-228): 보상 창이 고정 폭 옛 띠를 따로 그려 긴 제목이 띠 밖으로 넘쳤다.
  test('제목 띠 그림은 frame_box.dart(GameRibbon) 에서만 쓴다', () {
    final bad = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      if (f.path.endsWith('frame_box.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (RegExp(r"'(banner_(gold|green)|ribbon_(mid|tail)_)")
            .hasMatch(lines[i])) {
          bad.add('${f.path}:${i + 1}');
        }
      }
    }
    expect(bad, isEmpty, reason: '제목 띠는 GameRibbon 을 쓰세요');
  });

  // 다이아로 산 상점 물건은 결과 창을 띄운다 (D-228): 추천 아이템 · 계절 효과 · 세트가 효과음만 났다.
  // 칸 열기 · 계절 세트 등은 화면이 바로 바뀌거나 따로 알림이 있어 뺀다.
  test('상점 다이아 구매 뒤에는 결과 창이 뜬다', () {
    final buy = RegExp(
      r'game\.(buySurprise|buyEffect|buySpecialSet|buyOutfitSet|buyOutfit|buyCoinPack|buyEnergyRefill|buyBoost|buyOffer)\(',
    );
    final bad = <String>[];
    for (final f in Directory('lib/ui').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (!buy.hasMatch(lines[i])) continue;
        final after = lines.skip(i).take(16).join('\n');
        if (!after.contains('RewardPopup.show') &&
            !after.contains('_boostBought(')) {
          bad.add('${f.path}:${i + 1}');
        }
      }
    }
    expect(bad, isEmpty, reason: '산 뒤 결과 창(RewardPopup)이 없는 곳');
  });
}
