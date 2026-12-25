import 'dart:io';

import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, String> _load(String lang) =>
    L10n.parse(File('assets/i18n/$lang.json').readAsStringSync());

Set<String> _placeholders(String s) =>
    RegExp(r'\{(\w+)\}').allMatches(s).map((m) => m.group(1)!).toSet();

void main() {
  final base = _load(L10n.fallbackLang);

  for (final lang in L10n.supported.keys) {
    test('$lang: 기본 언어와 키·자리표시자가 같다', () {
      final t = _load(lang);
      final missing = base.keys.where((k) => !t.containsKey(k)).toList();
      final extra = t.keys.where((k) => !base.containsKey(k)).toList();
      expect(missing, isEmpty, reason: '빠진 키');
      expect(extra, isEmpty, reason: '기본 언어에 없는 키');
      for (final k in base.keys) {
        expect(
          _placeholders(t[k]!),
          _placeholders(base[k]!),
          reason: '자리표시자 불일치: $k',
        );
      }
    });
  }

  test('모든 콘텐츠 id 에 문구가 있다', () {
    final keys = <String>[
      for (final c in Chain.values)
        for (var l = 1; l <= Chains.maxLevel(c); l++) Chains.item(c, l).key,
      for (final f in Friends.all) ...[
        f.key('name'),
        f.key('species'),
        f.key('line'),
      ],
      for (final a in Garden.areas) ...[a.key, for (final d in a.decor) d.key],
      for (final u in Upgrades.all) ...[u.key, '${u.key}.desc'],
      for (final f in Feature.values) 'feature.${f.name}',
      for (final b in FriendBuff.values) 'buff.${b.name}',
      for (final c in Chain.values) 'chain.${c.name}',
    ];
    final missing = keys.where((k) => !base.containsKey(k)).toList();
    expect(missing, isEmpty);
  });

  test('게임 칸을 판이라고 부르지 않고, 되풀이하던 상투어를 쓰지 않는다 (D-325)', () {
    final board = RegExp(r'(?<![가-힣])판(?![다매사촉])');
    // 안내 · 알림에서 되풀이하던 말 (이야기 · 대사는 제외)
    final stock = RegExp('기다리고 있어요|소문이 있어요|고이 담아');
    final story = RegExp(r'^(story|trip|diary|ep|lore)\.');
    expect([
      for (final e in base.entries)
        if (board.hasMatch(e.value) ||
            (!story.hasMatch(e.key) && stock.hasMatch(e.value)))
          '${e.key}: ${e.value}',
    ], isEmpty);
  });

  test('UI 문구에 이모지 대신 아이콘 토큰만 쓴다', () {
    final emoji = RegExp(
      r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}]',
      unicode: true,
    );
    final token = RegExp(r'\[\[([a-z_0-9:]+)\]\]');
    final known = {
      ...Art.iconFallback.keys,
      'coin',
      'star',
      'basket',
      'lock',
      'bubble',
      'gift',
      'visitor',
    };
    for (final lang in L10n.supported.keys) {
      for (final e in _load(lang).entries) {
        if (e.key.startsWith('item.') ||
            (e.key.startsWith('decor.') &&
                !const {
                  'decor.title',
                  'decor.progress',
                  'decor.done',
                  'decor.areaLocked',
                  'decor.bringsFriend',
                }.contains(e.key)) ||
            e.key.startsWith('friend.') ||
            e.key.startsWith('area.')) {
          continue;
        }
        expect(
          emoji.hasMatch(e.value),
          isFalse,
          reason: '$lang ${e.key}: 이모지 대신 [[토큰]] 사용',
        );
        for (final m in token.allMatches(e.value)) {
          final t = m.group(1)!;
          final ok =
              known.contains(t) ||
              t.startsWith('item:') ||
              t.startsWith('friend:') ||
              t.startsWith('decor:');
          expect(ok, isTrue, reason: '$lang ${e.key}: 알 수 없는 토큰 $t');
        }
      }
    }
  });

  test('tr: 자리표시자 치환과 없는 키 대체', () {
    L10n.instance.debugSetTables(
      'en',
      {'a': 'Hi {n}'},
      fallback: {'a': '안녕 {n}', 'b': '기본'},
    );
    expect(L10n.instance.t('a', {'n': 3}), 'Hi 3');
    expect(L10n.instance.t('b'), '기본');
    expect(L10n.instance.t('zzz'), 'zzz');
  });

  test('한국어 조사: 받침에 따라 이/가 · 을/를 을 고른다', () {
    expect(josa('로즈마리(이)가 놀러 와요'), '로즈마리가 놀러 와요');
    expect(josa('말차(이)가 왔어요'), '말차가 왔어요');
    expect(josa('넛멕(이)가 왔어요'), '넛멕이 왔어요');
    expect(josa('라벤더(을)를 봐요'), '라벤더를 봐요');
    expect(josa('숲(으)로 가요'), '숲으로 가요');
    expect(josa('교실(으)로 가요'), '교실로 가요');
    expect(josa('마당(으)로 가요'), '마당으로 가요');
    expect(josa('연못가(으)로 가요'), '연못가로 가요');
    expect(josa('Mint(이)가'), 'Mint가');
  });
}
