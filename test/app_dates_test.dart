import 'dart:io';

import 'package:bhajan_sangraha/services/hive_service.dart';
import 'package:bhajan_sangraha/services/prefs_service.dart';
import 'package:bhajan_sangraha/utils/app_dates.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

/// 2026-12-01 is a Tuesday and is Mangsir 15, 2083 in Bikram Sambat.
/// Every expectation below is anchored to that one day.
void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = Directory.systemTemp.createTempSync('app_dates_test');
    await HiveService.instance.init(testPath: tempDir.path);
    await CalendarController.instance.setSystem(CalendarSystem.bikramSambat);
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    tempDir.deleteSync(recursive: true);
  });

  const ne = Locale('ne');
  const en = Locale('en');
  final evening = DateTime(2026, 12, 1, 19, 0);

  Future<void> useBs() =>
      CalendarController.instance.setSystem(CalendarSystem.bikramSambat);
  Future<void> useAd() =>
      CalendarController.instance.setSystem(CalendarSystem.gregorian);

  test('Bikram Sambat is the default', () async {
    // Nothing stored: a fresh install must land on BS, not AD.
    expect(PrefsService.instance.getCalendar(), CalendarSystem.bikramSambat);
  });

  test('BS in Nepali', () async {
    await useBs();
    expect(AppDates.date(evening, ne), 'मंसिर १५, २०८३');
    expect(AppDates.dateWithWeekday(evening, ne), 'मंगलबार, मंसिर १५, २०८३');
    expect(AppDates.shortDate(evening, ne), 'मंगलबार, मंसिर १५');
    expect(AppDates.year(evening, ne), '२०८३');
  });

  test('BS in English keeps Latin script', () async {
    await useBs();
    expect(AppDates.date(evening, en), 'Mangsir 15, 2083');
    expect(AppDates.shortDate(evening, en), 'Tuesday, Mangsir 15');
  });

  test('AD in Nepali uses Nepali month and weekday names', () async {
    await useAd();
    // Not "December १, २०२६": intl has no 'ne' symbols, so mixing the two
    // scripts is the failure mode to guard against.
    expect(AppDates.date(evening, ne), 'डिसेम्बर १, २०२६');
    expect(AppDates.shortDate(evening, ne), 'मंगलबार, डिसेम्बर १');
    expect(AppDates.year(evening, ne), '२०२६');
  });

  test('AD in English', () async {
    await useAd();
    expect(AppDates.date(evening, en), 'December 1, 2026');
    expect(AppDates.shortDate(evening, en), 'Tue, Dec 1');
  });

  group('the time is never taken from the converted value', () {
    // toNepaliDateTime() adds Nepal's +05:45 to whatever it is handed, so a
    // 7pm kirtan formatted from it came out as 1:15am the following day.
    test('a 7pm kirtan reads as 7pm, not past midnight', () async {
      await useBs();
      expect(AppDates.time(evening, en), '7:00 PM');
      expect(AppDates.time(evening, ne), '७:०० बेलुका');
    });

    test('the date does not roll over late in the evening', () async {
      await useBs();
      for (final hour in [0, 6, 12, 19, 23]) {
        final dt = DateTime(2026, 12, 1, hour, 30);
        expect(
          AppDates.date(dt, ne),
          'मंसिर १५, २०८३',
          reason: 'hour $hour shifted the calendar date',
        );
      }
    });

    test('midnight and noon both stay on the same day', () async {
      await useBs();
      expect(AppDates.time(DateTime(2026, 12, 1, 0, 5), en), '12:05 AM');
      expect(AppDates.time(DateTime(2026, 12, 1, 12, 5), en), '12:05 PM');
    });
  });

  test('the Nepali part of day follows the hour', () async {
    String at(int h) => AppDates.time(DateTime(2026, 12, 1, h), ne);
    expect(at(7), contains('बिहान'));
    expect(at(13), contains('दिउँसो'));
    expect(at(18), contains('बेलुका'));
    expect(at(22), contains('राति'));
    expect(at(2), contains('राति'));
  });

  test('BS month and year boundaries', () async {
    await useBs();
    // Poush 1 of 2083.
    expect(AppDates.date(DateTime(2026, 12, 16), en), 'Poush 1, 2083');
    // The last day before the Nepali new year rolls the year over.
    expect(AppDates.year(DateTime(2026, 4, 14), en), '2082');
    expect(AppDates.year(DateTime(2026, 4, 16), en), '2083');
  });

  test('dateAndTime joins the two with a separator', () async {
    await useBs();
    expect(
      AppDates.dateAndTime(evening, ne),
      'मंगलबार, मंसिर १५ · ७:०० बेलुका',
    );
  });

  test('a Nepali date never contains an ASCII digit', () async {
    // The unit tests asserted the exact Devanagari string and passed, while
    // the running app showed "मंसिर 15, 2083" from the same call: whether
    // NepaliDateFormat converts digits depends on library global state. This
    // asserts the property rather than one formatting of it, so it holds
    // however that library behaves.
    final ascii = RegExp(r'[0-9]');
    for (final cal in CalendarSystem.values) {
      await CalendarController.instance.setSystem(cal);
      for (final dt in [
        DateTime(2026, 12, 1, 19, 0),
        DateTime(2026, 4, 14, 6, 5),
        DateTime(2027, 1, 1, 0, 30),
      ]) {
        for (final s in [
          AppDates.date(dt, ne),
          AppDates.dateWithWeekday(dt, ne),
          AppDates.shortDate(dt, ne),
          AppDates.time(dt, ne),
          AppDates.dateAndTime(dt, ne),
          AppDates.year(dt, ne),
          AppDates.number(42, ne),
        ]) {
          expect(
            ascii.hasMatch(s),
            isFalse,
            reason: '\'$s\' has Latin digits in the Nepali locale ($cal)',
          );
        }
      }
    }
  });

  test('the calendar label names the system in the right script', () async {
    await useBs();
    expect(AppDates.calendarLabel(ne), 'वि.सं.');
    expect(AppDates.calendarLabel(en), 'BS');
    await useAd();
    expect(AppDates.calendarLabel(ne), 'ई.सं.');
    expect(AppDates.calendarLabel(en), 'AD');
  });

  test('the choice survives a restart', () async {
    await useAd();
    expect(PrefsService.instance.getCalendar(), CalendarSystem.gregorian);
    // A value written by a build that did not know this setting.
    await HiveService.instance.metaBox.put('calendar_system', 'nonsense');
    expect(PrefsService.instance.getCalendar(), CalendarSystem.bikramSambat);
  });
}
