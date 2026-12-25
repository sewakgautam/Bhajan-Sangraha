import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';

import 'auth_service.dart';
import 'bookmark_service.dart';
import 'identity_transfer.dart';
import 'join_requests.dart';
import 'mandali_cache.dart';
import 'mandali_changes.dart';
import 'my_mandalis.dart';
import 'usage_tracker.dart';

/// Deletes the signed-in account: everything the server holds under it, then
/// everything this phone does.
///
/// The server part is `deleteAccount` in functions/index.js, because the
/// rules rightly do not let a phone touch most of it. It is safe to repeat,
/// so an attempt whose answer was lost can simply be made again.
///
/// Throws if the server did not confirm, with nothing changed on the phone.
class AccountDeletion {
  AccountDeletion._();
  static final AccountDeletion instance = AccountDeletion._();

  /// Injectable for tests.
  Future<void> Function(List<String> mandaliIds) callServer = (ids) =>
      FirebaseFunctions.instance
          .httpsCallable(
            'deleteAccount',
            options: HttpsCallableOptions(timeout: const Duration(seconds: 90)),
          )
          .call<Object?>({'mandaliIds': ids});

  Future<void> run() async {
    final uid = AuthService.instance.accountUid;
    if (uid == null) return;

    // Membership still waiting to be moved onto this account would otherwise
    // be left behind under the old identity.
    await IdentityTransfer.instance.claimPendingIfAny();
    final mandaliIds = {
      ...MyMandalis.instance.ids,
      for (final p in JoinRequests.instance.all) p.id,
    }.toList();

    // A usage report sent meanwhile would write the deleted rows back.
    UsageTracker.instance.held = true;
    try {
      await callServer(mandaliIds);
      await forgetOnThisPhone(uid, mandaliIds);
      await AuthService.instance.signOut(forget: true);
    } finally {
      UsageTracker.instance.held = false;
    }
  }

  Future<void> forgetOnThisPhone(String uid, List<String> mandaliIds) async {
    await BookmarkService.instance.forgetAccount(uid);
    await MyMandalis.instance.forgetAccount(uid);
    await JoinRequests.instance.forgetAccount(uid);
    for (final id in mandaliIds) {
      await MandaliCache.instance.forget(id);
      await MandaliChanges.instance.forget(id);
    }
  }
}
