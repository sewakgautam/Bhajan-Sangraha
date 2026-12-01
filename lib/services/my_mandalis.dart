import 'package:hive/hive.dart';

import 'hive_service.dart';

/// The mandali codes this device has joined, kept locally.
///
/// Membership itself lives in Firestore, but there is no way to ask "which
/// groups is this uid in" without a collection-group query and an index. The
/// device already knows which ones it joined, so it simply remembers them.
class MyMandalis {
  MyMandalis._();
  static final MyMandalis instance = MyMandalis._();

  static const _key = 'mandali.joined';
  static const _lastKey = 'mandali.last';

  Box get _box => HiveService.instance.metaBox;

  List<String> get ids => List<String>.from(_box.get(_key, defaultValue: const <String>[]) as List);

  bool has(String id) => ids.contains(id);

  Future<void> add(String id) async {
    final current = ids;
    if (!current.contains(id)) {
      await _box.put(_key, [...current, id]);
    }
    await _box.put(_lastKey, id);
  }

  Future<void> remove(String id) async {
    await _box.put(_key, ids.where((x) => x != id).toList());
    if (_box.get(_lastKey) == id) await _box.delete(_lastKey);
  }

  /// The group to open first, so a representative who uses one mandali every
  /// week does not pick it from a list each time.
  String? get last {
    final v = _box.get(_lastKey) as String?;
    return (v != null && ids.contains(v)) ? v : (ids.isEmpty ? null : ids.first);
  }
}
