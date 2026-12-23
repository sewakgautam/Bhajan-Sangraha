import 'dart:async';

import 'package:bhajan_sangraha/services/reconnect_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('calls once for each return from being offline', () async {
    final changes = StreamController<List<ConnectivityResult>>(sync: true);
    var times = 0;
    final service = ReconnectService(changes.stream)..start(() => times++);
    changes.add([ConnectivityResult.wifi]);
    expect(times, 0, reason: 'was never offline');
    changes.add([ConnectivityResult.none]);
    expect(times, 0);
    changes.add([ConnectivityResult.mobile]);
    changes.add([ConnectivityResult.wifi]);
    expect(times, 1, reason: 'mobile to wifi is not a reconnection');
    changes.add([ConnectivityResult.none]);
    changes.add([ConnectivityResult.wifi]);
    expect(times, 2);
    service.stop();
    await changes.close();
  });
}
