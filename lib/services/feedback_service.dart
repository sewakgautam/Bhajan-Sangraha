import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'hive_service.dart';

/// Periodically asks the user how they feel about the app — one free-text
/// field, "send" or "ask me later". Entries are queued locally first so
/// submitting never waits on the network, then pushed to Firestore in the
/// background: immediately if online, otherwise the moment connectivity
/// comes back.
class FeedbackService {
  FeedbackService._();
  static final FeedbackService instance = FeedbackService._();

  static const _firstLaunchKey = 'feedback_first_launch_at';
  static const _nextPromptKey = 'feedback_next_prompt_at';
  static const _pendingKey = 'feedback_pending';

  static const _firstPromptDelay = Duration(days: 7);
  static const _snoozeInterval = Duration(days: 7);
  static const _afterSubmitInterval = Duration(days: 30);

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  Box get _metaBox => HiveService.instance.metaBox;

  /// Call once at startup, after Hive is ready. Records the first-launch
  /// time on the very first run (the prompt's 1-week clock starts here),
  /// flushes anything queued from a previous offline session, and starts
  /// listening for connectivity so a queued entry goes out the moment the
  /// device reconnects.
  Future<void> init() async {
    if (_metaBox.get(_firstLaunchKey) == null) {
      final now = DateTime.now();
      await _metaBox.put(_firstLaunchKey, now.millisecondsSinceEpoch);
      await _metaBox.put(
        _nextPromptKey,
        now.add(_firstPromptDelay).millisecondsSinceEpoch,
      );
    }
    unawaited(flushPending());
    _connectivitySub ??= Connectivity().onConnectivityChanged.listen((results) {
      if (!results.contains(ConnectivityResult.none)) {
        unawaited(flushPending());
      }
    });
  }

  bool get shouldPrompt {
    final next = _metaBox.get(_nextPromptKey) as int?;
    if (next == null) return false;
    return DateTime.now().millisecondsSinceEpoch >= next;
  }

  /// User dismissed the prompt without answering ("ask me later") — try
  /// again in another week.
  Future<void> snooze() async {
    await _metaBox.put(
      _nextPromptKey,
      DateTime.now().add(_snoozeInterval).millisecondsSinceEpoch,
    );
  }

  /// Queues [message] locally and returns immediately — the UI never waits
  /// on the Firestore round-trip. Also pushes the next prompt out a month so
  /// someone who just answered isn't asked again right away. That applies to
  /// a correction as much as to the sentiment prompt: somebody who has just
  /// typed us a fix should not be asked "how's the app?" on their next
  /// launch.
  ///
  /// [topic] and [subject] say WHAT the message is about — `'puja'` and
  /// `'ganesh'`, say. Without them a report reading "चरण ७ मा त्रुटि छ"
  /// ("step 7 has a mistake") is unactionable, because nothing in it says
  /// which of four pujas it came from. The general prompt sends neither.
  Future<void> submit(
    String message, {
    String? uid,
    String? topic,
    String? subject,
  }) async {
    final trimmed = message.trim();
    if (trimmed.isEmpty) return;

    final pending = _getPending();
    pending.add({
      'message': trimmed,
      'created_at': DateTime.now().millisecondsSinceEpoch,
      'uid': uid,
      'topic': topic,
      'subject': subject,
    });
    await _setPending(pending);

    await _metaBox.put(
      _nextPromptKey,
      DateTime.now().add(_afterSubmitInterval).millisecondsSinceEpoch,
    );

    unawaited(flushPending());
  }

  List<Map<dynamic, dynamic>> _getPending() =>
      ((_metaBox.get(_pendingKey) as List?) ?? [])
          .cast<Map>()
          .map((m) => Map<dynamic, dynamic>.from(m))
          .toList();

  Future<void> _setPending(List<Map<dynamic, dynamic>> pending) async {
    await _metaBox.put(_pendingKey, pending);
  }

  bool _flushing = false;

  /// Pushes every queued entry to Firestore. Entries that fail (still
  /// offline, transient error) stay queued for the next attempt — guarded
  /// by [_flushing] so a connectivity blip and the app-open call don't race
  /// each other into sending the same entry twice.
  Future<void> flushPending() async {
    if (_flushing) return;
    _flushing = true;
    try {
      final pending = _getPending();
      if (pending.isEmpty) return;

      final appVersion = await _appVersion();
      final remaining = <Map<dynamic, dynamic>>[];
      for (final entry in pending) {
        try {
          // A write started while offline can sit unresolved rather than
          // throw right away (the plugin retries internally) — bounded so
          // one stuck entry can't wedge every later flush attempt behind
          // the `_flushing` guard.
          await FirebaseFirestore.instance.collection('feedback').add({
            'message': entry['message'],
            'created_at':
                Timestamp.fromMillisecondsSinceEpoch(entry['created_at'] as int),
            'submitted_at': FieldValue.serverTimestamp(),
            if (entry['uid'] != null) 'uid': entry['uid'],
            // Absent on entries queued by an older build, and on the
            // general prompt — read with `?[]`, never assumed present.
            if (entry['topic'] != null) 'topic': entry['topic'],
            if (entry['subject'] != null) 'subject': entry['subject'],
            'app_version': appVersion,
            'platform': defaultTargetPlatform.name,
          }).timeout(const Duration(seconds: 15));
        } catch (e) {
          debugPrint('Feedback push failed: $e');
          remaining.add(entry);
        }
      }
      await _setPending(remaining);
    } finally {
      _flushing = false;
    }
  }

  String? _cachedAppVersion;

  Future<String> _appVersion() async {
    final cached = _cachedAppVersion;
    if (cached != null) return cached;
    final info = await PackageInfo.fromPlatform();
    final version = '${info.version}+${info.buildNumber}';
    _cachedAppVersion = version;
    return version;
  }
}
