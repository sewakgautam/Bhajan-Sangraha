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

    await _syncSmallLists();
    await _stamp();
  }

  /// Fetches what changed since this phone last looked. Runs quietly on every
  /// launch, so a failure is logged and tried again next time.
  ///
  /// "Since" is the newest edit already on the phone, not the time of the
  /// last sync. That time came from the phone's own clock, and a phone set
  /// even a day fast asked for edits made after tomorrow and got none.
  Future<void> incrementalSync() async {
    if (!await _hasConnectivity()) return;
    final remote = FirebaseService.instance;
    final local = HiveService.instance;
    try {
      await local.upsertBhajans(
        await remote.fetchBhajansUpdatedAfter(local.newestBhajanAt + 1),
      );
      await local.upsertShloks(
        await remote.fetchShloksUpdatedAfter(local.newestShlokAt + 1),
      );
      await _repairIfIncomplete();
      await _syncSmallLists();
      await _stamp();
    } catch (e) {
      debugPrint('Incremental sync failed: $e');
    }
  }

  static const _repairedKey = 'sync.repaired_for';

  /// Compares how many texts there are with how many are here, and downloads
  /// the lot again if they differ.
  ///
  /// An edit-time query alone can neither notice a text that was
  /// unpublished, nor one missing because an earlier first run broke off
  /// half way. Counting costs next to nothing. The counts a repair ended on
  /// are remembered, so a difference it could not settle is not downloaded
  /// again on every launch.
  Future<void> _repairIfIncomplete() async {
    final remote = FirebaseService.instance;
    final local = HiveService.instance;
    final bhajans = await remote.countPublishedBhajans();
    final shloks = await remote.countPublishedShloks();
    if (bhajans == null || shloks == null) return;

    String state() =>
        '$bhajans/${local.bhajanCount} $shloks/${local.shlokCount}';
    if (bhajans == local.bhajanCount && shloks == local.shlokCount) return;
    if (local.metaBox.get(_repairedKey) == state()) return;

    if (bhajans != local.bhajanCount) {
      await local.replaceBhajans(await remote.fetchAllPublishedBhajans());
    }
    if (shloks != local.shlokCount) {
      await local.replaceShloks(await remote.fetchAllPublishedShloks());
    }
    await local.metaBox.put(_repairedKey, state());
  }

  /// The collections small enough to simply fetch whole.
  Future<void> _syncSmallLists() async {
    final remote = FirebaseService.instance;
    final local = HiveService.instance;
    await local.setCategories(await remote.fetchAllCategories());
    await local.setGitaQuotes(await remote.fetchAllGitaQuotes());
    await local.setPujas(await remote.fetchAllPujas());
    await local.setMantras(await remote.fetchAllMantras());
  }

  Future<void> _stamp() => HiveService.instance.setLastSyncedAt(
    DateTime.now().millisecondsSinceEpoch,
  );

  /// Pull-to-refresh. False when it did not work, so the screen can say so:
  /// it used to fail in silence, and a spinner that comes and goes with no
  /// message reads as "you are up to date".
  Future<bool> forceRefresh() async {
    try {
      if (!await _hasConnectivity()) return false;
      final remote = FirebaseService.instance;
      await HiveService.instance.replaceBhajans(
        await remote.fetchAllPublishedBhajans(),
      );
      await HiveService.instance.replaceShloks(
        await remote.fetchAllPublishedShloks(),
      );
      await _syncSmallLists();
      await _stamp();
      return true;
    } catch (e) {
      debugPrint('Force refresh failed: $e');
      return false;
    }
  }

  Future<bool> _hasConnectivity() async {
    final results = await Connectivity().checkConnectivity();
    return !results.contains(ConnectivityResult.none);
  }
}
