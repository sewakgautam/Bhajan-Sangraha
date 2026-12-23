import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';

import 'mandali_links.dart';

/// Routes an incoming mandali link to the join flow.
///
/// Covers both cases: the app being launched cold by a link, and a link
/// arriving while it is already running.
class DeepLinkService {
  DeepLinkService._();
  static final DeepLinkService instance = DeepLinkService._();

  final _appLinks = AppLinks();
  StreamSubscription<Uri>? _sub;

  /// Called with a mandali code when one is scanned or tapped. Set by the
  /// widget that owns a Navigator, since this service has no context.
  void Function(String code)? onMandaliCode;

  Future<void> start() async {
    // A link that launched the app from cold.
    try {
      final initial = await _appLinks.getInitialLink();
      if (initial != null) _handle(initial);
    } catch (e) {
      // Still listen for the next one.
      debugPrint('Initial link not read: $e');
    }

    _sub ??= _appLinks.uriLinkStream.listen(_handle, onError: (_) {});
  }

  void _handle(Uri uri) {
    final code = parseMandaliCode(uri.toString());
    if (code != null) onMandaliCode?.call(code);
  }

  Future<void> dispose() async {
    await _sub?.cancel();
    _sub = null;
  }
}

/// Wires the service to a Navigator and opens the join flow when a link
/// arrives. Mounted once, near the root.
mixin MandaliLinkHandler<T extends StatefulWidget> on State<T> {
  /// Implemented by the host to push the join flow.
  Future<void> openMandali(String code);

  void startMandaliLinks() {
    DeepLinkService.instance.onMandaliCode = (code) {
      if (mounted) openMandali(code);
    };
    DeepLinkService.instance.start();
  }
}
