import 'dart:io';

import 'package:bhajan_sangraha/services/hive_service.dart';
import 'package:bhajan_sangraha/services/my_mandalis.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

/// The joined-mandali list is scoped by uid. If that scoping is wrong, one
/// account sees another's groups, or signing out leaves a group on screen
/// that the device is no longer a member of.
void main() {
  late Directory tempDir;
  String? uid;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('my_mandalis_test');
    await HiveService.instance.init(testPath: tempDir.path);
    uid = 'user-a';
    MyMandalis.instance.uidProvider = () => uid;
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    tempDir.deleteSync(recursive: true);
  });

  final my = MyMandalis.instance;

  test('ids are kept per account', () async {
    await my.add('AAAA1111');
    expect(my.ids, ['AAAA1111']);

    uid = 'user-b';
    expect(my.ids, isEmpty, reason: 'B must not see A\'s mandali');
    await my.add('BBBB2222');
    expect(my.ids, ['BBBB2222']);

    uid = 'user-a';
    expect(my.ids, ['AAAA1111'], reason: 'A gets its own list back');
  });

  test('signed out shows nothing, and signing back in restores it', () async {
    await my.add('AAAA1111');
    // Signing out leaves no uid at all.
    uid = null;
    expect(my.ids, isEmpty);
    expect(my.has('AAAA1111'), isFalse);
    expect(my.last, isNull);

    uid = 'user-a';
    expect(my.ids, ['AAAA1111']);
    expect(my.last, 'AAAA1111');
  });

  test('writes while signed out are dropped, not misfiled', () async {
    uid = null;
    await my.add('CCCC3333');
    uid = 'user-a';
    expect(my.ids, isEmpty);
  });

  test('last follows the account', () async {
    await my.add('AAAA1111');
    await my.add('AAAA2222');
    expect(my.last, 'AAAA2222');

    uid = 'user-b';
    expect(my.last, isNull);
  });

  test('remove only affects the account that owns it', () async {
    await my.add('SHARED01');
    uid = 'user-b';
    await my.add('SHARED01');
    await my.remove('SHARED01');
    expect(my.ids, isEmpty);

    uid = 'user-a';
    expect(my.ids, ['SHARED01'], reason: 'B leaving must not remove A');
  });

  test('last falls back when the remembered one is gone', () async {
    await my.add('AAAA1111');
    await my.add('AAAA2222');
    await my.remove('AAAA2222');
    expect(my.last, 'AAAA1111');
  });

  test('an unscoped list from an older build is carried over once', () async {
    // What a pre-scoping install has on disk.
    await HiveService.instance.metaBox.put('mandali.joined', ['OLD12345']);
    await HiveService.instance.metaBox.put('mandali.last', 'OLD12345');

    expect(my.ids, ['OLD12345'], reason: 'the existing list must survive');
    expect(my.last, 'OLD12345');
    // And it belongs to whoever was signed in, not to everyone.
    uid = 'user-b';
    expect(my.ids, isEmpty);
    // The legacy keys are consumed, so it cannot be claimed twice.
    expect(HiveService.instance.metaBox.get('mandali.joined'), isNull);
  });

  test('migration does nothing when there is nothing to carry', () async {
    expect(my.ids, isEmpty);
    await my.add('NEW11111');
    expect(my.ids, ['NEW11111']);
  });
}
