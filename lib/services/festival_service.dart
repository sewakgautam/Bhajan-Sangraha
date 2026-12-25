import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../models/festival.dart';
import 'hive_service.dart';

class FestivalService {
  FestivalService._();
  static final FestivalService instance = FestivalService._();

  /// A festival is "active" from [windowDays] days before it through
  /// [windowDays] days after, so the highlight builds anticipation and
  /// lingers a little past the day itself.
  static const int windowDays = 1;

  List<Festival> _festivals = const [];

  Future<void> loadFestivals() async {
    final raw = await rootBundle.loadString('assets/festivals.json');
    loadFromJsonString(raw);
  }

  /// Entries with a missing/unparseable `date` are skipped rather than
  /// crashing the whole load — festivals.json is hand-edited and some
  /// entries don't have a date filled in yet. Exposed separately from
  /// [loadFestivals] so tests can feed it a fixture instead of depending on
  /// whatever's currently in the hand-edited asset.
  @visibleForTesting
  void loadFromJsonString(String raw) {
    final decoded = json.decode(raw) as List<dynamic>;
    final festivals = <Festival>[];
    for (final entry in decoded) {
      try {
        festivals.add(Festival.fromJson(entry as Map<String, dynamic>));
      } catch (e) {
        debugPrint('Skipping festival entry (${entry['id']}): $e');
      }
    }
    _festivals = festivals;
  }

  /// The festival to highlight today, if any: the first of [activeFestivals].
  Festival? activeFestival({DateTime? now}) =>
      activeFestivals(now: now).firstOrNull;

  /// What to highlight today. Of everything in its window only the closest
  /// day counts, but all that falls on it: नयाँ वर्ष and चैते दशैं shared a day in
  /// 2084, and showing whichever came first in the file hid the other.
  List<Festival> activeFestivals({DateTime? now}) {
    final today = _dateOnly(now ?? DateTime.now());

    var closest = <Festival>[];
    int? closestDistance;
    for (final festival in _festivals) {
      final distance = _dateOnly(festival.date).difference(today).inDays.abs();
      if (distance > (festival.isObservance ? 0 : windowDays)) continue;

      if (closestDistance == null || distance < closestDistance) {
        closest = [];
        closestDistance = distance;
      }
      if (distance == closestDistance) closest.add(festival);
    }
    // "Happy" suits the celebrations only, so the two are not mixed.
    final celebrations = [
      for (final f in closest)
        if (!f.isObservance) f,
    ];
    return celebrations.isEmpty ? closest : celebrations;
  }

  static const _hiddenKey = 'festival.hidden';

  /// One festival in one year, so hiding दशैं now does not hide next year's.
  static String _occurrence(Festival f) =>
      '${f.id}@${f.date.toIso8601String().split('T').first}';

  /// [festivals] without the ones the reader has closed the card for.
  List<Festival> notHidden(List<Festival> festivals) {
    final hidden = (HiveService.instance.metaBox.get(_hiddenKey) as List?) ?? [];
    return [
      for (final f in festivals)
        if (!hidden.contains(_occurrence(f))) f,
    ];
  }

  /// Remembers that the card for [festivals] was closed. Only the latest is
  /// kept: the card shows one day's festivals, and an older day never returns.
  Future<void> hide(List<Festival> festivals) => HiveService.instance.metaBox
      .put(_hiddenKey, [for (final f in festivals) _occurrence(f)]);

  // UTC, so that two calendar days are always 24 hours apart. Local time is
  // an hour short of that over a clock change, which rounded to a day less.
  DateTime _dateOnly(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day);
}
