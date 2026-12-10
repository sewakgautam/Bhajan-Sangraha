import 'package:cloud_firestore/cloud_firestore.dart';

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

  Future<List<Bhajan>> fetchAllPublishedBhajans() async {
    final snapshot = await _firestore
        .collection('bhajans')
        .where('is_published', isEqualTo: true)
        .get();
    return snapshot.docs
        .map((doc) => Bhajan.fromFirestore(doc.id, doc.data()))
        .toList();
  }

  /// How many bhajans the first run will download, for a real progress
  /// figure instead of an indeterminate spinner. One cheap aggregate call.
  Future<int?> countPublishedBhajans() async {
    try {
      final snap = await _firestore
          .collection('bhajans')
          .where('is_published', isEqualTo: true)
          .count()
          .get();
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

    final snapshot = await query.get();
    return (
      bhajans: snapshot.docs
          .map((doc) => Bhajan.fromFirestore(doc.id, doc.data()))
          .toList(),
      last: snapshot.docs.isEmpty ? null : snapshot.docs.last,
    );
  }

  Future<List<Category>> fetchAllCategories() async {
    final snapshot = await _firestore.collection('categories').get();
    return snapshot.docs
        .map((doc) => Category.fromFirestore(doc.id, doc.data()))
        .toList();
  }

  Future<List<GitaQuote>> fetchAllGitaQuotes() async {
    final snapshot = await _firestore
        .collection('gita_quotes')
        .where('is_active', isEqualTo: true)
        .get();
    return snapshot.docs
        .map((doc) => GitaQuote.fromFirestore(doc.id, doc.data()))
        .toList();
  }

  /// Every live puja, ordered the way the list shows them.
  ///
  /// Ordered server-side rather than in the UI so a reordering is a data
  /// change, not a release.
  Future<List<Puja>> fetchAllPujas() async {
    final snapshot = await _firestore
        .collection('pujas')
        .where('is_active', isEqualTo: true)
        .orderBy('order')
        .get();
    return snapshot.docs
        .map((doc) => Puja.fromFirestore(doc.id, doc.data()))
        .toList();
  }

  /// Every live mantra, ordered the way the list groups them.
  ///
  /// Ordered server-side like the pujas, so resequencing the corpus — or
  /// slotting a new deity's mantras in between two existing groups — is a
  /// data change rather than a release.
  Future<List<Mantra>> fetchAllMantras() async {
    final snapshot = await _firestore
        .collection('mantras')
        .where('is_active', isEqualTo: true)
        .orderBy('order')
        .get();
    return snapshot.docs
        .map((doc) => Mantra.fromFirestore(doc.id, doc.data()))
        .toList();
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
          .get();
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

    final snapshot = await query.get();
    return (
      shloks: snapshot.docs
          .map((doc) => Shlok.fromFirestore(doc.id, doc.data()))
          .toList(),
      last: snapshot.docs.isEmpty ? null : snapshot.docs.last,
    );
  }

  Future<List<Shlok>> fetchAllPublishedShloks() async {
    final snapshot = await _firestore
        .collection('shloks')
        .where('is_published', isEqualTo: true)
        .get();
    return snapshot.docs
        .map((doc) => Shlok.fromFirestore(doc.id, doc.data()))
        .toList();
  }

  Future<List<Shlok>> fetchShloksUpdatedAfter(int timestamp) async {
    final snapshot = await _firestore
        .collection('shloks')
        .where('is_published', isEqualTo: true)
        .where(
          'updated_at',
          isGreaterThan: Timestamp.fromMillisecondsSinceEpoch(timestamp),
        )
        .get();
    return snapshot.docs
        .map((doc) => Shlok.fromFirestore(doc.id, doc.data()))
        .toList();
  }

  Future<List<Bhajan>> fetchBhajansUpdatedAfter(int timestamp) async {
    final snapshot = await _firestore
        .collection('bhajans')
        .where('is_published', isEqualTo: true)
        .where(
          'updated_at',
          isGreaterThan: Timestamp.fromMillisecondsSinceEpoch(timestamp),
        )
        .get();
    return snapshot.docs
        .map((doc) => Bhajan.fromFirestore(doc.id, doc.data()))
        .toList();
  }
}
