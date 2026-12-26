import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/services/audio_service.dart';
import 'package:mint_and_friends/ui/widgets/settings_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('테스트 환경에서는 오디오가 꺼져 있고 호출해도 예외가 없다', () async {
    SharedPreferences.setMockInitialValues({});
    expect(AudioService.enabled, isFalse);
    final a = AudioService.instance;
    expect(identical(a, AudioService()), isTrue);
    await a.init();
    for (final s in Sfx.values) {
      a.play(s);
    }
    await a.startMusic();
    await a.pauseMusic();
    await a.resumeMusic();
  });

  test('음악/효과음 토글은 값과 알림을 바꾼다', () async {
    final a = AudioService.instance;
    var notified = 0;
    void listener() => notified++;
    a.addListener(listener);
    await a.setMusic(false);
    await a.setSfx(false);
    expect(a.musicOn, isFalse);
    expect(a.sfxOn, isFalse);
    await a.setMusic(true);
    await a.setSfx(true);
    expect(a.musicOn, isTrue);
    expect(a.sfxOn, isTrue);
    expect(notified, 4);
    a.removeListener(listener);
  });

  test('배경 음악과 효과음 크기는 따로 고르고, 0 이면 꺼짐', () async {
    final a = AudioService.instance;
    await a.setMusicLevel(1);
    await a.setSfxLevel(0.3);
    expect((a.musicLevel, a.sfxLevel), (1.0, 0.3));
    expect((a.musicOn, a.sfxOn), (true, true));
    await a.setMusicLevel(0, save: false);
    expect((a.musicOn, a.sfxOn), (false, true));
    await a.setMusic(true);
    await a.setSfx(true);
    expect(a.musicLevel, AudioService.musicVolume);
    expect(a.sfxLevel, AudioService.sfxVolume);
  });

  testWidgets('크기 막대: 끌면 바로 바뀌고 손을 떼면 한 번 끝을 알린다', (t) async {
    var v = 0.45;
    final ends = <double>[];
    await t.pumpWidget(
      MaterialApp(
        home: Material(
          child: Center(
            child: SizedBox(
              width: 200,
              child: StatefulBuilder(
                builder: (_, set) => GameSlider(
                  value: v,
                  onChanged: (x) => set(() => v = x),
                  onEnd: ends.add,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final bar = find.byType(GameSlider);
    await t.dragFrom(t.getCenter(bar), const Offset(300, 0));
    await t.pump();
    expect(v, 1);
    await t.dragFrom(t.getCenter(bar), const Offset(-300, 0));
    await t.pump();
    expect(v, 0);
    expect(ends, [1, 0]);
  });

  test('효과음 파일 이름', () {
    expect(Sfx.mergeBig.asset, 'audio/merge_big.ogg');
    expect(Sfx.values.length, 38);
    // 월간 이야기 소리 15가지는 앱을 켤 때 말고 장면이 열릴 때 준비한다 (D-412)
    expect(Sfx.values.where((s) => s.story).length, 15);
    for (final a in [
      for (final s in Sfx.values) ...s.assets,
      for (final a in Around.values) a.asset,
    ]) {
      expect(File('assets/$a').existsSync(), isTrue, reason: a);
    }
    // 합치기 소리 6계층 (D-076)
    expect(mergeSfx(5), Sfx.merge);
    expect(mergeSfx(6), Sfx.merge2);
    expect(mergeSfx(15), Sfx.merge3);
    expect(mergeSfx(20), Sfx.merge4);
    expect(mergeSfx(25), Sfx.merge5);
    expect(mergeSfx(26), Sfx.merge6);
    expect(Sfx.spawn.assets, hasLength(3));
    expect(Sfx.merge.throttleMs, 60);
    expect(Sfx.coin.throttleMs, 40);
  });
}
