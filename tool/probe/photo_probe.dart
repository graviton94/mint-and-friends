import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/ui/photo_studio.dart';
import 'package:mint_and_friends/ui/theme.dart';

/// CI 전용 (photo-probe 워크플로): 사진관에서 '찰칵' → '저장' 을 진짜 안드로이드에서 눌러 본다.
/// 가짜 저장으로 사진관만 띄운다. 로그인 · 분석 · 서버는 켜지 않는다.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (d) => _say('error ${d.exceptionAsString()}');
  await L10n.instance.init(deviceLanguage: 'ko');
  await Art.init();
  final g = GameState(random: Random(3), clock: DateTime.now)
    ..tutorial = 99
    ..level = 30;
  g.currentArea = g.areaBest = 3;
  g.placed = {0, 1, 2, 3, 4, 5};
  runApp(
    MaterialApp(
      theme: buildTheme(),
      home: PhotoStudio(game: g),
    ),
  );
  _say('open');
  await _until(tr('studio.shoot'));
  await Future<void>.delayed(const Duration(seconds: 3));
  _say('shoot=${await _tap(tr('studio.shoot'))}');
  await _until(tr('studio.save'));
  await Future<void>.delayed(const Duration(seconds: 4));
  _say('save=${await _tap(tr('studio.save'))}');
  _say('saved=${await _until(tr('studio.saved'), seconds: 12)}');
}

void _say(String s) => debugPrint('PHOTOPROBE $s');

/// 줄바꿈 막는 글자와 빈칸은 빼고 견준다.
String _plain(String s) => s.replaceAll(RegExp(r'[\s\u200b\u2060\ufeff]'), '');

/// 화면에 [text] 라고만 적힌 글 (여러 개면 맨 위 창의 것).
RenderBox? _find(String text) {
  RenderBox? hit;
  void walk(Element e) {
    final w = e.widget;
    final o = e.renderObject;
    if (w is RichText &&
        _plain(w.text.toPlainText()) == _plain(text) &&
        o is RenderBox &&
        o.hasSize) {
      hit = o;
    }
    e.visitChildren(walk);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(walk);
  return hit;
}

Future<bool> _until(String text, {int seconds = 30}) async {
  for (var i = 0; i < seconds * 4; i++) {
    if (_find(text) != null) return true;
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
  return false;
}

Future<bool> _tap(String text) async {
  final box = _find(text);
  if (box == null) return false;
  final at = box.localToGlobal(box.size.center(Offset.zero));
  final view = WidgetsBinding.instance.platformDispatcher.views.first.viewId;
  final b = GestureBinding.instance;
  b.handlePointerEvent(
    PointerDownEvent(viewId: view, pointer: 77, position: at),
  );
  await Future<void>.delayed(const Duration(milliseconds: 80));
  b.handlePointerEvent(PointerUpEvent(viewId: view, pointer: 77, position: at));
  return true;
}
