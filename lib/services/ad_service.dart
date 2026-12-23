import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'consent_service.dart';

/// AdMob wiring for Bhajan Sangraha (app ID in AndroidManifest.xml).
class AdService {
  AdService({ConsentService? consent, Future<void> Function()? startSdk})
    : _consent = consent ?? ConsentService.instance,
      _startSdk = startSdk ?? _startMobileAds;
  static final AdService instance = AdService();

  final ConsentService _consent;
  final Future<void> Function() _startSdk;
  final Completer<void> _ready = Completer<void>();
  bool _starting = false;

  /// Completes once an ad may be requested: consent is settled where it is
  /// needed, and the SDK is running. Every ad waits on this before loading.
  ///
  /// Never completes for someone it is not allowed for, so treat it as "not
  /// yet" and leave the space empty.
  Future<void> get ready {
    // Offline at launch means no answer about consent. Asking for an ad later
    // is the moment to try again.
    if (!_ready.isCompleted) unawaited(initialize());
    return _ready.future;
  }

  /// Settles consent, then starts the ads SDK if that allows it.
  Future<void> initialize() async {
    // An answer from an earlier launch counts, while Google checks whether
    // it still stands.
    await _startIfAllowed();
    await _consent.gather();
    await _startIfAllowed();
  }

  Future<void> _startIfAllowed() async {
    if (_starting || !await _consent.canRequestAds() || _starting) return;
    _starting = true;
    try {
      await _startSdk();
      _ready.complete();
    } catch (e) {
      debugPrint('Ads did not start: $e');
      _starting = false;
    }
  }

  /// Real "Below Banner" unit from the AdMob console — used for both
  /// banner placements (bottom nav strip and below the bhajan detail).
  static const String bannerAdUnitId = 'ca-app-pub-2688863535038451/2218635031';

  /// Real "Bhajan Native" unit from the AdMob console.
  static const String nativeAdUnitId = 'ca-app-pub-2688863535038451/9713981678';

  /// Devices that should only ever receive test creatives, even though the
  /// app now uses real ad unit IDs above. Tapping/viewing real ads from your
  /// own dev device counts as invalid traffic and risks an AdMob suspension.
  ///
  /// Run the app once, then search logcat for a line like "Use
  /// RequestConfiguration.Builder.setTestDeviceIds(Arrays.asList("ABCDEF..."))
  /// to get test ads on this device" and add that hex ID here.
  static const List<String> testDeviceIds = [
    '130C73ACAE91E7EBB39EB88DB545FDB7',
  ];

  static Future<void> _startMobileAds() async {
    // Before initialize(), so no ad can be requested ahead of the G rating.
    await MobileAds.instance.updateRequestConfiguration(
      RequestConfiguration(
        testDeviceIds: testDeviceIds,
        // General audiences only, the strictest AdMob offers.
        //
        // Nothing was set here before, which let AdMob serve up to its
        // mature tier — and it did: a test run on a device showed lingerie
        // and swimwear creatives in the banner directly beneath a bhajan.
        // This app is read during puja, by families and by elderly people.
        // An ad like that next to a bhajan is not a lapse of taste, it is a
        // reason to uninstall and to not trust the app with anything.
        //
        // This is only half the job. Category-level blocks (dating,
        // alcohol, gambling, other faiths' religious advertising) live in
        // the AdMob console under Blocking controls and cannot be set from
        // here — see docs/product/ for what still needs doing there.
        maxAdContentRating: MaxAdContentRating.g,
      ),
    );
    await MobileAds.instance.initialize();
  }
}
