import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

import 'audio_service.dart';

/// 대사가 나오는 동안의 '토토톡' (이야기 영상에서 쓰던 소리). 친구마다 높이가 다르다.
/// 효과음을 끄면 나지 않고, 줄을 넘기면 바로 그친다.
class StoryVoice {
  StoryVoice._();
  static final StoryVoice instance = StoryVoice._();

  /// 효과음이 처음 크기일 때의 크기. 효과음 막대를 따라 커지고 작아진다.
  static const double volume = .42;

  /// 몸집이 크고 느긋한 친구는 낮게, 작고 빠른 친구는 높게.
  static const Set<String> _low = {
    'dubu', 'mochi', 'bogeul', 'kongtteok', //
    'yuja', 'clove',
  };
  static const Set<String> _high = {
    'dotori', 'bangul', 'porong', 'malang', //
    'jasmine',
  };

  static String assetOf(String who) =>
      'audio/talk_${_low.contains(who)
          ? 'low'
          : _high.contains(who)
          ? 'high'
          : 'mid'}.ogg';

  final Map<String, AudioPlayer> _players = {};
  Timer? _end;
  AudioPlayer? _now;
  int _turn = 0;

  /// [who] 가 [time] 동안 말한다. 해설(빈 이름)은 소리가 없다.
  Future<void> say(String who, Duration time) async {
    stop();
    if (who.isEmpty || !AudioService.enabled || !AudioService.instance.sfxOn) {
      return;
    }
    final asset = assetOf(who), my = _turn;
    _end = Timer(time, stop);
    try {
      var p = _players[asset];
      if (p == null) {
        p = _players[asset] = AudioPlayer(playerId: 'voice_$asset');
        await p.setPlayerMode(PlayerMode.lowLatency);
        await p.setReleaseMode(ReleaseMode.stop);
        await p.setAudioContext(
          AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers)
              .build(),
        );
        await p.setSource(AssetSource(asset));
      }
      await p.setVolume(
        volume * AudioService.instance.sfxLevel / AudioService.sfxVolume,
      );
      // 소리를 준비하는 사이에 줄이 넘어갔으면 내지 않는다
      if (my != _turn) return;
      _now = p;
      await p.resume();
    } catch (_) {
      // 소리가 안 나도 이야기는 그대로 흐른다
    }
  }

  void stop() {
    _turn++;
    _end?.cancel();
    _end = null;
    final p = _now;
    _now = null;
    if (p != null) unawaited(p.stop().catchError((_) {}));
  }
}
