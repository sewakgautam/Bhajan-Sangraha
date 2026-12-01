import '../models/mandali.dart';
import 'hive_service.dart';

/// What changed in a mandali's programme since this device last looked.
enum MandaliChangeKind { added, moved, toMandir, cancelled, started }

class MandaliChange {
  const MandaliChange(this.kind, this.venue);
  final MandaliChangeKind kind;
  final String venue;
}

/// Compares a freshly fetched programme against the one this device last saw.
///
/// This is what turns a background fetch into something worth telling the
/// user about. Without it the app would either stay silent when the
/// representative moves a kirtan, or need a server pushing messages — and the
/// whole point of doing it on-device is that it keeps working on a phone that
/// was out of signal when the change was made.
class MandaliChanges {
  MandaliChanges._();
  static final MandaliChanges instance = MandaliChanges._();

  static String _key(String mandaliId) => 'mandali.digest.$mandaliId';

  /// One line per session capturing everything a member would care about.
  /// Comparing strings avoids having to diff the documents field by field.
  static String _fingerprint(MandaliSession s) => [
    s.venueLabel,
    s.scheduledAt?.millisecondsSinceEpoch ?? 0,
    s.status.wire,
    s.isMandir,
  ].join('|');

  /// Returns the changes, and stores the new state as the baseline.
  ///
  /// The first time a mandali is seen there is nothing to compare against, so
  /// it records the baseline and reports nothing — otherwise joining a group
  /// with eight weeks already planned would fire eight notifications at once.
  List<MandaliChange> diffAndStore(
    String mandaliId,
    List<MandaliSession> sessions,
  ) {
    final box = HiveService.instance.metaBox;
    final raw = box.get(_key(mandaliId));
    final previous = raw == null ? null : Map<String, String>.from(raw as Map);

    final current = <String, String>{
      for (final s in sessions) s.id: _fingerprint(s),
    };
    box.put(_key(mandaliId), current);

    if (previous == null) return const [];

    final changes = <MandaliChange>[];

    for (final entry in current.entries) {
      final before = previous[entry.key];
      final session = sessions.firstWhere((s) => s.id == entry.key);

      if (before == null) {
        changes.add(MandaliChange(MandaliChangeKind.added, session.venueLabel));
        continue;
      }
      if (before == entry.value) continue;

      final parts = before.split('|');
      final wasStatus = parts.length > 2 ? parts[2] : '';
      final wasMandir = parts.length > 3 ? parts[3] == 'true' : false;

      // Order matters: "it started" is the most useful thing to say about a
      // session that both started and had its venue tidied up.
      if (session.status == SessionStatus.ongoing && wasStatus != 'ongoing') {
        changes.add(
          MandaliChange(MandaliChangeKind.started, session.venueLabel),
        );
      } else if (session.isMandir && !wasMandir) {
        changes.add(
          MandaliChange(MandaliChangeKind.toMandir, session.venueLabel),
        );
      } else if (session.status == SessionStatus.done && wasStatus != 'done') {
        // Finishing is not news.
        continue;
      } else {
        changes.add(MandaliChange(MandaliChangeKind.moved, session.venueLabel));
      }
    }

    for (final id in previous.keys) {
      if (!current.containsKey(id)) {
        final parts = (previous[id] ?? '').split('|');
        final wasStatus = parts.length > 2 ? parts[2] : '';
        // A session that was already finished has simply been tidied away.
        if (wasStatus == 'done') continue;
        changes.add(MandaliChange(MandaliChangeKind.cancelled, parts.first));
      }
    }

    return changes;
  }

  /// Forgets a mandali's baseline, so leaving and rejoining does not announce
  /// the whole programme as new.
  Future<void> forget(String mandaliId) =>
      HiveService.instance.metaBox.delete(_key(mandaliId));
}
