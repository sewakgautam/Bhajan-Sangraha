import 'package:flutter/foundation.dart';
import 'package:in_app_review/in_app_review.dart';

import 'hive_service.dart';

/// Asks for a Play Store rating — rarely, and only after a good moment.
///
/// ## Why this exists
///
/// The app had no way to ask for a rating at all. The feedback dialog
/// collects comments privately, which is useful to us but invisible to
/// everyone browsing the store, and rating count is one of the few ranking
/// inputs that can be moved from inside the app. Someone who has just saved
/// a bhajan or scheduled a kirtan is the person most likely to leave a good
/// one, and the least likely to be annoyed by being asked.
///
/// ## Why the gates are this strict
///
/// Play's review API is quota-limited and silently does nothing once the
/// quota is spent — there is no error, the sheet simply never appears. An
/// app that asks on every launch burns the quota on people who have barely
/// used it and then cannot ask the ones who would have rated it well. So:
/// a few days of use, several bhajans actually opened, a long cool-off, and
/// a hard lifetime cap.
///
/// Play also gives no callback for what the person did, by design, and the
/// sheet may not appear for reasons we cannot see (sideloaded build, no Play
/// Store, quota). [_markAsked] therefore records the attempt, not a
/// rating — treat the counters as "we have taken our turn", nothing more.
class ReviewPrompt {
  ReviewPrompt._();

  static const _firstSeenKey = 'review.first_seen_at';
  static const _opensKey = 'review.bhajan_opens';
  static const _lastAskedKey = 'review.last_asked_at';
  static const _askCountKey = 'review.ask_count';

  /// Long enough that somebody has come back to the app on purpose rather
  /// than once out of curiosity.
  static const _minAge = Duration(days: 3);

  /// Enough reading to have an opinion worth leaving.
  static const _minOpens = 8;

  /// If they didn't rate the first time, asking again next week will not
  /// change their mind — and it will spend quota.
  static const _coolOff = Duration(days: 120);

  /// Three times over the life of the install, at most.
  static const _maxAsks = 3;

  static final InAppReview _review = InAppReview.instance;

  /// Call once at startup. Only records when this install was first seen,
  /// so [maybeAsk] has an age to measure against.
  static Future<void> start() async {
    try {
      final box = HiveService.instance.metaBox;
      if (box.get(_firstSeenKey) == null) {
        await box.put(_firstSeenKey, DateTime.now().millisecondsSinceEpoch);
      }
    } catch (_) {
      // Hive unavailable: the prompt simply never fires, which is the
      // correct failure for something this peripheral.
    }
  }

  /// Call when a bhajan is opened. Counts reading, which is the signal that
  /// the app is being used rather than merely installed.
  static void noteBhajanOpened() {
    try {
      final box = HiveService.instance.metaBox;
      final n = (box.get(_opensKey) as int?) ?? 0;
      // Stops counting a little past the threshold: the number is only ever
      // compared against _minOpens, and an unbounded counter is a write on
      // every single bhajan opened, forever.
      if (n <= _minOpens) box.put(_opensKey, n + 1);
    } catch (_) {}
  }

  /// Call just after something went well — a bhajan saved, a kirtan
  /// scheduled. Returns without doing anything unless every gate is passed,
  /// so callers do not need to check first.
  static Future<void> maybeAsk() async {
    try {
      if (!_gatesPass()) return;
      if (!await _review.isAvailable()) return;
      await _markAsked();
      await _review.requestReview();
    } catch (e) {
      debugPrint('[Review] prompt failed: $e');
    }
  }

  static bool _gatesPass() {
    final box = HiveService.instance.metaBox;
    final now = DateTime.now();

    final asks = (box.get(_askCountKey) as int?) ?? 0;
    if (asks >= _maxAsks) return false;

    final firstMs = box.get(_firstSeenKey) as int?;
    if (firstMs == null) return false;
    final firstSeen = DateTime.fromMillisecondsSinceEpoch(firstMs);
    if (now.difference(firstSeen) < _minAge) return false;

    final opens = (box.get(_opensKey) as int?) ?? 0;
    if (opens < _minOpens) return false;

    final lastMs = box.get(_lastAskedKey) as int?;
    if (lastMs != null) {
      final last = DateTime.fromMillisecondsSinceEpoch(lastMs);
      if (now.difference(last) < _coolOff) return false;
    }
    return true;
  }

  /// Written BEFORE requestReview, not after. If the call throws or the
  /// sheet never shows, the cool-off still applies — retrying immediately
  /// would only spend quota we cannot see the balance of.
  static Future<void> _markAsked() async {
    final box = HiveService.instance.metaBox;
    await box.put(_lastAskedKey, DateTime.now().millisecondsSinceEpoch);
    await box.put(_askCountKey, ((box.get(_askCountKey) as int?) ?? 0) + 1);
  }

  @visibleForTesting
  static Future<void> resetForTest() async {
    final box = HiveService.instance.metaBox;
    for (final k in [_firstSeenKey, _opensKey, _lastAskedKey, _askCountKey]) {
      await box.delete(k);
    }
  }
}
