import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../game/config.dart';
import 'ad_ids.dart';
import 'analytics_service.dart';
import 'audio_service.dart';

/// 광고 로딩/표시 담당. adFree 이면 전면·배너는 띄우지 않고 보상형은 즉시 보상.
class AdsService extends ChangeNotifier {
  AdsService({required this.isAdFree});

  final bool Function() isAdFree;

  bool _initialized = false;
  InterstitialAd? _interstitial;
  RewardedAd? _rewarded;
  bool _loadingRewarded = false;
  DateTime _startedAt = DateTime.now();
  DateTime? _lastInterstitial;

  bool get rewardedReady => isAdFree() || _owed || _rewarded != null;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    _startedAt = DateTime.now();
    await _gatherConsent();
    await MobileAds.instance.initialize();
    _loadInterstitial();
    _loadRewarded();
  }

  /// UMP 동의 (EEA/영국 사용자 필수, 그 외 지역은 자동 통과).
  Future<void> _gatherConsent() {
    final c = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () async {
        await ConsentForm.loadAndShowConsentFormIfRequired((_) {
          if (!c.isCompleted) c.complete();
        });
      },
      (_) {
        if (!c.isCompleted) c.complete();
      },
    );
    return c.future.timeout(const Duration(seconds: 8), onTimeout: () {});
  }

  void _loadInterstitial() {
    InterstitialAd.load(
      adUnitId: AdIds.interstitial,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          ad.onPaidEvent = (_, value, _, currency) =>
              Analytics.instance.adRevenue('interstitial', value, currency);
          _interstitial = ad;
        },
        onAdFailedToLoad: (_) {
          _interstitial = null;
          Future.delayed(const Duration(seconds: 30), _loadInterstitial);
        },
      ),
    );
  }

  void _loadRewarded() {
    if (_loadingRewarded || _rewarded != null) return;
    _loadingRewarded = true;
    RewardedAd.load(
      adUnitId: AdIds.rewarded,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _loadingRewarded = false;
          // 광고 수익 (D-118): 노출마다 AdMob 이 알려 주는 추정 수익을 ad_impression 으로
          ad.onPaidEvent = (_, value, _, currency) =>
              Analytics.instance.adRevenue('rewarded', value, currency);
          _rewarded = ad;
          notifyListeners();
        },
        onAdFailedToLoad: (_) {
          _loadingRewarded = false;
          _rewarded = null;
          notifyListeners();
          Future.delayed(const Duration(seconds: 20), _loadRewarded);
        },
      ),
    );
  }

  /// 자연스러운 휴식 지점(정원 작업 완료 등)에서 호출. 빈도 제한은 여기서 처리.
  void maybeShowInterstitial() {
    if (isAdFree()) return;
    final now = DateTime.now();
    if (now.difference(_startedAt) < GameConfig.interstitialGrace) return;
    if (_lastInterstitial != null &&
        now.difference(_lastInterstitial!) < GameConfig.interstitialGap) {
      return;
    }
    final ad = _interstitial;
    if (ad == null) return;
    _interstitial = null;
    _lastInterstitial = now;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        _sound.adClosed();
        a.dispose();
        _loadInterstitial();
      },
      onAdFailedToShowFullScreenContent: (a, _) {
        _sound.adClosed();
        a.dispose();
        _loadInterstitial();
      },
    );
    _sound.adOpened();
    ad.show();
  }

  /// 광고가 떠 있는 동안 우리 음악 · 효과음을 쉰다 (모든 광고).
  static AudioService get _sound => AudioService.instance;

  /// 보상형 광고. 보상을 받았으면 true. 광고제거 구독자는 광고 없이 즉시 true.
  /// 광고가 아직 없을 때 불러오기를 기다리는 시간.
  static Duration rewardedWait = const Duration(seconds: 8);

  /// 다 봤는데 너무 늦게 도착한 보상 (D-341). 다음 광고 버튼에서 광고 없이 바로 준다.
  bool _owed = false;
  bool get rewardOwed => _owed;
  VoidCallback? onLateReward;

  @visibleForTesting
  void lateReward() {
    _owed = true;
    notifyListeners();
    onLateReward?.call();
  }

  Future<bool> showRewarded() async {
    if (isAdFree()) return true;
    if (_owed) {
      _owed = false;
      notifyListeners();
      return true;
    }
    // 아직 못 불러왔으면 (앱을 막 켠 직후 휴식 보상 창 등) 바로 불러 조금 기다린다.
    // 전에는 곧바로 false 라서 '2배'를 눌러도 가끔 아무 일도 없었다
    if (_rewarded == null) {
      _loadRewarded();
      final until = DateTime.now().add(rewardedWait);
      while (_rewarded == null && DateTime.now().isBefore(until)) {
        await Future.delayed(const Duration(milliseconds: 200));
      }
    }
    final ad = _rewarded;
    if (ad == null) return false;
    _rewarded = null;
    notifyListeners();
    final done = Completer<bool>();
    var earned = false, dismissed = false;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        _sound.adClosed();
        a.dispose();
        _loadRewarded();
        // 일부 기기 · 광고는 '보상' 알림이 창을 닫은 뒤에 온다: 잠깐 더 기다린다
        dismissed = true;
        if (earned) {
          if (!done.isCompleted) done.complete(true);
        } else {
          // 1.5초로는 모자란 광고 네트워크가 있어 '보고 왔는데 안 받아짐'이 생겼다 (D-243)
          Future.delayed(const Duration(milliseconds: 4000), () {
            if (!done.isCompleted) done.complete(earned);
          });
        }
      },
      onAdFailedToShowFullScreenContent: (a, _) {
        _sound.adClosed();
        a.dispose();
        _loadRewarded();
        if (!done.isCompleted) done.complete(false);
      },
    );
    _sound.adOpened();
    await ad.show(
      onUserEarnedReward: (_, _) {
        earned = true;
        // 창을 닫은 뒤에 온 보상 알림: 기다리던 것을 바로 끝낸다.
        // 이미 '못 받음' 으로 끝났으면 다음 번에 주게 적어 둔다
        if (dismissed) done.isCompleted ? lateReward() : done.complete(true);
      },
    );
    return done.future;
  }
}
