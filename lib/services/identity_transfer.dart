import 'package:cloud_functions/cloud_functions.dart';

import 'hive_service.dart';
import 'join_requests.dart';
import 'my_mandalis.dart';

/// Carries an anonymous identity's mandali membership onto a real account.
///
/// Firebase Auth cannot merge two uids. If someone signs in with a Google
/// account that already exists as its own Firebase user, the anonymous
/// identity the mandali feature gave this device cannot be upgraded in
/// place — the only way in is to sign in as the account that exists, which
/// abandons the anonymous uid.
///
/// The uid is lost either way. What must NOT be lost is what is keyed to
/// it: the member row carrying the person's name and their position in the
/// kirtan line, their representative rights, and their kirtan rsvps. This
/// moves all of it, so signing in costs nothing and needs no warning.
///
/// Both legs are needed because each can only be authenticated as one of
/// the two uids. [prepare] runs as the anonymous uid and gets a one-time
/// token; [claim] runs as the real account and presents it. The token is
/// kept on the device in between, so an app killed between the legs — or a
/// connection that drops — retries on the next launch rather than leaving
/// the membership stranded under a uid nobody can sign into again.
///
/// Nothing is deleted before its replacement exists: see
/// claimIdentityTransfer in functions/index.js.
class IdentityTransfer {
  IdentityTransfer._();
  static final IdentityTransfer instance = IdentityTransfer._();

  static const _tokenKey = 'identity_transfer.token';
  static const _idsKey = 'identity_transfer.mandali_ids';
  static const _asksKey = 'identity_transfer.mandali_requests';

  /// Injectable so the orchestration can be tested without Firebase.
  Future<Map<String, dynamic>> Function(String name, Map<String, dynamic> args)
  callFunction = (name, args) async {
    final result = await FirebaseFunctions.instance
        .httpsCallable(
          name,
          // The default is a minute, spent behind a sign-in button that
          // looks dead. An unfinished move is picked up on the next launch.
          options: HttpsCallableOptions(timeout: const Duration(seconds: 20)),
        )
        .call<Map<String, dynamic>>(args);
    return result.data;
  };

  bool get hasPending =>
      (HiveService.instance.metaBox.get(_tokenKey) as String?)?.isNotEmpty ??
      false;

  /// Mints the token, while still signed in as the anonymous uid.
  ///
  /// The mandali ids come from this device: there is no way to ask Firestore
  /// which groups a uid is in without a collection-group index, which is
  /// the same reason [MyMandalis] keeps the list locally. They are stored
  /// alongside the token because the local list is uid-scoped and so will
  /// read empty the moment the new account takes over.
  ///
  /// Returns false if the token could not be obtained, in which case the
  /// caller should not go ahead with the switch.
  Future<bool> prepare() async {
    final ids = MyMandalis.instance.ids;
    // Requests still waiting for an answer move the same way.
    final asks = {
      for (final p in JoinRequests.instance.all)
        if (!p.declined) p.id: p.name,
    };
    try {
      final data = await callFunction('prepareIdentityTransfer', {
        'mandaliIds': [...ids, ...asks.keys.where((id) => !ids.contains(id))],
      });
      final token = data['token'];
      if (token is! String || token.isEmpty) return false;
      final box = HiveService.instance.metaBox;
      await box.put(_tokenKey, token);
      await box.put(_idsKey, ids);
      await box.put(_asksKey, asks);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Performs the move, once signed in as the real account.
  ///
  /// Safe to call when there is nothing pending, and safe to call twice:
  /// the function reports an already-claimed token as success, because a
  /// reply lost on the way back must not look like a failure and send the
  /// device round again forever.
  Future<bool> claim() async {
    final box = HiveService.instance.metaBox;
    final token = box.get(_tokenKey) as String?;
    if (token == null || token.isEmpty) return true;

    try {
      await callFunction('claimIdentityTransfer', {'token': token});
    } on FirebaseFunctionsException catch (e) {
      // Gone or too old to use. Keeping it would mean retrying on every
      // launch for a transfer that can never complete.
      if (e.code == 'not-found' || e.code == 'deadline-exceeded') {
        await _clear();
      }
      return false;
    } catch (_) {
      // Almost certainly offline. Keep the token and try again later.
      return false;
    }

    // The local list is scoped by uid, so the new account starts with an
    // empty Mandali tab even though the membership has just been moved to
    // it. Carry the ids across under the uid that now owns them.
    final ids = box.get(_idsKey);
    if (ids is List) {
      for (final id in ids) {
        if (id is String && id.isNotEmpty) {
          await MyMandalis.instance.add(id);
        }
      }
    }
    final asks = box.get(_asksKey);
    if (asks is Map) {
      for (final MapEntry(:key, :value) in asks.entries) {
        await JoinRequests.instance.put(
          PendingJoin(id: '$key', name: '$value'),
        );
      }
    }
    await _clear();
    return true;
  }

  /// Retries a transfer left half-done by a crash or a lost connection.
  /// Called on launch; does nothing in the normal case.
  Future<void> claimPendingIfAny() async {
    if (!hasPending) return;
    await claim();
  }

  Future<void> _clear() async {
    final box = HiveService.instance.metaBox;
    await box.delete(_tokenKey);
    await box.delete(_idsKey);
    await box.delete(_asksKey);
  }
}
