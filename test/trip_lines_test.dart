import 'dart:convert';
import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/game/trips.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/widgets/prose_text.dart';
import 'package:mint_and_friends/ui/trip_ui.dart';

/// D-303 여행 대사: 친구 16명 × 여행지 12곳 · 상황 · 옷이 6개 언어 모두 있고,
/// 말풍선 · 일기 폭에서 ① 문장마다 줄바꿈 ② 꼬리 한 낱말 없음 ③ 저절로 더 꺾이지 않음.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const langs = ['ko', 'en', 'ja', 'es', 'vi', 'id', 'de', 'tr'];
  const friends = [
    'bori', 'dubu', 'kwak', 'nabi', 'dotori', 'mochi', 'danpung', //
    'kongtteok', 'bogeul', 'pposong', 'monggeul', 'bangul', 'porong',
    'danbi', 'malang', 'dalong',
  ];
  const areas = [
    'yard', 'pond', 'greenhouse', 'starry_hill', 'seaside', 'snow_village', //
    'orchard', 'mushroom_forest', 'cloud_garden', 'bamboo_garden',
    'candy_village', 'hot_spring',
  ];
  Map<String, String> load(String l) => (jsonDecode(
    File('assets/i18n/$l.json').readAsStringSync(),
  ) as Map<String, dynamic>).map((k, v) => MapEntry(k, v as String));
  bool line(String k) =>
      k.startsWith('trip.d.') ||
      k.startsWith('trip.s.') ||
      k.startsWith('trip.o.');

  test('모든 친구 × 여행지 · 상황이 모든 언어에 있고 키가 같다', () {
    final ko = load('ko');
    for (final f in friends) {
      for (final a in areas) {
        for (final i in [0, 1]) {
          expect(ko.containsKey('trip.d.$f.$a.$i'), isTrue, reason: '$f $a');
        }
      }
      for (final s in ['half', 'swap', 'recall', 'first', 'popular']) {
        expect(ko.containsKey('trip.s.$f.$s'), isTrue, reason: '$f $s');
      }
    }
    final koKeys = ko.keys.where(line).toSet();
    expect(koKeys.length, 557); // D-412: 4 ~ 12월 이벤트 옷 9벌
    for (final l in langs) {
      final d = load(l);
      final keys = d.keys.where(line).toSet();
      expect(keys, koKeys, reason: l);
      for (final k in keys) {
        expect(
          d[k]!.contains('{place}'),
          ko[k]!.contains('{place}'),
          reason: '$l $k',
        );
        expect(d[k]!.contains('\n'), isFalse, reason: '$l $k');
      }
    }
    // 옷 대사는 어울리는 곳이 정해진 옷만
    for (final k in koKeys.where((k) => k.startsWith('trip.o.'))) {
      expect(
        TripLines.outfitFits.containsKey(k.split('.').last),
        isTrue,
        reason: k,
      );
    }
  });

  Future<void> fonts() async {
    for (final (family, file) in [
      ('Jua', 'assets/fonts/Jua.ttf'),
      ('MochiyPop', 'assets/fonts/MochiyPopOne-ja.ttf'),
      ('NunitoVi', 'assets/fonts/Nunito-Vietnamese.ttf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(file))).load();
    }
  }

  for (final lang in langs) {
    testWidgets('여행 대사 줄바꿈: $lang', (tester) async {
      await tester.runAsync(() async {
        await fonts();
        await L10n.instance.init();
        await L10n.instance.setLanguage(lang);
      });
      final all = load(lang);
      final keys = all.keys.where(line).toList();
      // 언어마다 가장 긴 여행지 이름, 게임(tripLine)처럼 한 덩어리로 묶는다
      final raw =
          all[const {
            'ko': 'area.seaside',
            'ja': 'area.yard',
            'en': 'area.greenhouse',
            'vi': 'area.greenhouse',
            'es': 'area.snow_village',
            'id': 'area.greenhouse',
            'de': 'area.greenhouse',
            'tr': 'area.snow_village',
          }[lang]!]!;
      final place = tripPlace(raw);
      // 그려진 글에서 여행지 이름 자리 (사이에 낀 묶음 글자는 건너뛴다)
      final placeRe = RegExp(
        raw
            .split('')
            .map((c) => RegExp.escape(c == ' ' ? '\u00a0' : c))
            .join('[\u2060\u200b]*'),
      );
      const style = TextStyle(fontSize: 15, height: 1.35);
      final bad = <String>[];
      // 실제 폭: 320 화면 일기 186 · 말풍선 205, 큰 화면은 더 넓다
      for (final width in [180.0, 200.0, 230.0, 280.0, 330.0]) {
        for (final k in keys) {
          final text = tr(k, {'place': place});
          final laid = proseLayout(
            text,
            appFontStyle(style),
            width,
            TextScaler.noScaling,
          );
          // 부르기 · 다시 보내기 말풍선은 320 화면(폭 205)에서 네 줄 안 (넘으면 아래 칸이 잘린다)
          if (width == 200 &&
              RegExp(r'\.(recall|half|swap)$').hasMatch(k) &&
              laid.split('\n').length > 4) {
            bad.add('$k@$width 말풍선 ${laid.split('\n').length}줄');
          }
          if (RegExp(r'[.!?。！？][ \t]+\S').hasMatch(laid)) {
            bad.add('$k@$width 문장 뒤 이어짐');
          }
          for (final para in splitSentences(text).split('\n')) {
            final lines = proseLayout(
              para,
              appFontStyle(style),
              width,
              TextScaler.noScaling,
            ).split('\n');
            if (lines.length > 1 &&
                para.contains(' ') &&
                !lines.last.trim().contains(RegExp('[ \u00a0]'))) {
              bad.add('$k@$width 꼬리 한 낱말: «${lines.last}»');
            }
            if (lines.length > 3) bad.add('$k@$width 한 문장이 ${lines.length}줄');
          }
          {
            await tester.pumpWidget(
              MaterialApp(
                theme: buildTheme(),
                home: Scaffold(
                  body: Center(
                    child: SizedBox(
                      width: width,
                      child: ProseText(text, style: style),
                    ),
                  ),
                ),
              ),
            );
            final rp = tester.renderObject<RenderParagraph>(
              find.descendant(
                of: find.byType(ProseText),
                matching: find.byType(RichText),
              ),
            );
            final want = rp.text.toPlainText().split('\n').length;
            final tops = <int>{
              for (final b in rp.getBoxesForSelection(
                TextSelection(
                  baseOffset: 0,
                  extentOffset: rp.text.toPlainText().length,
                ),
              ))
                ((b.top + b.bottom) / 2 / (15 * 1.35)).floor(),
            };
            if (lang != 'ja' && tops.length > want) {
              bad.add('$k@$width 저절로 더 꺾임 ${tops.length}>$want');
            }
            final m = placeRe.firstMatch(rp.text.toPlainText());
            if (m != null) {
              final rows = <int>{
                for (final b in rp.getBoxesForSelection(
                  TextSelection(baseOffset: m.start, extentOffset: m.end),
                ))
                  ((b.top + b.bottom) / 2 / (15 * 1.35)).floor(),
              };
              if (rows.length > 1) bad.add('$k@$width 여행지 이름 갈림');
            }
          }
        }
      }
      // ignore: avoid_print
      print('== $lang: ${bad.length}\n${bad.take(40).join('\n')}');
      expect(bad, isEmpty);
    });
  }
}
