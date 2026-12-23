import 'package:bhajan_sangraha/services/ad_service.dart';
import 'package:bhajan_sangraha/services/consent_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

class _FakeInformation implements ConsentInformation {
  bool allowed = false;
  bool online = true;
  int updates = 0;
  var options = PrivacyOptionsRequirementStatus.notRequired;

  @override
  void requestConsentInfoUpdate(_, ok, failed) {
    updates++;
    online ? ok() : failed(FormError(errorCode: 2, message: 'offline'));
  }

  @override
  Future<bool> canRequestAds() async => allowed;

  @override
  Future<PrivacyOptionsRequirementStatus>
  getPrivacyOptionsRequirementStatus() async => options;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  late _FakeInformation info;
  late List<String> log;
  late Future<void> Function() form;
  late ConsentService consent;
  late AdService ads;

  setUp(() {
    info = _FakeInformation();
    log = [];
    form = () async {};
    consent = ConsentService(
      information: info,
      showFormIfRequired: () async {
        log.add('form');
        await form();
      },
    );
    ads = AdService(consent: consent, startSdk: () async => log.add('ads'));
  });

  test('ads start only after the form is answered', () async {
    form = () async {
      expect(log, ['form']);
      info.allowed = true;
      info.options = PrivacyOptionsRequirementStatus.required;
    };
    await ads.ready;
    expect(log, ['form', 'ads']);
    await ads.initialize();
    expect(consent.hasPrivacyOptions.value, isTrue);
  });

  test('no permission, no ads, and no asking twice', () async {
    var done = false;
    ads.ready.then((_) => done = true);
    await pumpEventQueue();
    ads.ready.ignore();
    await pumpEventQueue();
    expect(done, isFalse);
    expect(log, ['form']);
    expect(info.updates, 1);
  });

  test('an earlier answer does not wait for Google', () async {
    info
      ..allowed = true
      ..online = false;
    await ads.ready;
    expect(log, ['ads']);
  });

  test('offline at launch, tried again by the next ad', () async {
    info.online = false;
    await ads.initialize();
    expect(log, isEmpty);
    info.online = true;
    form = () async => info.allowed = true;
    await ads.ready;
    expect(log, ['form', 'ads']);
  });

  test('several ads at once start the SDK once', () async {
    info.allowed = true;
    await Future.wait([ads.ready, ads.ready, ads.initialize()]);
    expect(log.where((e) => e == 'ads'), hasLength(1));
  });
}
