import 'dart:io';

import 'package:bhajan_sangraha/models/mandali.dart';
import 'package:bhajan_sangraha/services/hive_service.dart';
import 'package:bhajan_sangraha/services/mandali_changes.dart';
import 'package:bhajan_sangraha/services/mandali_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

void main() {
  final now = DateTime(2026, 12, 23, 17, 30);

  MandaliSession session(
    String id,
    DateTime at, {
    SessionStatus status = SessionStatus.upcoming,
    String venue = 'राम को घरमा',
    bool isMandir = false,
  }) => MandaliSession(
    id: id,
    scheduledAt: at,
    venueLabel: venue,
    status: status,
    isMandir: isMandir,
  );

  group('marking a kirtan ongoing', () {
    test('works half an hour early', () {
      final s = session(
        'a',
        now.add(const Duration(minutes: 30)),
        status: SessionStatus.ongoing,
      );
      expect(s.effectiveStatus(now), SessionStatus.ongoing);
    });

    test('does not make a kirtan weeks away look under way', () {
      final s = session(
        'a',
        now.add(const Duration(days: 14)),
        status: SessionStatus.ongoing,
      );
      expect(s.effectiveStatus(now), SessionStatus.upcoming);
      expect(s.canStart(now), isFalse);
    });

    test('is offered on the day, and not once it has begun', () {
      expect(
        session('a', now.add(const Duration(minutes: 30))).canStart(now),
        isTrue,
      );
      expect(
        session('a', now.subtract(const Duration(minutes: 5))).canStart(now),
        isFalse,
      );
    });

    test('still ends by the clock', () {
      final s = session(
        'a',
        now.subtract(const Duration(hours: 3)),
        status: SessionStatus.ongoing,
      );
      expect(s.effectiveStatus(now), SessionStatus.done);
    });
  });

  group('what is announced as changed', () {
    late Directory dir;
    final changes = MandaliChanges.instance;

    setUp(() async {
      dir = Directory.systemTemp.createTempSync('mandali_programme_test');
      await HiveService.instance.init(testPath: dir.path);
    });
    tearDown(() async {
      await Hive.deleteFromDisk();
      dir.deleteSync(recursive: true);
    });

    test('a past kirtan leaving the programme is not a cancellation', () {
      changes.diffAndStore('M', [
        session('old', now.subtract(const Duration(days: 7))),
        session('next', now.add(const Duration(days: 1))),
      ], now: now);
      final found = changes.diffAndStore('M', [
        session('next', now.add(const Duration(days: 1))),
      ], now: now);
      expect(found, isEmpty);
    });

    test('a future one leaving it is', () {
      changes.diffAndStore('M', [
        session('next', now.add(const Duration(days: 1))),
      ], now: now);
      final found = changes.diffAndStore('M', [], now: now);
      expect(found.single.kind, MandaliChangeKind.cancelled);
      expect(found.single.venue, 'राम को घरमा');
    });

    test('a venue containing the separator is read back whole', () {
      changes.diffAndStore('M', [
        session('next', now.add(const Duration(days: 1)), venue: 'घर | माथि'),
      ], now: now);
      final found = changes.diffAndStore('M', [], now: now);
      expect(found.single.venue, 'घर | माथि');
    });
  });

  group('names', () {
    test('are trimmed and otherwise left alone', () {
      expect(MandaliService.cleanName('  सीता माया '), 'सीता माया');
    });

    test('are cut to what the rules accept, never mid-character', () {
      final cut = MandaliService.cleanName('क्षि' * 40);
      expect(cut.length, lessThanOrEqualTo(MandaliService.maxNameLength));
      expect(cut.replaceAll('क्षि', ''), isEmpty);
    });
  });
}
