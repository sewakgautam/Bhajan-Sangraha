import 'hive_service.dart';

/// Keeps Play's in-app update prompt from becoming a nag.
///
/// Everything else about updating is Play's: it knows what version is live,
/// it shows its own consent sheet, and it downloads inside the app. The one
/// thing it will not do is stop asking — called on every launch it puts the
/// sheet up every launch, until the person gives in. So this remembers
/// which build was offered and when.
///
/// There is deliberately no forced-update gate any more. Blocking an
/// installed build needs a version number published somewhere and kept in
/// step with every release by hand; halting a rollout in the Play Console
/// does the same job for the case that matters, without that bookkeeping.
class UpdateService {
  UpdateService._();
  static final UpdateService instance = UpdateService._();

  static const _promptedBuildKey = 'update.prompted_build';
  static const _lastPromptedKey = 'update.last_prompted_at';

  /// Saying no buys a week of quiet. Short enough that an update still
  /// reaches people who always decline, long enough not to be a nag.
  static const _coolOff = Duration(days: 7);

  /// Whether to let Play offer [availableBuild] now.
  ///
  /// False on any Hive trouble: a prompt that cannot remember having been
  /// shown would be shown on every launch, which is worse than one that is
  /// never shown at all.
  bool shouldOfferPlayUpdate(int? availableBuild) {
    if (availableBuild == null) return false;
    try {
      final box = HiveService.instance.metaBox;
      final promptedBuild = box.get(_promptedBuildKey) as int?;
      if (promptedBuild == null || promptedBuild < availableBuild) return true;
      // Already asked about this very build: wait out the cool-off.
      final last = box.get(_lastPromptedKey) as int?;
      if (last == null) return true;
      final since = DateTime.now().millisecondsSinceEpoch - last;
      return since >= _coolOff.inMilliseconds;
    } catch (_) {
      return false;
    }
  }

  /// Records that Play was asked to offer [build] — the attempt, not the
  /// answer. Somebody who accepts may never finish the download, and asking
  /// again next launch would be the same nag either way.
  Future<void> markPlayPrompted(int? build) async {
    if (build == null) return;
    try {
      final box = HiveService.instance.metaBox;
      await box.put(_promptedBuildKey, build);
      await box.put(_lastPromptedKey, DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
  }
}
