import 'dart:io';

import 'package:bhajan_sangraha/models/mandali.dart';
import 'package:bhajan_sangraha/services/hive_service.dart';
import 'package:bhajan_sangraha/services/mandali_cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

/// The mandali screens draw their first frame from this cache, so anything
/// it drops on the way to disk is a field that silently goes missing while
/// the device is offline.
void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('mandali_cache_test');
    await HiveService.instance.init(testPath: tempDir.path);
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    tempDir.deleteSync(recursive: true);
  });

  final cache = MandaliCache.instance;

  test('a mandali survives the round trip with every field intact', () async {
    final until = DateTime.fromMillisecondsSinceEpoch(1800000000000);
    await cache.saveMandali(
      Mandali(
        id: 'ABCD2345',
        name: 'गाउँ मण्डली',
        createdBy: 'uid-1',
        admins: const ['uid-1', 'uid-2'],
        mode: MandaliMode.random,
        memberCount: 7,
        suspendedUntil: until,
        suspendReason: 'गाउँमा घटना',
      ),
    );

    final back = cache.mandali('ABCD2345')!;
    expect(back.id, 'ABCD2345');
    expect(back.name, 'गाउँ मण्डली');
    expect(back.createdBy, 'uid-1');
    expect(back.admins, ['uid-1', 'uid-2']);
    expect(back.mode, MandaliMode.random);
    expect(back.memberCount, 7);
    expect(back.suspendedUntil, until);
    expect(back.suspendReason, 'गाउँमा घटना');
    // The pause has to still read as a pause after a restart, or a paused
    // mandali starts sending reminders again the moment the app reopens.
    expect(back.isSuspended, isTrue);
  });

  test('a mandali with no pause set comes back unpaused', () async {
    await cache.saveMandali(
      const Mandali(
        id: 'E1',
        name: 'A',
        createdBy: 'u',
        admins: ['u'],
        mode: MandaliMode.line,
      ),
    );
    final back = cache.mandali('E1')!;
    expect(back.suspendedUntil, isNull);
    expect(back.isSuspended, isFalse);
  });

  test('members keep position, admin flag and house label', () async {
    await cache.saveMembers('M1', const [
      MandaliMember(
        uid: 'a',
        name: 'देवी कुमारी',
        position: 1,
        isAdmin: true,
        houseLabel: 'तल्लो घर',
      ),
      MandaliMember(uid: 'b', name: 'राम', position: 2, isAdmin: false),
    ]);

    final back = cache.members('M1')!;
    expect(back, hasLength(2));
    expect(back[0].name, 'देवी कुमारी');
    expect(back[0].position, 1);
    expect(back[0].isAdmin, isTrue);
    expect(back[0].houseLabel, 'तल्लो घर');
    expect(back[0].venue, 'तल्लो घर');
    // No label, so the venue falls back to a place you GO to —
    // "<name> को घरमा", not the bare noun. Every line it appears in reads
    // as a sentence: "अर्को हप्ता राम को घरमा".
    expect(back[1].venue, 'राम को घरमा');
    expect(back[1].isAdmin, isFalse);
    expect(back[1].position, 2);
  });

  test('a member with no position stays positionless', () async {
    await cache.saveMembers('M2', const [
      MandaliMember(uid: 'z', name: 'नयाँ', position: null, isAdmin: false),
    ]);
    expect(cache.members('M2')!.single.position, isNull);
  });

  test('sessions keep their time, status and duration', () async {
    final at = DateTime.fromMillisecondsSinceEpoch(1700000000000);
    await cache.saveSessions('S1', [
      MandaliSession(
        id: 's-1',
        scheduledAt: at,
        venueLabel: 'हरिको घर',
        status: SessionStatus.done,
        isMandir: false,
        hostUid: 'a',
        note: 'साँझ ७ बजे',
        durationMinutes: 90,
      ),
      const MandaliSession(
        id: 's-2',
        scheduledAt: null,
        venueLabel: 'मन्दिर',
        status: SessionStatus.upcoming,
        isMandir: true,
      ),
    ]);

    final back = cache.sessions('S1')!;
    expect(back, hasLength(2));
    expect(back[0].scheduledAt, at);
    expect(back[0].venueLabel, 'हरिको घर');
    expect(back[0].status, SessionStatus.done);
    expect(back[0].hostUid, 'a');
    expect(back[0].note, 'साँझ ७ बजे');
    expect(back[0].durationMinutes, 90);
    // endsAt is derived, so a wrong duration would shift when the "it has
    // finished" notification fires.
    expect(back[0].endsAt, at.add(const Duration(minutes: 90)));
    expect(back[1].scheduledAt, isNull);
    expect(back[1].isMandir, isTrue);
    expect(back[1].durationMinutes, 120);
  });

  test('a done session stays done regardless of the clock', () async {
    await cache.saveSessions('S2', [
      MandaliSession(
        id: 'x',
        scheduledAt: DateTime.now().add(const Duration(days: 3)),
        venueLabel: 'v',
        status: SessionStatus.done,
        isMandir: false,
      ),
    ]);
    expect(cache.sessions('S2')!.single.effectiveStatus(), SessionStatus.done);
  });

  test('nothing cached reads as null, not an empty list', () {
    expect(cache.mandali('nope'), isNull);
    expect(cache.members('nope'), isNull);
    expect(cache.sessions('nope'), isNull);
    expect(cache.freshAt('nope'), isNull);
  });

  test('many() returns only what is cached, sorted by name', () async {
    await cache.saveMandali(
      const Mandali(
        id: 'b',
        name: 'ख',
        createdBy: 'u',
        admins: ['u'],
        mode: MandaliMode.line,
      ),
    );
    await cache.saveMandali(
      const Mandali(
        id: 'a',
        name: 'क',
        createdBy: 'u',
        admins: ['u'],
        mode: MandaliMode.line,
      ),
    );
    final list = cache.many(['b', 'a', 'missing']);
    expect(list.map((m) => m.id), ['a', 'b']);
  });

  test('forget drops one mandali and leaves the others', () async {
    for (final id in ['keep', 'drop']) {
      await cache.saveMandali(
        Mandali(
          id: id,
          name: id,
          createdBy: 'u',
          admins: const ['u'],
          mode: MandaliMode.line,
        ),
      );
      await cache.saveSessions(id, const [
        MandaliSession(
          id: 's',
          scheduledAt: null,
          venueLabel: 'v',
          status: SessionStatus.upcoming,
          isMandir: false,
        ),
      ]);
    }
    await cache.forget('drop');
    expect(cache.mandali('drop'), isNull);
    expect(cache.sessions('drop'), isNull);
    expect(cache.mandali('keep'), isNotNull);
    expect(cache.sessions('keep'), isNotNull);
  });

  test('pruneTo removes mandalis the device has left', () async {
    for (final id in ['stay', 'gone']) {
      await cache.saveMandali(
        Mandali(
          id: id,
          name: id,
          createdBy: 'u',
          admins: const ['u'],
          mode: MandaliMode.line,
        ),
      );
    }
    await cache.pruneTo(['stay']);
    expect(cache.mandali('stay'), isNotNull);
    expect(cache.mandali('gone'), isNull);
  });

  test('pruneTo leaves unrelated meta keys alone', () async {
    await HiveService.instance.metaBox.put('app_locale', 'ne');
    await HiveService.instance.metaBox.put('mandali.joined', ['stay']);
    await cache.saveMandali(
      const Mandali(
        id: 'stay',
        name: 'A',
        createdBy: 'u',
        admins: ['u'],
        mode: MandaliMode.line,
      ),
    );
    await cache.pruneTo(['stay']);
    // The cache shares the meta box with the locale and the joined-ids list;
    // pruning must not reach them.
    expect(HiveService.instance.metaBox.get('app_locale'), 'ne');
    expect(HiveService.instance.metaBox.get('mandali.joined'), ['stay']);
    expect(cache.mandali('stay'), isNotNull);
  });

  test('freshAt is set when something is cached', () async {
    final before = DateTime.now().subtract(const Duration(seconds: 2));
    await cache.saveMandali(
      const Mandali(
        id: 'T',
        name: 'A',
        createdBy: 'u',
        admins: ['u'],
        mode: MandaliMode.line,
      ),
    );
    final at = cache.freshAt('T');
    expect(at, isNotNull);
    expect(at!.isAfter(before), isTrue);
  });

  test('a map written by an older build does not throw', () async {
    // Only the fields an early version happened to store.
    await HiveService.instance.metaBox.put('mandali.cache.m.OLD', {
      'id': 'OLD',
      'name': 'पुरानो',
    });
    final back = cache.mandali('OLD');
    expect(back, isNotNull);
    expect(back!.name, 'पुरानो');
    // Missing fields fall back to defaults rather than taking the box down.
    expect(back.admins, isEmpty);
    expect(back.mode, MandaliMode.line);
    expect(back.memberCount, 0);
  });

  test('a corrupt entry reads as absent instead of throwing', () async {
    await HiveService.instance.metaBox.put('mandali.cache.m.BAD', 'not a map');
    expect(cache.mandali('BAD'), isNull);
    await HiveService.instance.metaBox.put('mandali.cache.ses.BAD', 42);
    expect(cache.sessions('BAD'), isNull);
  });
}
