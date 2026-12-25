import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Asks for consent to ads where the law requires it, through Google's own
/// User Messaging Platform — the only kind AdMob accepts in the EEA, the UK
/// and Switzerland without a third-party certified one.
///
/// Google decides from the network location who has to be asked. Everyone
/// else, Nepal included, sees nothing. The wording, the languages and the
/// privacy policy link of the form are set in the AdMob console under
/// Privacy & messaging, not here.
class ConsentService {
  ConsentService({
    ConsentInformation? information,
    Future<void> Function()? showFormIfRequired,
  }) : _informationOverride = information,
       _showForm = showFormIfRequired ?? _showGoogleForm;

  static final ConsentService instance = ConsentService();

  final ConsentInformation? _informationOverride;
  final Future<void> Function() _showForm;

  ConsentInformation get _information =>
      _informationOverride ?? ConsentInformation.instance;

  /// Whether Settings has to offer a way to change the answer. True only for
  /// people the form applies to.
  final ValueNotifier<bool> hasPrivacyOptions = ValueNotifier(false);

  Future<void>? _gathering;
  bool _settled = false;

  /// Finds out whether consent is needed and, if so, shows the form. Does
  /// nothing once it has had an answer in this run of the app; after a
  /// failure to reach Google it tries again.
  Future<void> gather() {
    if (_settled) return Future.value();
    return _gathering ??= _gather().whenComplete(() => _gathering = null);
  }

  Future<void> _gather() async {
    try {
      await _update();
      _settled = true;
      await _showForm();
    } catch (e) {
      // Offline, or no message published in the AdMob console. Not shown to
      // the reader: all it means for them is a page without an ad.
      debugPrint('[Consent] $e');
    }
    await _refreshPrivacyOptions();
  }

  Future<void> _update() {
    final done = Completer<void>();
    _information.requestConsentInfoUpdate(
      ConsentRequestParameters(consentDebugSettings: _debugSettings),
      () {
        if (!done.isCompleted) done.complete();
      },
      (error) {
        if (!done.isCompleted) done.completeError(error.message);
      },
    );
    return done.future.timeout(const Duration(seconds: 30));
  }

  /// Google's answer to "may this app request an ad now". Remembered between
  /// launches, so someone who has already answered is not kept waiting.
  Future<bool> canRequestAds() async {
    try {
      return await _information.canRequestAds();
    } catch (e) {
      debugPrint('[Consent] $e');
      return false;
    }
  }

  /// Reopens the form from Settings. False when it could not be shown.
  Future<bool> showPrivacyOptions() async {
    final done = Completer<bool>();
    try {
      await ConsentForm.showPrivacyOptionsForm((error) {
        if (error != null) debugPrint('[Consent] ${error.message}');
        done.complete(error == null);
      });
    } catch (e) {
      debugPrint('[Consent] $e');
      if (!done.isCompleted) done.complete(false);
    }
    await _refreshPrivacyOptions();
    return done.future;
  }

  Future<void> _refreshPrivacyOptions() async {
    try {
      hasPrivacyOptions.value =
          await _information.getPrivacyOptionsRequirementStatus() ==
          PrivacyOptionsRequirementStatus.required;
    } catch (e) {
      debugPrint('[Consent] $e');
    }
  }

  static Future<void> _showGoogleForm() =>
      ConsentForm.loadAndShowConsentFormIfRequired((error) {
        if (error != null) debugPrint('[Consent] ${error.message}');
      });

  /// To see the form from outside Europe, on an emulator:
  /// `flutter run --dart-define=CONSENT_REGION=eea`. Debug builds only.
  static ConsentDebugSettings? get _debugSettings {
    const region = String.fromEnvironment('CONSENT_REGION');
    if (!kDebugMode || region.isEmpty) return null;
    return ConsentDebugSettings(
      debugGeography: region == 'eea'
          ? DebugGeography.debugGeographyEea
          : DebugGeography.debugGeographyOther,
    );
  }
}
