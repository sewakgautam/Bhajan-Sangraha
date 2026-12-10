import 'dart:convert';

/// What of a puja can be heard, and where each clip lives in Storage.
///
/// Parsed from the puja document's `audio_json`, which
/// tools/import/upload_puja_audio.py writes alongside `content_json`. Only
/// the index travels in Firestore — a few kilobytes naming ~25 clips. The
/// MP3s themselves are fetched from Storage on demand and cached on disk,
/// because the whole corpus is about 9 MB and bundling it would roughly
/// double the download of a lyrics app.
///
/// ## Two kinds of clip
///
/// [PujaAudioClip.isHuman] splits them, and the split is the whole point.
///
/// The Nepali instructions are synthesized — one neural voice, rendered once
/// by tools/import/tts_pujas.py. The Sanskrit is not, and never will be: no
/// text-to-speech engine supports Sanskrit, and the ones that will accept
/// Devanagari apply modern Nepali or Hindi pronunciation to it. Those clips
/// are recordings of a person reciting, and they appear one at a time as
/// they are made.
///
/// So a mantra's play button exists only when its recording does. Nothing
/// here ever falls back to a synthetic voice for Sanskrit — a mispronounced
/// mantra played aloud to somebody mid-ritual is worse than silence, the
/// same reasoning as [PujaKatha.incompleteNote].
class PujaAudio {
  const PujaAudio({required this.voice, required this.clips});

  const PujaAudio.empty() : voice = '', clips = const {};

  /// The synthetic voice the spoken clips were rendered with, e.g.
  /// `ne-NP-SagarNeural`. Informational; shown in settings, not used to pick
  /// anything at runtime.
  final String voice;

  /// By clip id — `step_01_04`, `section_00`, `step_01_04_mantra`.
  final Map<String, PujaAudioClip> clips;

  bool get isEmpty => clips.isEmpty;

  /// The clip for one numbered step's instructions, if it was rendered.
  PujaAudioClip? step(int section, int step) =>
      clips[_stepId(section, step)];

  /// The recitation of that step's mantra, if a person has recorded it yet.
  PujaAudioClip? stepMantra(int section, int step) =>
      clips['${_stepId(section, step)}_mantra'];

  PujaAudioClip? section(int index) =>
      clips['section_${_pad(index)}'];

  PujaAudioClip? byId(String id) => clips[id];

  static String _pad(int n) => n.toString().padLeft(2, '0');

  static String _stepId(int section, int step) =>
      'step_${_pad(section)}_${_pad(step)}';

  /// Every clip that can be played right now, in the order a listener would
  /// hear them: the introduction, then each section's title followed by its
  /// steps, then the closing.
  ///
  /// Mantras are not in this run. Somebody playing a whole vidhi is being
  /// walked through what to *do*; the recitation is a thing they start
  /// deliberately, at the step they are on, and chant along with.
  List<PujaAudioClip> get walkthrough {
    final ordered = clips.values.where((c) => !c.isHuman).toList()
      ..sort((a, b) => a.sortKey.compareTo(b.sortKey));
    return ordered;
  }

  /// Total bytes of everything playable, for the "download for offline"
  /// affordance — people decide by the number.
  int get totalBytes =>
      clips.values.where((c) => c.bytes != null).fold(0, (n, c) => n + c.bytes!);

  /// Reads either shape of `audio_json`.
  ///
  /// The uploader writes a JSON **string**; a hand-edit in the OneLabs admin
  /// would save it as a native Firestore **map**, same as `content_json`.
  /// Both are read rather than one being rejected — see
  /// [Puja.audioJsonOf], which normalizes it on the way in.
  factory PujaAudio.parse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const PujaAudio.empty();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return const PujaAudio.empty();
      final list = decoded['clips'];
      if (list is! List) return const PujaAudio.empty();

      final clips = <String, PujaAudioClip>{};
      for (final entry in list) {
        if (entry is! Map<String, dynamic>) continue;
        final clip = PujaAudioClip.fromJson(entry);
        if (clip != null) clips[clip.id] = clip;
      }
      return PujaAudio(
        voice: (decoded['voice'] as String?)?.trim() ?? '',
        clips: clips,
      );
    } catch (_) {
      // A malformed index means no audio, not a puja that fails to open.
      return const PujaAudio.empty();
    }
  }
}

class PujaAudioClip {
  const PujaAudioClip({
    required this.id,
    required this.kind,
    required this.path,
    required this.bytes,
    required this.isHuman,
    required this.section,
    required this.step,
  });

  final String id;

  /// `intro`, `materials`, `preparation`, `section`, `step`, `closing`, or
  /// for the recorded ones `step_mantra`, `mantra`, `aarti`,
  /// `closing_mantra`.
  final String kind;

  /// Full object path in the Storage bucket, e.g.
  /// `puja_audio/ganesh/step_01_04.mp3`.
  final String path;

  /// Size as uploaded, for the offline-download total. Null if the uploader
  /// did not record it.
  final int? bytes;

  /// True for a recitation recorded by a person, false for a synthesized
  /// instruction. See [PujaAudio].
  final bool isHuman;

  /// Where in the vidhi this sits, for ordering and for finding the clip
  /// that belongs to a step on screen. Null on the clips that are not part
  /// of the numbered run (intro, materials, closing).
  final int? section;
  final int? step;

  /// Orders the walkthrough. The introduction and the gathering of
  /// materials come before everything numbered; the closing comes after.
  String get sortKey {
    switch (kind) {
      case 'intro':
        return '0';
      case 'materials':
        return '1';
      case 'preparation':
        return '2_${(step ?? 0).toString().padLeft(3, '0')}';
      case 'closing':
        return '9';
      default:
        // A section's title sorts immediately before its own steps.
        final s = (section ?? 0).toString().padLeft(3, '0');
        final t = step == null ? '000' : (step! + 1).toString().padLeft(3, '0');
        return '5_${s}_$t';
    }
  }

  static PujaAudioClip? fromJson(Map<String, dynamic> j) {
    final id = (j['id'] as String?)?.trim() ?? '';
    final path = (j['path'] as String?)?.trim() ?? '';
    if (id.isEmpty || path.isEmpty) return null;
    final bytes = j['bytes'];
    return PujaAudioClip(
      id: id,
      kind: (j['kind'] as String?)?.trim() ?? '',
      path: path,
      bytes: bytes is int ? bytes : null,
      isHuman: j['human'] == true,
      section: j['section'] is int ? j['section'] as int : null,
      step: j['step'] is int ? j['step'] as int : null,
    );
  }
}
