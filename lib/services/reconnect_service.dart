import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';

/// Tells the app when it is worth trying the network again: the phone has
/// come back online, or somebody has come back to the app after a while.
class ReconnectService {
  ReconnectService([this._changes]);

  static final ReconnectService instance = ReconnectService();

  /// Switching to another app and straight back is not worth a sync.
  static const _awayLongEnough = Duration(minutes: 5);

  final Stream<List<ConnectivityResult>>? _changes;
  StreamSubscription<List<ConnectivityResult>>? _sub;
  AppLifecycleListener? _lifecycle;
  bool _offline = false;
  DateTime? _leftAt;

  void start(void Function() onBack) {
    _sub ??= (_changes ?? Connectivity().onConnectivityChanged).listen((now) {
      final offline = now.every((r) => r == ConnectivityResult.none);
      if (_offline && !offline) onBack();
      _offline = offline;
    }, onError: (_) {});
    _lifecycle ??= AppLifecycleListener(
      onHide: () => _leftAt = DateTime.now(),
      onShow: () {
        final left = _leftAt;
        if (left != null &&
            DateTime.now().difference(left) >= _awayLongEnough) {
          onBack();
        }
      },
    );
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
    _lifecycle?.dispose();
    _lifecycle = null;
  }
}
