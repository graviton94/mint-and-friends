import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 게임 효과음 종류. 파일은 assets/audio/*.ogg (tool/make_audio.py 로 생성).
///
/// 자주 나는 소리(spawn/merge)는 변주 파일 여러 개 중 하나를 무작위로 골라 덜 질리게 한다.
enum Sfx {
  tap(['tap'], throttleMs: 60),
  spawn(['spawn_1', 'spawn_2', 'spawn_3'], throttleMs: 60),
  merge(['merge_1', 'merge_2', 'merge_3'], throttleMs: 60),
  // 합치기 소리 6계층 (D-076): 2~5 · 6~10 · 11~15 · 16~20 · 21~25 · 26~. 차분하게 (낮은 음 · 작은 소리).
  // merge_big 은 최고 단계 합치기(코인)에만
  merge2(['merge_t2'], throttleMs: 60),
  merge3(['merge_t3'], throttleMs: 60),
  merge4(['merge_t4'], throttleMs: 60),
  merge5(['merge_t5'], throttleMs: 60),
  merge6(['merge_t6'], throttleMs: 60),
  mergeBig(['merge_big']),
  coin(['coin']),
  spend(['spend']), // 재화를 쓸 때 (coin 을 낮고 부드럽게, D-080)
  deliver(['deliver']),
  levelup(['levelup']),
  unlock(['unlock']),
  sell(['sell']),
  error(['error']),
  place(['place']),
  splash(['splash']),
  bubble(['bubble']),
  open(['open']),
  cardShine(['card_shine']), // 반짝 이상 사진 카드가 앞면으로 (D-338)
  upgrade(['upgrade'], throttleMs: 60), // 강화 한 번 (D-342: 레벨업 팡파르와 나눔)
  area(['area']), // 정원 완성 (D-342)
  // 월간 이야기 장면에서만 나는 소리 (D-412, tool/make_story_sounds.py). 장면이 열릴 때 준비한다
  toot(['st_toot'], story: true), // 바질의 나팔 삑
  fanfare(['st_fanfare'], story: true),
  drip(['st_drip'], story: true), // 통
  ding(['st_ding'], story: true),
  dong(['st_dong'], story: true),
  dang(['st_dang'], story: true),
  xylo(['st_xylo'], story: true),
  bell(['st_bell'], story: true), // 라벤더의 방울
  thunder(['st_thunder'], story: true),
  twinkle(['st_twinkle'], story: true), // 별똥별
  pound(['st_pound'], story: true), // 떡방아
  rustle(['st_rustle'], story: true),
  drum(['st_drum'], story: true),
  hic(['st_hic'], story: true),
  clap(['st_clap'], story: true);

  const Sfx(this.files, {this.throttleMs = 40, this.story = false});

  /// 이야기 장면 전용: 앱을 켤 때 말고 그 장면이 열릴 때 준비한다 ([AudioService.prepare]).
  final bool story;

  /// 파일 이름(확장자 제외) 목록. 여러 개면 재생할 때 하나를 무작위로 고른다.
  final List<String> files;

  /// 같은 효과음을 다시 재생하기까지의 최소 간격.
  final int throttleMs;

  List<String> get assets => [for (final f in files) 'audio/$f.ogg'];

  /// 첫 번째(대표) 파일 경로.
  String get asset => assets.first;
}

/// 배경 음악 (D-349, D-415). 화면에 보이는 정원의 곡이 나온다.
/// 기본 정원은 분위기가 닮은 세 곳씩 한 곡 + 그 곡의 밤 편곡, 이벤트 정원은 달마다 한 곡 (tool/bgm).
enum Bgm {
  /// 햇살: 앞마당 · 온실 · 과수원. 졸업 정원의 작업실 배경도.
  garden,

  /// 햇살의 밤.
  night,

  /// 이야기 장면 (느린 오르골).
  story,

  /// 물가: 연못 · 바닷가 · 온천.
  water({'pond', 'seaside', 'hot_spring'}),
  waterNight,

  /// 신비한 밤: 별 언덕 · 버섯 숲 · 구름 정원. 원래 밤 분위기라 낮밤이 같다.
  starlight({'starry_hill', 'mushroom_forest', 'cloud_garden'}),

  /// 동화 마을: 눈 마을 · 사탕 마을 · 대나무 정원.
  village({'snow_village', 'candy_village', 'bamboo_garden'}),
  villageNight,

  // 1월 ~ 12월 이벤트 정원
  onsen({'ev_onsen'}),
  cocoa({'ev_cocoa'}),
  bloom({'ev_bloom'}),
  rain({'ev_rain'}),
  leafy({'ev_leafy'}),
  rainbow({'ev_rainbow'}),
  beach({'ev_beach'}),
  meteor({'ev_meteor'}),
  moon({'ev_moon'}),
  harvest({'ev_harvest'}),
  camp({'ev_camp'}),
  snowfest({'ev_snowfest'});

  const Bgm([this.places = const {}]);

  /// 이 곡이 나오는 정원 (AreaDef.id).
  final Set<String> places;

  /// 하늘이 밤일 때의 편곡. 없으면 낮밤이 같다.
  Bgm get atNight => switch (this) {
    garden => night,
    water => waterNight,
    village => villageNight,
    _ => this,
  };

  bool get isEvent => index >= onsen.index;

  String get asset => 'audio/bgm_${name.replaceAll('Night', '_night')}.ogg';

  static Bgm of(String place) =>
      values.firstWhere((b) => b.places.contains(place), orElse: () => garden);
}

/// 이야기 장면의 둘레 소리 (D-412): 장면이 보이는 동안 낮게 이어진다. 효과음 크기를 따른다.
enum Around {
  rain,
  waves,
  crickets,
  simmer,
  fire,
  birds;

  String get asset => 'audio/air_$name.ogg';
}

/// BGM 과 효과음 재생. 앱 전체에서 하나만 쓴다([AudioService.instance]).
///
/// 소리가 안 나는 환경(테스트, 플러그인 없음 등)에서는 조용히 아무것도 하지 않는다.
class AudioService extends ChangeNotifier {
  AudioService._();
  static final AudioService instance = AudioService._();
  factory AudioService() => instance;

  /// false 면 init/play/음악 재생이 전부 no-op. `flutter test` 에서는 자동으로 false.
  static bool enabled = !_inFlutterTest();

  static bool _inFlutterTest() {
    if (kIsWeb) return false;
    try {
      return Platform.environment.containsKey('FLUTTER_TEST');
    } catch (_) {
      return false;
    }
  }

  static const String _musicKey = 'audio_music_on';
  static const String _sfxKey = 'audio_sfx_on';
  static const String _hapticKey = 'haptic_on';
  static const String _mergeHintKey = 'merge_hint_on';
  static const String _musicLevelKey = 'audio_music_level';
  static const String _sfxLevelKey = 'audio_sfx_level';

  /// 처음 크기 (0 ~ 1).
  static const double musicVolume = 0.45;
  static const double sfxVolume = 0.9;
  static const double softScale = 0.35;

  /// 배경 음악 · 효과음 크기 (D-374): 설정에서 막대로 따로 고른다. 0 = 꺼짐.
  double _musicLevel = musicVolume;
  double _sfxLevel = sfxVolume;
  double get musicLevel => _musicLevel;
  double get sfxLevel => _sfxLevel;
  bool get musicOn => _musicLevel > 0;
  bool get sfxOn => _sfxLevel > 0;

  /// 진동 (D-114): 손으로 합칠 때 아주 약하게, 큰 순간에만 조금 세게. 설정에서 끌 수 있다.
  bool _hapticOn = true;
  bool get hapticOn => _hapticOn;

  /// 합칠 수 있는 짝에 옅은 테두리 (D-190). 설정에서 끌 수 있다.
  bool _mergeHintOn = true;
  bool get mergeHintOn => _mergeHintOn;

  bool _ready = false;
  Future<void>? _initFuture;
  // 정원 곡과 이야기 곡은 플레이어가 따로다: 이야기가 끝나면 정원 곡이 멈춘 자리에서 이어진다
  AudioPlayer? _music;
  AudioPlayer? _storyMusic;
  final Map<AudioPlayer, double> _volume = {};
  Bgm? _loaded; // 정원 플레이어에 넣은 곡
  bool _night = false;
  final Map<Object, String> _places = {}; // 화면에 보이는 정원들 (뒤가 위)
  Bgm _place = Bgm.garden; // 그 정원의 낮 곡
  Timer? _placeTimer;
  int _story = 0; // 지금 열려 있는 이야기 창 수
  Bgm? _storySong; // 이야기를 보는 동안의 곡
  bool get _storyMode => _storySong != null;
  int _switch = 0; // 마지막 곡 바꾸기 번호 (더 새 요청이 오면 앞의 것은 멈춘다)
  bool _musicStarted = false; // startMusic 이 불렸고 아직 끄지 않음
  bool _lifecyclePaused = false;
  bool _adOpen = false; // 광고가 화면을 덮고 있다
  Timer? _adTimer;
  // 효과음 파일마다 전용 플레이어 (D-206): 파일 · 볼륨을 처음에 한 번만 정한다.
  // 예전엔 6개 플레이어를 돌려 쓰며 매번 파일을 바꿔 끼워서, 저지연 모드에서 같은 소리도 크기가 들쭉날쭉했다.
  final Map<String, AudioPlayer> _players = {};
  final Stopwatch _clock = Stopwatch()..start();
  final Map<Sfx, int> _lastPlayed = {};
  final Random _random = Random();

  /// 설정을 읽고 플레이어를 준비한다. 여러 번 불러도 한 번만 실행된다.
  Future<void> init() {
    if (!enabled) return Future.value();
    return _initFuture ??= _init();
  }

  Future<void> _init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // 크기를 고른 적이 없으면 예전 켜기 · 끄기 그대로
      double level(String key, String onKey, double first) =>
          prefs.getDouble(key)?.clamp(0.0, 1.0) ??
          (prefs.getBool(onKey) ?? true ? first : 0);
      _musicLevel = level(_musicLevelKey, _musicKey, musicVolume);
      _sfxLevel = level(_sfxLevelKey, _sfxKey, sfxVolume);
      _hapticOn = prefs.getBool(_hapticKey) ?? true;
      _mergeHintOn = prefs.getBool(_mergeHintKey) ?? true;
      notifyListeners();
    } catch (_) {}
    // 단계마다 따로 감싼다: 한 단계(저지연 모드 · 오디오 컨텍스트 · 미리 풀기)가 실패해도
    // 나머지는 살아 있게 (예전엔 첫 실패에서 BGM 플레이어까지 만들지 못해 소리가 하나도 안 났다)
    final errors = <String>[];
    Future<void> step(String name, Future<void> Function() f) async {
      try {
        await f();
      } catch (e) {
        errors.add('$name:$e');
      }
    }

    try {
      // 효과음 · 배경 음악 모두 다른 앱(유튜브 · 음악)의 소리를 끊지 않고 겹쳐 난다 (오디오 포커스를 뺏지 않음).
      _context = AudioContextConfig(
        focus: AudioContextConfigFocus.mixWithOthers,
      ).build();
    } catch (e) {
      errors.add('ctx:$e');
    }
    for (final asset in {
      for (final s in Sfx.values)
        if (!s.story) ...s.assets,
    }) {
      _players[asset] = await _sfxPlayer(asset, step);
    }
    Future<AudioPlayer> bgm(String id) async {
      final m = AudioPlayer(playerId: id);
      await step('bgmLoop', () => m.setReleaseMode(ReleaseMode.loop));
      await step('bgmVolume', () => m.setVolume(_musicLevel));
      if (_context case final c?) {
        await step('bgmContext', () => m.setAudioContext(c));
      }
      return m;
    }

    _music = await bgm('bgm');
    _storyMusic = await bgm('bgm_story');
    _ready = _players.isNotEmpty;
    // 에셋을 임시 파일로 미리 풀어 둬서 첫 재생 지연을 줄인다 (실패해도 재생은 된다).
    await step(
      'preload',
      () => Future.wait([
        // 곡이 많아져 지금 쓸 것만 (나머지는 처음 나올 때)
        for (final b in {Bgm.story, track}) AudioCache.instance.load(b.asset),
        for (final s in Sfx.values)
          if (!s.story)
            for (final a in s.assets) AudioCache.instance.load(a),
      ]),
    );
    status =
        'ready=$_ready players=${_players.length} music=$_musicLevel sfx=$_sfxLevel'
        '${errors.isEmpty ? '' : ' errors=${errors.take(3).join(' | ')}'}';
    notifyListeners();
  }

  AudioContext? _context;

  Future<AudioPlayer> _sfxPlayer(
    String asset,
    Future<void> Function(String name, Future<void> Function() f) step,
  ) async {
    final p = AudioPlayer(playerId: 'sfx_${asset.split('/').last}');
    await step('mode', () => p.setPlayerMode(PlayerMode.lowLatency));
    await step('release', () => p.setReleaseMode(ReleaseMode.stop));
    if (_context case final c?) {
      await step('context', () => p.setAudioContext(c));
    }
    await step('source', () => p.setSource(AssetSource(asset)));
    await step('volume', () => p.setVolume(_sfxLevel));
    return p;
  }

  final Set<String> _preparing = {};

  /// 이야기 장면에서만 쓰는 소리를 준비한다 (장면이 열릴 때 한 번. 이미 있으면 그대로).
  Future<void> prepare(Iterable<Sfx> sounds) async {
    if (!enabled || !_ready) return;
    for (final asset in {
      for (final s in sounds)
        if (s.story) ...s.assets,
    }) {
      if (_players.containsKey(asset) || !_preparing.add(asset)) continue;
      _players[asset] = await _sfxPlayer(asset, (name, f) async {
        try {
          await f();
        } catch (e) {
          lastError = 'story:$name:$e';
        }
      });
    }
  }

  // ---- 둘레 소리
  AudioPlayer? _air;
  Around? _around; // 나야 하는 소리
  Around? _aroundOn; // 나고 있는 소리
  Object? _aroundOwner;
  int _airTurn = 0;

  /// [owner](이야기 창)가 보이는 동안 [a] 를 낮게 튼다. null 이면 잦아든다.
  void around(Object owner, Around? a) {
    _aroundOwner = owner;
    if (_around == a) return;
    _around = a;
    unawaited(_playAround());
  }

  /// 창이 닫힐 때. 그새 다음 이야기 창이 열렸으면 그 창의 소리는 그대로 둔다.
  void endAround(Object owner) {
    if (!identical(_aroundOwner, owner)) return;
    _aroundOwner = null;
    if (_around == null) return;
    _around = null;
    unawaited(_playAround());
  }

  Future<void> _playAround() async {
    if (!enabled || !_ready) return;
    final my = ++_airTurn;
    bool stale() => my != _airTurn;
    final want = _quiet || !sfxOn ? null : _around;
    if (want == null && _air == null) return;
    try {
      final p = _air ??= AudioPlayer(playerId: 'story_around');
      if (_aroundOn != want && p.state == PlayerState.playing) {
        if (!await _fade(p, 0, stale)) return;
        await p.stop();
        _aroundOn = null;
      }
      if (want == null || stale()) return;
      if (_aroundOn != want) {
        await p.setReleaseMode(ReleaseMode.loop);
        if (_context case final c?) await p.setAudioContext(c);
        if (stale()) return;
        _volume[p] = 0;
        await p.play(AssetSource(want.asset), volume: 0);
        _aroundOn = want;
      }
      await _fade(p, _sfxLevel, stale);
    } catch (e) {
      lastError = 'around:$e';
    }
  }

  /// 마지막 초기화 결과 (성장 로그에 남긴다).
  String status = 'not-init';

  Future<void> setMusic(bool on) => setMusicLevel(on ? musicVolume : 0);
  Future<void> setSfx(bool on) => setSfxLevel(on ? sfxVolume : 0);

  /// 배경 음악 크기. 끄는 동안에는 [save] 를 끄고, 손을 뗄 때 저장한다. 나오던 곡은 바로 그 크기로.
  Future<void> setMusicLevel(double v, {bool save = true}) async {
    final was = musicOn;
    if (_musicLevel != v) {
      _musicLevel = v;
      notifyListeners();
      if (was && !musicOn) {
        unawaited(_stopMusic());
      } else if (!was && musicOn) {
        unawaited(startMusic());
      } else {
        for (final p in [_music, _storyMusic]) {
          if (p == null || p.state != PlayerState.playing) continue;
          _volume[p] = v;
          unawaited(p.setVolume(v).catchError((_) {}));
        }
      }
    }
    if (save) await _saveLevel(_musicLevelKey, _musicKey, v);
  }

  /// 효과음 크기 (친구 말소리도 함께).
  Future<void> setSfxLevel(double v, {bool save = true}) async {
    if (_sfxLevel != v) {
      _sfxLevel = v;
      notifyListeners();
    }
    if (save) await _saveLevel(_sfxLevelKey, _sfxKey, v);
  }

  Future<void> _saveLevel(String key, String onKey, double v) async {
    if (!enabled) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(key, v);
      await prefs.setBool(onKey, v > 0);
    } catch (_) {}
  }

  Future<void> setMergeHint(bool on) async {
    if (_mergeHintOn == on) return;
    _mergeHintOn = on;
    notifyListeners();
    await _save(_mergeHintKey, on);
  }

  Future<void> setHaptic(bool on) async {
    if (_hapticOn == on) return;
    _hapticOn = on;
    notifyListeners();
    await _save(_hapticKey, on);
  }

  Future<void> _save(String key, bool value) async {
    if (!enabled) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(key, value);
    } catch (_) {}
  }

  /// 효과음 재생. 같은 효과음은 [Sfx.throttleMs] 안에 한 번만, 여러 효과음은 겹쳐 난다.
  /// [soft]: 저절로 난 일(자동 놓기 · 자동 합치기)은 손으로 한 일의 1/3 크기로 (D-342).
  void play(Sfx s, {bool soft = false}) {
    if (!enabled || !sfxOn || !_ready || _adOpen) return;
    if (soft && _storyMode) return; // 이야기를 볼 때 뒤에서 저절로 나는 소리는 쉰다
    final now = _clock.elapsedMilliseconds;
    final last = _lastPlayed[s];
    if (last != null && now - last < s.throttleMs) return;
    _lastPlayed[s] = now;
    final assets = s.assets;
    final asset = assets.length == 1
        ? assets.first
        : assets[_random.nextInt(assets.length)];
    final p = _players[asset];
    if (p == null) return;
    unawaited(_playOn(p, asset, soft ? _sfxLevel * softScale : _sfxLevel));
  }

  Future<void> _playOn(AudioPlayer p, String asset, double volume) async {
    try {
      // 이미 넣어 둔 파일을 처음부터 다시 (파일 · 볼륨은 그대로)
      if (p.state == PlayerState.playing) await p.stop();
      await p.setVolume(volume);
      await p.resume();
    } catch (e) {
      // 저지연 모드가 안 되는 기기: 일반 모드로 다시
      try {
        await p.play(
          AssetSource(asset),
          volume: volume,
          mode: PlayerMode.mediaPlayer,
        );
      } catch (e2) {
        lastError = 'sfx:$e2';
      }
    }
  }

  String? lastError;

  /// 지금 들려야 하는 곡.
  Bgm get track => _storySong ?? (_night ? _place.atNight : _place);

  /// 정원 하늘이 밤인지 (홈 화면이 알려 준다).
  set night(bool v) {
    if (_night == v) return;
    _night = v;
    if (_musicStarted) unawaited(startMusic());
  }

  /// 정원을 휙휙 넘기는 동안에는 곡을 바꾸지 않는다: 이만큼 머문 뒤에.
  static const Duration placeStay = Duration(milliseconds: 1200);

  /// [owner] 화면에 정원 [id](AreaDef.id)가 보인다. 여러 화면이 겹치면 맨 위 것의 곡 (MusicPlace).
  void place(Object owner, String id) {
    if (_places[owner] == id) return;
    _places[owner] = id;
    _placed();
  }

  /// [owner] 화면이 닫혔다: 아래에 있던 정원의 곡으로.
  void leave(Object owner) {
    if (_places.remove(owner) != null) _placed();
  }

  void _placed() {
    _placeTimer?.cancel();
    if (_places.isEmpty) return;
    final b = Bgm.of(_places.values.last);
    if (_place == b) return;
    if (!_musicStarted) {
      _place = b;
      return;
    }
    _placeTimer = Timer(placeStay, () {
      _place = b;
      unawaited(startMusic());
    });
  }

  /// 이야기 창이 열려 있는 동안 [show] 이야기 곡. 창이 잇달아 열리면 끊지 않고 이어진다.
  /// [place] 가 이벤트 정원이면 그 달의 곡 그대로 (D-415).
  Future<T> duringStory<T>(Future<T> Function() show, {String? place}) async {
    final was = _story > 0 ? _storySong : null;
    final song = place == null ? Bgm.story : Bgm.of(place);
    _story++;
    _setStory(song.isEvent ? song : Bgm.story);
    try {
      return await show();
    } finally {
      _story--;
      if (_story > 0) {
        if (was != null) _setStory(was);
      } else if (!enabled) {
        _setStory(null);
      } else {
        Timer(const Duration(milliseconds: 700), () {
          if (_story == 0) _setStory(null);
        });
      }
    }
  }

  void _setStory(Bgm? song) {
    if (_storySong == song) return;
    _storySong = song;
    if (_musicStarted) unawaited(startMusic());
  }

  /// 들려야 하는 곡을 튼다 (음악이 꺼져 있으면 아무것도 안 함). 다른 곡이 나오고 있으면 부드럽게 바꾼다.
  Future<void> startMusic() async {
    if (!enabled) return;
    await init();
    _musicStarted = true;
    final garden = _music, story = _storyMusic;
    if (!musicOn || garden == null || story == null || _quiet) return;
    final my = ++_switch;
    bool stale() => my != _switch || !musicOn || _quiet;
    final want = track;
    final on = want == Bgm.story ? story : garden;
    final off = want == Bgm.story ? garden : story;
    try {
      if (off.state == PlayerState.playing) {
        if (!await _fade(off, 0, stale)) return;
        await off.pause();
      }
      final change = on == garden && _loaded != want;
      if (change && on.state == PlayerState.playing) {
        if (!await _fade(on, 0, stale)) return;
      }
      if (stale()) return;
      if (change || (on == story && on.state != PlayerState.playing)) {
        // 이야기 곡은 늘 처음부터, 정원 곡은 다른 곡으로 바뀔 때만 처음부터
        final first = change && _loaded == null;
        if (on == garden) _loaded = want;
        _volume[on] = first ? _musicLevel : 0;
        await on.play(AssetSource(want.asset), volume: _volume[on]);
      } else if (on.state != PlayerState.playing) {
        await on.resume();
      }
      await _fade(on, null, stale);
    } catch (e) {
      lastError = 'bgm:$e';
    }
  }

  /// 소리를 0.5초쯤에 걸쳐 [end] 로 (null = 고른 크기. 그 사이 막대를 움직여도 따라간다). 그 사이 더 새 요청이 오면 멈추고 false.
  Future<bool> _fade(AudioPlayer p, double? end, bool Function() stale) async {
    const steps = 10;
    final from = _volume[p] ?? _musicLevel;
    for (var i = 1; i <= steps && from != (end ?? _musicLevel); i++) {
      if (stale()) return false;
      final to = end ?? _musicLevel;
      final v = from + (to - from) * i / steps;
      _volume[p] = v;
      await p.setVolume(v);
      await Future<void>.delayed(const Duration(milliseconds: 45));
    }
    return !stale();
  }

  Future<void> _stopMusic() async {
    _switch++;
    _loaded = null; // 멈추는 사이에 다시 켜도 처음부터 튼다
    for (final p in [_music, _storyMusic]) {
      try {
        await p?.stop();
      } catch (_) {}
    }
  }

  /// 앱이 뒤로 갔거나 광고가 덮고 있어 우리 소리를 쉬는 중.
  bool get _quiet => _lifecyclePaused || _adOpen;
  bool get adOpen => _adOpen;

  /// 광고가 닫혔다는 알림이 끝내 오지 않아도 이만큼 뒤에는 소리를 되살린다.
  static const Duration adLimit = Duration(minutes: 3);

  /// 광고가 화면을 덮을 때. 우리 음악은 다른 소리와 겹쳐 나게 해 두어 광고 소리와 섞였다
  /// (광고 창은 반투명 화면이라 앱이 뒤로 간 것으로 치지 않아 [pauseMusic] 도 불리지 않는다).
  Future<void> adOpened() async {
    _adOpen = true;
    if (!enabled) return;
    _adTimer?.cancel();
    _adTimer = Timer(adLimit, adClosed);
    await _pauseAll();
  }

  /// 광고가 닫혔을 때 (못 띄웠을 때도). 멈춘 자리에서 이어진다.
  Future<void> adClosed() async {
    _adTimer?.cancel();
    if (!_adOpen) return;
    _adOpen = false;
    unawaited(_playAround());
    if (!enabled || !_musicStarted) return;
    await startMusic();
  }

  /// 앱이 백그라운드로 갈 때.
  Future<void> pauseMusic() async {
    _lifecyclePaused = true;
    if (!enabled) return;
    await _pauseAll();
  }

  Future<void> _pauseAll() async {
    _switch++;
    _airTurn++;
    _aroundOn = null;
    for (final p in [_music, _storyMusic]) {
      try {
        if (p?.state == PlayerState.playing) await p?.pause();
      } catch (_) {}
    }
    try {
      await _air?.stop();
    } catch (_) {}
  }

  /// 앱이 다시 앞으로 올 때.
  Future<void> resumeMusic() async {
    _lifecyclePaused = false;
    unawaited(_playAround());
    if (!enabled || !_musicStarted) return;
    await startMusic();
  }
}

/// 합친 결과 단계에 맞는 합치기 소리 (5단계마다 한 계층).
Sfx mergeSfx(int level) => switch (level) {
  <= 5 => Sfx.merge,
  <= 10 => Sfx.merge2,
  <= 15 => Sfx.merge3,
  <= 20 => Sfx.merge4,
  <= 25 => Sfx.merge5,
  _ => Sfx.merge6,
};

/// 짧게 쓰는 효과음 호출: `sfx(Sfx.merge)`.
void sfx(Sfx s, {bool soft = false}) =>
    AudioService.instance.play(s, soft: soft);

/// 진동 (D-389): 앱이 진동 모터를 직접 울린다 (MainActivity 'mint/haptic').
/// 전에 쓰던 [HapticFeedback] 은 폰의 '터치 진동'이 꺼져 있으면 울리지 않고, 켜져 있어도 아주 약했다.
/// tick 바구니 · 꾹 눌러 강화, tap 작은 확인, big 행운 · 레벨업 · 새 구역, double 새 단계 발견 · 전설.
enum Haptic { tick, tap, big, double }

const _hapticCh = MethodChannel('mint/haptic');

void haptic(Haptic h) => _buzz(h.name, 1, h);

/// 손으로 합쳤을 때: 톡 + 짧은 여운. 단계가 오를수록 묵직하고, 8단계 이상 · 최고 단계는 크게 (D-389).
void hapticMerge(int level, int max) {
  if (level >= 8 || level >= max) return haptic(Haptic.big);
  _buzz('merge', 0.55 + 0.45 * (level - 1).clamp(0, 6) / 6, Haptic.tap);
}

Future<void> _buzz(String kind, double strength, Haptic fallback) async {
  if (!AudioService.instance.hapticOn) return;
  try {
    final ok = await _hapticCh.invokeMethod<bool>('play', {
      'kind': kind,
      'strength': strength,
    });
    if (ok ?? false) return;
  } on MissingPluginException catch (_) {
    // 웹 · 시험
  } on PlatformException catch (_) {}
  switch (fallback) {
    case Haptic.tick:
      unawaited(HapticFeedback.selectionClick());
    case Haptic.tap:
      unawaited(HapticFeedback.lightImpact());
    case Haptic.big:
      unawaited(HapticFeedback.mediumImpact());
    case Haptic.double:
      unawaited(HapticFeedback.heavyImpact());
  }
}
