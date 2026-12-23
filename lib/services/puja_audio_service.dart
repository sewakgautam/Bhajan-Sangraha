import 'dart:async';
import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import '../models/puja_audio.dart';

/// Plays the spoken vidhi, and keeps what it has played.
///
/// ## Why a disk cache and not a stream
///
/// This is listened to in a puja room, usually kneeling, often with a lamp
/// lit and the phone propped against something — which is to say in the one
/// place in the house where the signal is worst and where fumbling with a
/// buffering player is least welcome. So a clip is downloaded once to the
/// app's cache directory and played from the file ever after, and a whole
/// puja can be fetched ahead of time over wifi.
///
/// ## Why the step's instruction and its mantra are separate clips
///
/// They are different kinds of thing. The instruction is synthesized
/// Nepali. The mantra is a recording of a person reciting, and exists only
/// where somebody has recorded it — see [PujaAudio]. Nothing here will
/// substitute the synthetic voice for a missing recitation.
class PujaAudioService extends ChangeNotifier {
  PujaAudioService._();

  static final PujaAudioService instance = PujaAudioService._();

  final AudioPlayer _player = AudioPlayer();

  /// Set once, lazily: the first play pays for wiring up the stream.
  bool _listening = false;

  /// The clip now loaded, whether playing or paused. Null when stopped.
  PujaAudioClip? get current => _current;
  PujaAudioClip? _current;

  bool get isPlaying => _playing;
  bool _playing = false;

  /// A clip being fetched before it can start. The step's button shows a
  /// spinner rather than looking dead on a slow connection.
  String? get loadingClipId => _loadingClipId;
  String? _loadingClipId;

  /// Set when a play attempt failed — almost always "offline and not cached
  /// yet". Cleared on the next attempt; the screen shows it once.
  String? get lastError => _lastError;
  String? _lastError;

  /// Forgets [lastError] once it has been shown.
  String? takeError() {
    final error = _lastError;
    _lastError = null;
    return error;
  }

  /// Which request to play is the current one. See [_start].
  int _request = 0;

  /// The remaining clips of a walkthrough, if one is running.
  List<PujaAudioClip> _queue = const [];

  /// True while a whole-puja walkthrough is advancing by itself, which is
  /// what lets the screen follow along and scroll to the current step.
  bool get isWalkthrough => _queue.isNotEmpty || _walkthrough;
  bool _walkthrough = false;

  /// Progress of [downloadAll] for one puja: null when nothing is being
  /// fetched, otherwise 0..1.
  double? get downloadProgress => _downloadProgress;
  double? _downloadProgress;

  bool isCurrent(PujaAudioClip? clip) =>
      clip != null && _current?.id == clip.id;

  /// True when this exact clip is the one playing, which is the only state
  /// in which a tile shows a pause icon.
  bool isPlayingClip(PujaAudioClip? clip) => isCurrent(clip) && _playing;

  // ── Playing ──────────────────────────────────────────────────────────────

  void _attach() {
    if (_listening) return;
    _listening = true;
    _player.playerStateStream.listen((state) {
      final wasPlaying = _playing;
      _playing = state.playing && state.processingState != ProcessingState.completed;

      if (state.processingState == ProcessingState.completed) {
        // Advance a walkthrough, or fall silent.
        if (_queue.isNotEmpty) {
          final next = _queue.removeAt(0);
          unawaited(_start(next, walkthrough: true));
          return;
        }
        _walkthrough = false;
        _current = null;
        _playing = false;
      }
      if (wasPlaying != _playing || state.processingState == ProcessingState.completed) {
        notifyListeners();
      }
    });
  }

  /// Plays one clip, stopping whatever was playing. Tapping the clip that is
  /// already playing pauses it; tapping it again resumes.
  Future<void> toggle(PujaAudioClip clip) async {
    if (isCurrent(clip)) {
      if (_playing) {
        await _player.pause();
      } else {
        await _player.play();
      }
      return;
    }
    _queue = const [];
    _walkthrough = false;
    await _start(clip);
  }

  /// Plays the whole vidhi from [from] onward, advancing by itself.
  ///
  /// Only the synthesized instructions are in this run — see
  /// [PujaAudio.walkthrough]. Somebody being walked through what to do is
  /// not also being recited at.
  Future<void> playWalkthrough(PujaAudio audio, {PujaAudioClip? from}) async {
    final all = audio.walkthrough;
    if (all.isEmpty) return;
    var start = 0;
    if (from != null) {
      final i = all.indexWhere((c) => c.id == from.id);
      if (i >= 0) start = i;
    }
    _queue = all.sublist(start + 1);
    _walkthrough = true;
    await _start(all[start], walkthrough: true);
  }

  Future<void> _start(PujaAudioClip clip, {bool walkthrough = false}) async {
    _attach();
    final request = ++_request;
    _lastError = null;
    _loadingClipId = clip.id;
    _current = clip;
    _walkthrough = walkthrough;
    notifyListeners();

    try {
      final file = await _localFile(clip, fetchIfMissing: true);
      // Fetching a clip takes as long as the connection does. If something
      // else was tapped meanwhile, or the page was closed, this one is no
      // longer wanted — it used to start playing anyway, out of a screen
      // that was gone, with nothing left to stop it.
      if (request != _request) return;
      await _player.setFilePath(file.path);
      if (request != _request) return;
      _loadingClipId = null;
      notifyListeners();
      await _player.play();
    } catch (e) {
      if (request != _request) return;
      _loadingClipId = null;
      _current = null;
      _playing = false;
      _queue = const [];
      _walkthrough = false;
      // Offline with nothing cached is the overwhelmingly common cause, and
      // the only one a listener can act on.
      _lastError = e is PujaAudioUnavailable
          ? e.message
          : 'अडियो बजाउन सकिएन।';
      debugPrint('puja audio failed for ${clip.path}: $e');
      notifyListeners();
    }
  }

  Future<void> stop() async {
    _request++;
    _loadingClipId = null;
    _queue = const [];
    _walkthrough = false;
    _current = null;
    _playing = false;
    await _player.stop();
    notifyListeners();
  }

  // ── The cache ────────────────────────────────────────────────────────────

  /// Where a clip lives once fetched. Mirrors the Storage path, so the human
  /// recordings and the synthesized clips cannot collide.
  Future<File> _cachePath(PujaAudioClip clip) async {
    final dir = await getApplicationCacheDirectory();
    final file = File('${dir.path}/${clip.path}');
    await file.parent.create(recursive: true);
    return file;
  }

  Future<File> _localFile(
    PujaAudioClip clip, {
    required bool fetchIfMissing,
  }) async {
    final file = await _cachePath(clip);
    // A zero-byte file is a download that died halfway; treat it as absent.
    if (await file.exists() && await file.length() > 0) return file;
    if (!fetchIfMissing) {
      throw const PujaAudioUnavailable('यो अडियो डाउनलोड भएको छैन।');
    }

    final tmp = File('${file.path}.part');
    try {
      await FirebaseStorage.instance.ref(clip.path).writeToFile(tmp).timeout(
        const Duration(seconds: 30),
      );
      if (!await tmp.exists() || await tmp.length() == 0) {
        throw const PujaAudioUnavailable('अडियो डाउनलोड हुन सकेन।');
      }
      // Rename last, so an interrupted download never leaves a file that
      // looks cached and plays as silence.
      await tmp.rename(file.path);
      return file;
    } on FirebaseException catch (e) {
      await _deleteQuietly(tmp);
      if (e.code == 'object-not-found') {
        throw const PujaAudioUnavailable('यो अडियो अझै उपलब्ध छैन।');
      }
      throw const PujaAudioUnavailable('अडियो डाउनलोड हुन सकेन। इन्टरनेट जाँच्नुहोस्।');
    } catch (_) {
      await _deleteQuietly(tmp);
      throw const PujaAudioUnavailable('अडियो डाउनलोड हुन सकेन। इन्टरनेट जाँच्नुहोस्।');
    }
  }

  Future<void> _deleteQuietly(File f) async {
    try {
      if (await f.exists()) await f.delete();
    } catch (_) {
      // Nothing to do about a cache file we cannot remove.
    }
  }

  /// Whether every playable clip of this puja is already on disk, so the
  /// screen can say "downloaded" instead of offering to fetch it again.
  Future<bool> isFullyCached(PujaAudio audio) async {
    for (final clip in audio.clips.values) {
      final file = await _cachePath(clip);
      if (!await file.exists() || await file.length() == 0) return false;
    }
    return audio.clips.isNotEmpty;
  }

  /// Fetches every clip of one puja, for taking it into a puja room with no
  /// signal. Reports progress so the button can show it.
  ///
  /// A clip that cannot be fetched does not abort the rest: a missing mantra
  /// recording is expected, and the instructions are still worth having.
  Future<int> downloadAll(PujaAudio audio) async {
    final clips = audio.clips.values.toList();
    if (clips.isEmpty) return 0;

    var done = 0;
    var failed = 0;
    var misses = 0;
    _downloadProgress = 0;
    notifyListeners();

    for (final clip in clips) {
      try {
        await _localFile(clip, fetchIfMissing: true);
        misses = 0;
      } catch (_) {
        failed++;
        misses++;
      }
      // Three in a row is a connection that has gone, not three bad files.
      // Carrying on meant half a minute of waiting for each one left.
      if (misses == 3) {
        failed = clips.length - (done + 1 - failed);
        break;
      }
      done++;
      _downloadProgress = done / clips.length;
      notifyListeners();
    }

    _downloadProgress = null;
    notifyListeners();
    return failed;
  }

  @override
  void dispose() {
    // The singleton outlives every screen; this exists for tests.
    _player.dispose();
    super.dispose();
  }
}

/// A clip that cannot be played, with something a listener can read.
class PujaAudioUnavailable implements Exception {
  const PujaAudioUnavailable(this.message);

  final String message;

  @override
  String toString() => message;
}
