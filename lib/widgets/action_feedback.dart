import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/identity_guard.dart';
import '../services/sync_service.dart';

/// Runs something that writes to a mandali, and says how it went.
///
/// [write] answers whether the server confirmed it, as the methods of
/// MandaliService do. Three outcomes, three messages: confirmed, which is
/// [done] or nothing when the screen already shows the change; saved here
/// but not sent, which matters because the others cannot see it yet; and
/// failed. Buttons used to fire these writes and forget them, so a refusal
/// or a dead connection looked exactly like a button that does nothing.
///
/// Returns true unless it failed.
Future<bool> runWrite(
  BuildContext context,
  Future<bool> Function() write, {
  String? done,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);
  void say(String message) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
  try {
    final sent = await write();
    if (!sent) {
      say(l10n.savedWillSend);
    } else if (done != null) {
      say(done);
    }
    return true;
  } catch (e) {
    debugPrint('Mandali write failed: $e');
    say(mandaliErrorMessage(e, l10n));
    return false;
  }
}

/// What to tell the person about [error]. Never the exception itself.
String mandaliErrorMessage(Object error, AppLocalizations l10n) =>
    switch (error) {
      SessionLostException() => l10n.sessionLost,
      TimeoutException() => l10n.signInOffline,
      _ => l10n.mandaliActionFailed,
    };

/// Pull-to-refresh for every list of texts. Says so when it did not work.
Future<void> refreshCorpus(BuildContext context) async {
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);
  if (await SyncService.instance.forceRefresh()) return;
  messenger.showSnackBar(SnackBar(content: Text(l10n.refreshFailed)));
}
