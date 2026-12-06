import 'package:flutter/widgets.dart' show Locale;
import 'package:intl/intl.dart';
import 'package:nepali_utils/nepali_utils.dart';

import '../services/prefs_service.dart';

/// Every user-facing date in the app goes through here.
///
/// Two things vary independently:
///
///   * the calendar — Bikram Sambat (the default) or Gregorian
///   * the script   — Nepali digits and month names, or Latin
///
/// The script follows the app language, not the calendar, so someone reading
/// the app in English still gets "Mangsir 15, 2083" rather than
/// "मंसिर १५, २०८३".
class AppDates {
  AppDates._();

  /// Converts the CALENDAR DATE only, with no timezone arithmetic.
  ///
  /// `DateTime.toNepaliDateTime()` adds Nepal's +05:45 offset to the value
  /// it is given. For a session time that is already local wall-clock — a
  /// kirtan at 7:30pm — that shifts it a second time and rolls the date
  /// over: 19:30 came out as 01:15 the next day, so the card advertised the
  /// wrong evening. It is wrong on a device in Nepal too, not just in tests.
  ///
  /// Anchoring at noon UTC sidesteps it. Noon is far enough from both
  /// midnights that adding 5:45 cannot cross a day boundary, whatever zone
  /// the device is in, so the calendar date that comes back is always the
  /// one that went in.
  static NepaliDateTime _bsDate(DateTime dt) =>
      DateTime.utc(dt.year, dt.month, dt.day, 12).toNepaliDateTime();

  /// nepali_utils keeps the script in global state, so it is set per call:
  /// the user can change language in Settings while a screen holding
  /// formatted dates is still alive.
  static void _applyScript(Locale locale) {
    NepaliUtils().language = locale.languageCode == 'ne'
        ? Language.nepali
        : Language.english;
  }

  static bool get _isBs => CalendarController.instance.isBs;
  static bool _isNe(Locale l) => l.languageCode == 'ne';

  static const _neDigits = ['०', '१', '२', '३', '४', '५', '६', '७', '८', '९'];

  static String _toNeDigits(String s) {
    final b = StringBuffer();
    for (final ch in s.split('')) {
      final c = ch.codeUnitAt(0);
      b.write(c >= 0x30 && c <= 0x39 ? _neDigits[c - 0x30] : ch);
    }
    return b.toString();
  }

  /// Formats a BS date, with the digits in the script of the locale.
  ///
  /// The mapping is belt and braces: NepaliDateFormat already emits
  /// Devanagari digits under Language.nepali, and _toNeDigits is a no-op on
  /// those. It is here so the output does not depend on that library's
  /// global state.
  ///
  /// Note that on screen these currently LOOK like Western figures. Poppins
  /// maps U+0966-096F to its own glyphs and draws them as Western digits,
  /// so the app renders "मंसिर 15, 2083" however the string is encoded.
  /// Verified by rendering the same codepoints in Poppins and in Noto Sans
  /// Devanagari side by side on a device. Changing that is a typography
  /// decision, not a formatting one -- see the note in app_theme.dart.
  static String _bs(String pattern, DateTime dt, Locale locale) {
    _applyScript(locale);
    final out = NepaliDateFormat(pattern).format(_bsDate(dt));
    return _isNe(locale) ? _toNeDigits(out) : out;
  }

  // intl ships no date symbols for 'ne', so the Gregorian month and weekday
  // names are supplied here. Without them a Nepali reader on the AD setting
  // got "December १, २०२६" — Nepali digits inside an English month.
  static const _neGregorianMonths = [
    'जनवरी',
    'फेब्रुअरी',
    'मार्च',
    'अप्रिल',
    'मे',
    'जुन',
    'जुलाई',
    'अगस्ट',
    'सेप्टेम्बर',
    'अक्टोबर',
    'नोभेम्बर',
    'डिसेम्बर',
  ];

  /// DateTime.weekday is 1=Monday..7=Sunday.
  static const _neWeekdays = [
    'सोमबार',
    'मंगलबार',
    'बुधबार',
    'बिहिबार',
    'शुक्रबार',
    'शनिबार',
    'आइतबार',
  ];

  static String _neMonth(DateTime dt) => _neGregorianMonths[dt.month - 1];
  static String _neWeekday(DateTime dt) => _neWeekdays[dt.weekday - 1];

  /// Nepali names the part of the day rather than saying AM or PM, and the
  /// boundaries are by hour: बिहान morning, दिउँसो afternoon, बेलुका evening,
  /// राति night.
  static String _nePartOfDay(int hour) {
    if (hour >= 4 && hour < 12) return 'बिहान';
    if (hour >= 12 && hour < 16) return 'दिउँसो';
    if (hour >= 16 && hour < 20) return 'बेलुका';
    return 'राति';
  }

  /// Which part of the day it is, as an index: 0 morning, 1 afternoon,
  /// 2 evening, 3 night.
  ///
  /// Public so a screen can pick its own greeting wording per locale rather
  /// than being handed the Nepali noun [_nePartOfDay] returns. The hour
  /// boundaries stay here so the greeting and a formatted time can never
  /// disagree about whether it is still साँझ.
  static int partOfDay([DateTime? at]) {
    final hour = (at ?? DateTime.now()).hour;
    if (hour >= 4 && hour < 12) return 0;
    if (hour >= 12 && hour < 16) return 1;
    if (hour >= 16 && hour < 20) return 2;
    return 3;
  }

  /// A number that changes once a day and is stable within it.
  ///
  /// For "today's" picks. A random choice would change on every rebuild —
  /// scrolling the home screen would deal a new shlok — and seeding random
  /// with the date is a roundabout way of saying this.
  static int dayStamp([DateTime? at]) {
    final d = at ?? DateTime.now();
    return DateTime(d.year, d.month, d.day).difference(_epoch).inDays;
  }

  static final DateTime _epoch = DateTime(2020, 1, 1);

  /// "मंसिर १५, २०८३" / "Mangsir 15, 2083" / "December 1, 2026".
  static String date(DateTime dt, Locale locale) {
    if (_isBs) {
      return _bs('MMMM d, y', dt, locale);
    }
    if (_isNe(locale)) {
      return '${_neMonth(dt)} ${_toNeDigits('${dt.day}, ${dt.year}')}';
    }
    return DateFormat('MMMM d, y').format(dt);
  }

  /// With the weekday, for a banner with room: "मंगलबार, मंसिर १५, २०८३".
  static String dateWithWeekday(DateTime dt, Locale locale) {
    if (_isBs) {
      return _bs('EEE, MMMM d, y', dt, locale);
    }
    if (_isNe(locale)) {
      return '${_neWeekday(dt)}, ${_neMonth(dt)} '
          '${_toNeDigits('${dt.day}, ${dt.year}')}';
    }
    return DateFormat('EEE, MMM d, y').format(dt);
  }

  /// Short form for a list row: "मंगलबार, मंसिर १५" / "Tue, Dec 1".
  static String shortDate(DateTime dt, Locale locale) {
    if (_isBs) {
      return _bs('EEE, MMMM d', dt, locale);
    }
    if (_isNe(locale)) {
      return '${_neWeekday(dt)}, ${_neMonth(dt)} ${_toNeDigits('${dt.day}')}';
    }
    return DateFormat('EEE, MMM d').format(dt);
  }

  /// Just the clock: "७:३० बेलुका" / "7:30 PM".
  ///
  /// Always formatted from the original DateTime. The BS value's own hour is
  /// offset by +05:45 and means nothing here.
  static String time(DateTime dt, Locale locale) {
    if (_isNe(locale)) {
      final h12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
      final mm = dt.minute.toString().padLeft(2, '0');
      return '${_toNeDigits('$h12:$mm')} ${_nePartOfDay(dt.hour)}';
    }
    // No locale argument: intl has no date symbols loaded for 'ne' and
    // throws LocaleDataException if asked for them.
    return DateFormat('h:mm a').format(dt);
  }

  /// "मंगलबार, मंसिर १५ · ७:३० बेलुका" — what the session cards show.
  static String dateAndTime(DateTime dt, Locale locale) =>
      '${shortDate(dt, locale)} · ${time(dt, locale)}';

  /// The year on its own, for a section heading.
  static String year(DateTime dt, Locale locale) {
    if (_isBs) {
      return _bs('y', dt, locale);
    }
    return _isNe(locale)
        ? _toNeDigits('${dt.year}')
        : DateFormat('y').format(dt);
  }

  /// Latin digits rendered in the script the app is in. For counts and
  /// numbers shown outside a formatted date — "७ दिन", not "7 दिन".
  static String number(Object n, Locale locale) =>
      _isNe(locale) ? _toNeDigits('$n') : '$n';

  /// A label naming the calendar itself, for Settings and for an "as of"
  /// line: "वि.सं." or "ई.सं.".
  static String calendarLabel(Locale locale) {
    if (_isNe(locale)) return _isBs ? 'वि.सं.' : 'ई.सं.';
    return _isBs ? 'BS' : 'AD';
  }
}
