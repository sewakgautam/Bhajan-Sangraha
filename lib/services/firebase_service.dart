import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import '../models/bhajan.dart';
import '../models/category.dart';
import '../models/gita_quote.dart';
import '../models/mantra.dart';
import '../models/puja.dart';
import '../models/shlok.dart';

class FirebaseService {
  FirebaseService._();
  static final FirebaseService instance = FirebaseService._();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Generous, because the slowest of these is a few hundred verses over a
  /// rural connection — but not endless, which is what it was.
  static const _timeout = Duration(seconds: 45);

  /// Runs [query] against the server, or throws.
  ///
  /// Never the default source. With no connection Firestore does not fail a
  /// query, it answers from its own cache — which on a first run is empty.
  /// A download that broke off half way therefore looked exactly like one
  /// that had finished: the app recorded itself as up to date and the
  /// missing bhajans never came. It could also write an empty list over a
  /// good copy of the pujas or the Gita.
  static Future<QuerySnapshot<Map<String, dynamic>>> _fromServer(
    Query<Map<String, dynamic>> query,
  ) => query.get(const GetOptions(source: Source.server)).timeout(_timeout);

  /// Reads each document on its own, so one with a missing or mistyped field
  /// costs that one entry and not the whole collection.
  static List<T> _parse<T>(
    QuerySnapshot<Map<String, dynamic>> snapshot,
    T Function(String id, Map<String, dynamic> data) read,
  ) {
    final out = <T>[];
    for (final doc in snapshot.docs) {
      try {
        out.add(read(doc.id, doc.data()));
      } catch (e) {
        debugPrint('[Sync] skipping malformed ${doc.reference.path}: $e');
      }
    }
    return out;
  }

  Future<List<Bhajan>> fetchAllPublishedBhajans() async {
    final snapshot = await _fromServer(_firestore
        .collection('bhajans')
        .where('is_published', isEqualTo: true),);
    return _parse(snapshot, Bhajan.fromFirestore);
  }

  /// How many bhajans the first run will download, for a real progress
  /// figure instead of an indeterminate spinner. One cheap aggregate call.
  Future<int?> countPublishedBhajans() async {
    try {
      final snap = await _firestore
          .collection('bhajans')
          .where('is_published', isEqualTo: true)
          .count()
          .get()
          .timeout(const Duration(seconds: 10));
      return snap.count;
    } catch (_) {
      // Not worth failing the sync over; the caller shows an
      // indeterminate state instead.
      return null;
    }
  }

  /// One page of published bhajans, ordered by document id.
  ///
  /// The whole collection used to come down in a single request. That was
  /// 223 KiB when there were 78 of them; the Sanskrit shlok took it to about
  /// 2.7 MiB, which on a rural connection is a long wait behind a spinner
  /// that could not say how long — and a dropped connection lost all of it.
  ///
  /// Ordering by document id needs no composite index: the automatic
  /// single-field index on is_published already carries __name__.
  Future<({List<Bhajan> bhajans, DocumentSnapshot<Map<String, dynamic>>? last})>
  fetchPublishedBhajanPage({
    DocumentSnapshot<Map<String, dynamic>>? after,
    int limit = 60,
  }) async {
    var query = _firestore
        .collection('bhajans')
        .where('is_published', isEqualTo: true)
        .orderBy(FieldPath.documentId)
        .limit(limit);
    if (after != null) query = query.startAfterDocument(after);

    final snapshot = await _fromServer(query);
    return (
      bhajans: _parse(snapshot, Bhajan.fromFirestore),
      last: snapshot.docs.isEmpty ? null : snapshot.docs.last,
    );
  }

  Future<List<Category>> fetchAllCategories() async {
    final snapshot = await _fromServer(_firestore.collection('categories'),);
    return _parse(snapshot, Category.fromFirestore);
  }

  Future<List<GitaQuote>> fetchAllGitaQuotes() async {
    final snapshot = await _fromServer(_firestore
        .collection('gita_quotes')
        .where('is_active', isEqualTo: true),);
    return _parse(snapshot, GitaQuote.fromFirestore);
  }

  /// Every live puja, ordered the way the list shows them.
  ///
  /// Ordered server-side rather than in the UI so a reordering is a data
  /// change, not a release.
  Future<List<Puja>> fetchAllPujas() async {
    final snapshot = await _fromServer(_firestore
        .collection('pujas')
        .where('is_active', isEqualTo: true)
        .orderBy('order'),);
    return _parse(snapshot, Puja.fromFirestore);
  }

  /// Every live mantra, ordered the way the list groups them.
  ///
  /// Ordered server-side like the pujas, so resequencing the corpus — or
  /// slotting a new deity's mantras in between two existing groups — is a
  /// data change rather than a release.
  Future<List<Mantra>> fetchAllMantras() async {
    final snapshot = await _fromServer(_firestore
        .collection('mantras')
        .where('is_active', isEqualTo: true)
        .orderBy('order'),);
    return _parse(snapshot, Mantra.fromFirestore);
  }

  // ------------------------------------------------------------------ shloks
  //
  // Paged and counted exactly like the bhajans, and for the same reason:
  // this is the big half of what used to be one collection — about 345
  // documents against the bhajans' 78, and most of the download.

  /// How many shloks the first run will download.
  Future<int?> countPublishedShloks() async {
    try {
      final snap = await _firestore
          .collection('shloks')
          .where('is_published', isEqualTo: true)
          .count()
          .get()
          .timeout(const Duration(seconds: 10));
      return snap.count;
    } catch (_) {
      return null;
    }
  }

  /// One page of published shloks, ordered by document id.
  ///
  /// Ordering by document id needs no composite index: the automatic
  /// single-field index on is_published already carries __name__.
  Future<({List<Shlok> shloks, DocumentSnapshot<Map<String, dynamic>>? last})>
  fetchPublishedShlokPage({
    DocumentSnapshot<Map<String, dynamic>>? after,
    int limit = 60,
  }) async {
    var query = _firestore
        .collection('shloks')
        .where('is_published', isEqualTo: true)
        .orderBy(FieldPath.documentId)
        .limit(limit);
    if (after != null) query = query.startAfterDocument(after);

    final snapshot = await _fromServer(query);
    return (
      shloks: _parse(snapshot, Shlok.fromFirestore),
      last: snapshot.docs.isEmpty ? null : snapshot.docs.last,
    );
  }

  Future<List<Shlok>> fetchAllPublishedShloks() async {
    final snapshot = await _fromServer(_firestore
        .collection('shloks')
        .where('is_published', isEqualTo: true),);
    return _parse(snapshot, Shlok.fromFirestore);
  }

  Future<List<Shlok>> fetchShloksUpdatedAfter(int timestamp) async {
    final snapshot = await _fromServer(_firestore
        .collection('shloks')
        .where('is_published', isEqualTo: true)
        .where(
          'updated_at',
          isGreaterThan: Timestamp.fromMillisecondsSinceEpoch(timestamp),
        ),);
    return _parse(snapshot, Shlok.fromFirestore);
  }

  Future<List<Bhajan>> fetchBhajansUpdatedAfter(int timestamp) async {
    final snapshot = await _fromServer(_firestore
        .collection('bhajans')
        .where('is_published', isEqualTo: true)
        .where(
          'updated_at',
          isGreaterThan: Timestamp.fromMillisecondsSinceEpoch(timestamp),
        ),);
    return _parse(snapshot, Bhajan.fromFirestore);
  }
}
