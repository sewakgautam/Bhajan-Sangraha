import 'dart:async';
import 'dart:io';

import 'package:bhajan_sangraha/services/hive_service.dart';
import 'package:bhajan_sangraha/services/identity_transfer.dart';
import 'package:bhajan_sangraha/services/join_requests.dart';
import 'package:bhajan_sangraha/services/mandali_service.dart';
import 'package:bhajan_sangraha/services/my_mandalis.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

/// A wrong turn here either opens a mandali to somebody who was never added
/// or takes one away from somebody who is in it.
void main() {
  late Directory tempDir;
  String? uid;
  final my = MyMandalis.instance;
  final asks = JoinRequests.instance;
  final answers = <String, MandaliStanding>{};

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('join_requests_test');
    await HiveService.instance.init(testPath: tempDir.path);
    uid = 'maya';
    my.uidProvider = () => uid;
    my.writeAccountList = (_, _) async {};
    answers.clear();
    asks.standing = (id) async =>
        answers[id] ?? (throw TimeoutException('offline'));
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    tempDir.deleteSync(recursive: true);
  });

  test('waiting is not being in', () async {
    await asks.put(const PendingJoin(id: 'AAAA', name: 'A'));
    answers['AAAA'] = MandaliStanding.waiting;
    expect(await asks.reconcile(), isEmpty);
    expect(asks.isWaiting('AAAA'), isTrue);
    expect(my.ids, isEmpty);
  });

  test('being added moves it to the mandalis, once', () async {
    await asks.put(const PendingJoin(id: 'AAAA', name: 'A'));
    answers['AAAA'] = MandaliStanding.member;
    expect((await asks.reconcile()).single.name, 'A');
    expect(asks.all, isEmpty);
    expect(my.ids, ['AAAA']);
    expect(await asks.reconcile(), isEmpty);
  });

  test('a no is kept until put away, and asking again replaces it', () async {
    await asks.put(const PendingJoin(id: 'AAAA', name: 'A'));
    answers['AAAA'] = MandaliStanding.none;
    await asks.reconcile();
    expect(asks.all.single.declined, isTrue);
    expect(asks.isWaiting('AAAA'), isFalse);
    await asks.put(const PendingJoin(id: 'AAAA', name: 'A'));
    expect(asks.all.single.declined, isFalse);
  });

  test('no connection changes nothing', () async {
    await my.add('BBBB');
    await asks.put(const PendingJoin(id: 'AAAA', name: 'A'));
    expect(await asks.reconcile(), isEmpty);
    expect(asks.isWaiting('AAAA'), isTrue);
    expect(my.ids, ['BBBB']);
  });

  test('a mandali the person was taken out of leaves the phone', () async {
    await my.add('BBBB');
    await my.add('CCCC');
    answers['BBBB'] = MandaliStanding.none;
    answers['CCCC'] = MandaliStanding.member;
    await asks.reconcile();
    expect(my.ids, ['CCCC']);
  });

  test('nothing is decided while an identity is still being moved', () async {
    await my.add('BBBB');
    await asks.put(const PendingJoin(id: 'AAAA', name: 'A'));
    IdentityTransfer.instance.callFunction = (_, _) async => {'token': 't'};
    await IdentityTransfer.instance.prepare();
    uid = 'maya-google';
    await my.add('BBBB');
    answers['BBBB'] = MandaliStanding.none;
    await asks.reconcile();
    expect(my.ids, ['BBBB']);

    await IdentityTransfer.instance.claim();
    expect(asks.isWaiting('AAAA'), isTrue, reason: 'the request came along');
  });

  test('signing out while the answers are on their way', () async {
    await asks.put(const PendingJoin(id: 'AAAA', name: 'A'));
    asks.standing = (_) async {
      uid = 'somebody-else';
      return MandaliStanding.member;
    };
    expect(await asks.reconcile(), isEmpty);
    expect(my.ids, isEmpty);
  });

  test('a representative is told about each person once', () async {
    expect(await asks.markSeen('AAAA', ['a', 'b']), 2);
    expect(await asks.markSeen('AAAA', ['a', 'b']), 0);
    expect(await asks.markSeen('AAAA', ['b', 'c']), 1);
    expect(await asks.markSeen('AAAA', []), 0);
    expect(await asks.markSeen('AAAA', ['b']), 1, reason: 'asked again');
  });
}
