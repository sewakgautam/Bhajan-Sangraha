import 'dart:io';

import 'package:bhajan_sangraha/services/hive_service.dart';
import 'package:bhajan_sangraha/services/identity_transfer.dart';
import 'package:bhajan_sangraha/services/my_mandalis.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

/// Signing in with a Google account that already exists as its own Firebase
/// user cannot keep the anonymous uid, so the mandali membership keyed to it
/// has to be carried across instead. The move happens in two legs — one
/// authenticated as each uid — and the gap between them is exactly where a
/// dropped connection or a killed app would strand somebody's membership
/// under a uid nobody can ever sign into again. These tests are about that
/// gap, not about the Firestore writes, which the function does.
void main() {
  late Directory tempDir;
  String? uid;
  final transfer = IdentityTransfer.instance;
  final my = MyMandalis.instance;

  // What the device asked for, so a test can assert on the call itself.
  late List<({String name, Map<String, dynamic> args})> calls;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('identity_transfer_test');
    await HiveService.instance.init(testPath: tempDir.path);
    uid = 'anon-a';
    my.uidProvider = () => uid;
    calls = [];
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    tempDir.deleteSync(recursive: true);
  });

  void respond(Map<String, dynamic> Function(String name) handler) {
    transfer.callFunction = (name, args) async {
      calls.add((name: name, args: args));
      return handler(name);
    };
  }

  void fail(Object error) {
    transfer.callFunction = (name, args) async {
      calls.add((name: name, args: args));
      throw error;
    };
  }

  test('the mandali list travels with the token, not with the uid', () async {
    await my.add('AAAA1111');
    await my.add('BBBB2222');

    respond((_) => {'token': 'tok-1'});
    expect(await transfer.prepare(), isTrue);

    // The ids have to be captured while the OLD uid is still current: the
    // local list is uid-scoped, so a moment later it reads empty.
    expect(calls.single.name, 'prepareIdentityTransfer');
    expect(calls.single.args['mandaliIds'], ['AAAA1111', 'BBBB2222']);

    // Firebase hands the device a different uid.
    uid = 'real-b';
    expect(my.ids, isEmpty, reason: 'the new account starts with nothing');

    respond((_) => {'moved': ['AAAA1111', 'BBBB2222']});
    expect(await transfer.claim(), isTrue);

    expect(
      my.ids,
      ['AAAA1111', 'BBBB2222'],
      reason: 'both groups must show up under the uid that now owns them',
    );
    expect(transfer.hasPending, isFalse);
  });

  test('a dropped connection keeps the transfer, it does not lose it', () async {
    await my.add('AAAA1111');
    respond((_) => {'token': 'tok-1'});
    await transfer.prepare();

    uid = 'real-b';
    fail(Exception('network'));
    expect(await transfer.claim(), isFalse);

    expect(
      transfer.hasPending,
      isTrue,
      reason: 'the only record of the old uid must survive to be retried',
    );
    expect(my.ids, isEmpty, reason: 'nothing is claimed until the move is');

    // Next launch, back online.
    respond((_) => {'moved': ['AAAA1111']});
    await transfer.claimPendingIfAny();
    expect(my.ids, ['AAAA1111']);
    expect(transfer.hasPending, isFalse);
  });

  test('a token already claimed is a success, so retrying settles', () async {
    await my.add('AAAA1111');
    respond((_) => {'token': 'tok-1'});
    await transfer.prepare();
    uid = 'real-b';

    // The function did the work; only the reply was lost. Claiming again
    // must not look like a failure, or the device retries for ever.
    respond((_) => {'moved': <String>[], 'alreadyClaimed': true});
    expect(await transfer.claim(), isTrue);
    expect(my.ids, ['AAAA1111']);
    expect(transfer.hasPending, isFalse);
  });

  test('a transfer that can never complete is given up on', () async {
    respond((_) => {'token': 'tok-1'});
    await transfer.prepare();
    uid = 'real-b';

    fail(FirebaseFunctionsException(code: 'deadline-exceeded', message: 'old'));
    expect(await transfer.claim(), isFalse);
    expect(
      transfer.hasPending,
      isFalse,
      reason: 'an expired token would otherwise be retried on every launch',
    );
  });

  test('no token means nothing to do, not a failure', () async {
    expect(transfer.hasPending, isFalse);
    expect(await transfer.claim(), isTrue);
    await transfer.claimPendingIfAny();
    expect(calls, isEmpty, reason: 'the normal sign-in must not call out');
  });

  test('a refused prepare leaves nothing behind to claim', () async {
    await my.add('AAAA1111');
    fail(Exception('network'));
    expect(await transfer.prepare(), isFalse);
    expect(
      transfer.hasPending,
      isFalse,
      reason: 'a token that was never minted must not be presented later',
    );
  });

  test('a prepare with no groups still works', () async {
    respond((_) => {'token': 'tok-1'});
    expect(await transfer.prepare(), isTrue);
    expect(calls.single.args['mandaliIds'], isEmpty);

    uid = 'real-b';
    respond((_) => {'moved': <String>[]});
    expect(await transfer.claim(), isTrue);
    expect(my.ids, isEmpty);
  });
}
