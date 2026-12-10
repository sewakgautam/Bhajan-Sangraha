import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import 'firebase_service.dart';
import 'hive_service.dart';

/// Progress of the first download. [total] is null when the count could not
/// be fetched, in which case the caller shows an indeterminate state.
typedef SyncProgress = void Function(int done, int? total);

class SyncService {
  SyncService._();
  static final SyncService instance = SyncService._();

  /// Downloads the corpus a page at a time, saving each page as it lands.
  ///
  /// Three reasons not to fetch it in one request any more, now that the
  /// body is about 2.7 MiB rather than 223 KiB:
  ///
  ///   * progress can be reported, so the splash screen says "120 / 423"
  ///     instead of spinning for an unknown length of time;
  ///   * a page that has been written to Hive stays written, so a connection
  ///     that drops halfway does not throw away everything and start over —
  ///     the retry carries on from where it stopped;
  ///   * the whole collection is never held in memory at once.
  ///
  /// `lastSyncedAt` is only stamped once every page is in. Stamping it early
  /// would make the next incremental sync skip whatever had not arrived.
  Future<void> firstRunSync({SyncProgress? onProgress}) async {
    // Both collections count toward the one progress figure. They are two
    // entities but a single download as far as the person watching the
    // splash screen is concerned, and "120 / 423" counting only the 78
    // bhajans would reach 78/78 and then sit there for the other 345.
    final bhajanTotal = await FirebaseService.instance.countPublishedBhajans();
    final shlokTotal = await FirebaseService.instance.countPublishedShloks();
    final total = (bhajanTotal == null && shlokTotal == null)
        ? null
        : (bhajanTotal ?? 0) + (shlokTotal ?? 0);
    onProgress?.call(0, total);

    // Categories first: they are tiny, and the home screen needs them to
    // draw anything at all.
    final categories = await FirebaseService.instance.fetchAllCategories();
    await HiveService.instance.setCategories(categories);

    var done = 0;
    DocumentSnapshot<Map<String, dynamic>>? cursor;
    while (true) {
      final page = await FirebaseService.instance.fetchPublishedBhajanPage(
        after: cursor,
      );
      if (page.bhajans.isEmpty) break;
      await HiveService.instance.upsertBhajans(page.bhajans);
      done += page.bhajans.length;
      onProgress?.call(done, total);
      cursor = page.last;
      if (cursor == null) break;
    }

    // Shloks, paged for the same three reasons the bhajans are: real
    // progress, a dropped connection resuming where it stopped, and never
    // holding the whole collection in memory. This is the larger of the two.
    DocumentSnapshot<Map<String, dynamic>>? shlokCursor;
    while (true) {
      final page = await FirebaseService.instance.fetchPublishedShlokPage(
        after: shlokCursor,
      );
      if (page.shloks.isEmpty) break;
      await HiveService.instance.upsertShloks(page.shloks);
      done += page.shloks.length;
      onProgress?.call(done, total);
      shlokCursor = page.last;
      if (shlokCursor == null) break;
    }

    final quotes = await FirebaseService.instance.fetchAllGitaQuotes();
    await HiveService.instance.setGitaQuotes(quotes);
    await HiveService.instance.setPujas(
      await FirebaseService.instance.fetchAllPujas(),
    );
    await HiveService.instance.setMantras(
      await FirebaseService.instance.fetchAllMantras(),
    );
    await HiveService.instance.setLastSyncedAt(
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  Future<void> incrementalSync() async {
    if (!await _hasConnectivity()) return;
    try {
      final lastSyncedAt = HiveService.instance.getLastSyncedAt() ?? 0;
      final updatedBhajans = await FirebaseService.instance
          .fetchBhajansUpdatedAfter(lastSyncedAt);
      final updatedShloks = await FirebaseService.instance
          .fetchShloksUpdatedAfter(lastSyncedAt);
      final categories = await FirebaseService.instance.fetchAllCategories();
      final quotes = await FirebaseService.instance.fetchAllGitaQuotes();
      final pujas = await FirebaseService.instance.fetchAllPujas();
      final mantras = await FirebaseService.instance.fetchAllMantras();
      await HiveService.instance.upsertBhajans(updatedBhajans);
      await HiveService.instance.upsertShloks(updatedShloks);
      await HiveService.instance.setCategories(categories);
      await HiveService.instance.setGitaQuotes(quotes);
      await HiveService.instance.setPujas(pujas);
      await HiveService.instance.setMantras(mantras);
      await HiveService.instance.setLastSyncedAt(
        DateTime.now().millisecondsSinceEpoch,
      );
    } catch (e) {
      debugPrint('Incremental sync failed: $e');
    }
  }

  Future<void> forceRefresh() async {
    try {
      final bhajans = await FirebaseService.instance.fetchAllPublishedBhajans();
      final shloks = await FirebaseService.instance.fetchAllPublishedShloks();
      final categories = await FirebaseService.instance.fetchAllCategories();
      final quotes = await FirebaseService.instance.fetchAllGitaQuotes();
      final pujas = await FirebaseService.instance.fetchAllPujas();
      final mantras = await FirebaseService.instance.fetchAllMantras();
      await HiveService.instance.upsertBhajans(bhajans);
      await HiveService.instance.upsertShloks(shloks);
      await HiveService.instance.setCategories(categories);
      await HiveService.instance.setGitaQuotes(quotes);
      await HiveService.instance.setPujas(pujas);
      await HiveService.instance.setMantras(mantras);
      await HiveService.instance.setLastSyncedAt(
        DateTime.now().millisecondsSinceEpoch,
      );
    } catch (e) {
      debugPrint('Force refresh failed: $e');
    }
  }

  Future<bool> _hasConnectivity() async {
    final results = await Connectivity().checkConnectivity();
    return !results.contains(ConnectivityResult.none);
  }
}
