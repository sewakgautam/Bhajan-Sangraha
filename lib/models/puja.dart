import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hive/hive.dart';

import 'puja_audio.dart';

part 'puja.g.dart';

/// The headings of the puja list, in the order they are shown.
///
/// `other` is last and is where anything uncategorised goes, so a puja added
/// without a category is still on the list.
const pujaCategories = ['daily', 'deity', 'vrat', 'aarti_kirtan', 'other'];

/// One household puja, with its full vidhi.
///
/// ## Why the body is a JSON string
///
/// A puja is nested: sections hold steps, steps hold a mantra and a note,
/// and there are separate lists for materials, mantras, aarti and katha
/// chapters. Modelling that in Hive means an adapter per level and a
/// migration every time the shape changes; modelling it in Firestore means
/// arrays of maps of arrays, which the REST uploader has to build by hand
/// and nobody can edit in the console anyway.
///
/// So the flat, queryable facts — id, order, name, whether it is live — are
/// real fields, and the vidhi travels as one JSON document in [contentJson].
/// It is read as a whole and displayed as a whole; nothing ever needs one
/// step of it in isolation. [content] parses it on demand.
@HiveType(typeId: 4)
class Puja extends HiveObject {
  @HiveField(0)
  final String id;

  /// Display order.
  ///
  /// The daily vidhi come first — नित्य पूजा, प्रातःकालीन नित्यकर्म,
  /// पञ्चायतन — then the occasional deity pujas. Ganesh led this list when
  /// it held only deity pujas, on the reasoning that he is invoked before
  /// any other worship begins. That is a rule about the order of steps
  /// *within* a puja, not about which puja a household opens on a Tuesday
  /// morning, and every one of these starts with a गणेश स्मरण anyway.
  ///
  /// Set in the corpus (tools/import/pujas.json), not derived, so a
  /// reordering is a data change rather than a release.
  @HiveField(1)
  final int order;

  @HiveField(2)
  final String nameDevanagari;

  @HiveField(3)
  final String subtitleDevanagari;

  /// Which deity illustration/icon to use. A key, not an asset path, so
  /// changing the artwork does not mean rewriting the corpus.
  @HiveField(4)
  final String icon;

  @HiveField(5)
  final String contentJson;

  @HiveField(6)
  final int updatedAt;

  /// The index of what of this puja can be heard, as a JSON string. See
  /// [PujaAudio]; written by tools/import/upload_puja_audio.py.
  ///
  /// Nullable, and added after this adapter already had six fields in the
  /// wild: a puja cached by an older build reads this back as null, which
  /// [audio] turns into "no audio" rather than a crash. Do not make it
  /// required.
  @HiveField(7)
  final String? audioJson;

  /// Which heading of the list this puja sits under: one of
  /// [pujaCategories]. Set in OneLabs, so moving a puja is a data change.
  ///
  /// Nullable for the same reason as [audioJson]: a puja cached by an older
  /// build has no such field. Read it through [categoryKey].
  @HiveField(8)
  final String? category;

  /// Other words this puja is searched by: Roman and English names, and
  /// common spellings. Set in OneLabs; empty for a puja cached by an older
  /// build.
  @HiveField(9)
  final List<String> keywords;

  Puja({
    required this.id,
    required this.order,
    required this.nameDevanagari,
    required this.subtitleDevanagari,
    required this.icon,
    required this.contentJson,
    required this.updatedAt,
    this.audioJson,
    this.category,
    List<String>? keywords,
  }) : keywords = keywords ?? const [];

  /// [category], or `other` when it is missing or not one this build knows.
  String get categoryKey =>
      pujaCategories.contains(category) ? category! : 'other';

  /// The vidhi as stored, whichever shape it was stored in.
  ///
  /// The uploader (tools/import/upload_pujas.py) writes `content_json` as a
  /// JSON **string**. The OneLabs admin writes the same field as a native
  /// Firestore **map**, because its editor validates JSON before saving and
  /// therefore has to parse it. Both are legitimate sources for this field,
  /// so both are read: a map is re-encoded here rather than being rejected.
  ///
  /// Read as a String alone — which is what this did first — a puja edited
  /// in the admin would come back null, fall through to `'{}'`, and open as
  /// a blank page in front of somebody mid-ritual. Nothing would log; the
  /// cast would simply have failed.
  static String _contentJsonOf(Object? raw) {
    if (raw is String) return raw.trim().isEmpty ? '{}' : raw;
    if (raw is Map) {
      try {
        return jsonEncode(Map<String, dynamic>.from(raw));
      } catch (_) {
        return '{}';
      }
    }
    return '{}';
  }

  factory Puja.fromFirestore(String id, Map<String, dynamic> data) {
    final updated = data['updated_at'];
    return Puja(
      id: id,
      order: data['order'] as int? ?? 0,
      nameDevanagari: data['name_devanagari'] as String? ?? '',
      subtitleDevanagari: data['subtitle_devanagari'] as String? ?? '',
      icon: data['icon'] as String? ?? '',
      contentJson: _contentJsonOf(data['content_json']),
      updatedAt: updated is Timestamp ? updated.millisecondsSinceEpoch : 0,
      audioJson: audioJsonOf(data['audio_json']),
      category: data['category'] as String?,
      keywords: PujaContent._strings(data['keywords']),
    );
  }

  /// The vidhi.
  ///
  /// Returns an empty [PujaContent] rather than throwing on malformed JSON:
  /// a puja whose body failed to parse should show its name and an empty
  /// page, not take down the list it is sitting in.
  PujaContent get content {
    try {
      final raw = jsonDecode(contentJson);
      if (raw is! Map<String, dynamic>) return const PujaContent.empty();
      return PujaContent.fromJson(raw);
    } catch (_) {
      return const PujaContent.empty();
    }
  }

  /// Normalizes `audio_json`, which arrives as a String from the uploader
  /// and as a native map if anybody edits it in the admin panel — the same
  /// two sources, and the same hazard, as [_contentJsonOf]. Null stays null:
  /// a puja with no audio yet is the normal case, not an error.
  static String? audioJsonOf(Object? raw) {
    if (raw is String) return raw.trim().isEmpty ? null : raw;
    if (raw is Map) {
      try {
        return jsonEncode(Map<String, dynamic>.from(raw));
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  /// What of this puja can be heard. Empty when nothing has been rendered
  /// or recorded for it yet, which every screen treats as "show no play
  /// buttons" rather than as a failure.
  PujaAudio get audio => PujaAudio.parse(audioJson);
}

/// The parsed vidhi. Plain Dart, no Hive — it is derived from
/// [Puja.contentJson] and never stored on its own.
class PujaContent {
  const PujaContent({
    required this.purpose,
    required this.bestTime,
    required this.materials,
    required this.preparation,
    required this.sections,
    required this.mantras,
    required this.aarti,
    required this.katha,
    required this.closing,
  });

  const PujaContent.empty()
    : purpose = '',
      bestTime = '',
      materials = const [],
      preparation = const [],
      sections = const [],
      mantras = const [],
      aarti = null,
      katha = null,
      closing = null;

  final String purpose;
  final String bestTime;
  final List<String> materials;
  final List<String> preparation;
  final List<PujaSection> sections;
  final List<PujaMantra> mantras;
  final PujaAarti? aarti;
  final PujaKatha? katha;
  final PujaClosing? closing;

  static List<String> _strings(Object? raw) => raw is List
      ? raw.map((e) => '$e'.trim()).where((e) => e.isNotEmpty).toList()
      : const [];

  static List<Map<String, dynamic>> _maps(Object? raw) =>
      raw is List ? raw.whereType<Map<String, dynamic>>().toList() : const [];

  static String _string(Map<String, dynamic> m, String key) =>
      (m[key] as String?)?.trim() ?? '';

  factory PujaContent.fromJson(Map<String, dynamic> j) => PujaContent(
    purpose: _string(j, 'purpose'),
    bestTime: _string(j, 'best_time'),
    materials: _strings(j['materials']),
    preparation: _strings(j['preparation']),
    sections: [for (final s in _maps(j['sections'])) PujaSection.fromJson(s)],
    mantras: [for (final m in _maps(j['mantras'])) PujaMantra.fromJson(m)],
    aarti: j['aarti'] is Map<String, dynamic>
        ? PujaAarti.fromJson(j['aarti'] as Map<String, dynamic>)
        : null,
    katha: j['katha'] is Map<String, dynamic>
        ? PujaKatha.fromJson(j['katha'] as Map<String, dynamic>)
        : null,
    closing: j['closing'] is Map<String, dynamic>
        ? PujaClosing.fromJson(j['closing'] as Map<String, dynamic>)
        : null,
  );

  /// How many numbered steps the whole vidhi has. Shown on the list card:
  /// "१४ चरण" tells somebody what they are committing to before they open
  /// it, which a title alone does not.
  int get stepCount => sections.fold(0, (total, s) => total + s.steps.length);
}

class PujaSection {
  const PujaSection({required this.title, required this.steps});

  final String title;
  final List<PujaStep> steps;

  factory PujaSection.fromJson(Map<String, dynamic> j) => PujaSection(
    title: PujaContent._string(j, 'title'),
    steps: [
      for (final s in PujaContent._maps(j['steps'])) PujaStep.fromJson(s),
    ],
  );
}

class PujaStep {
  const PujaStep({
    required this.heading,
    required this.body,
    required this.mantra,
    required this.note,
  });

  final String heading;
  final String body;

  /// What to say. Set apart on screen from [body], which is what to do —
  /// somebody halfway through a puja with wet hands needs to find the
  /// words at a glance, not read a paragraph to locate them.
  final String mantra;

  /// A caveat for this step, where practice genuinely varies — what may be
  /// poured over a metal or stone shivalinga, for instance.
  final String note;

  factory PujaStep.fromJson(Map<String, dynamic> j) => PujaStep(
    heading: PujaContent._string(j, 'heading'),
    body: PujaContent._string(j, 'body'),
    mantra: PujaContent._string(j, 'mantra'),
    note: PujaContent._string(j, 'note'),
  );
}

class PujaMantra {
  const PujaMantra({
    required this.title,
    required this.text,
    required this.note,
  });

  final String title;
  final String text;
  final String note;

  factory PujaMantra.fromJson(Map<String, dynamic> j) => PujaMantra(
    title: PujaContent._string(j, 'title'),
    text: PujaContent._string(j, 'text'),
    note: PujaContent._string(j, 'note'),
  );
}

class PujaAarti {
  const PujaAarti({
    required this.title,
    required this.text,
    required this.note,
  });

  final String title;
  final String text;
  final String note;

  factory PujaAarti.fromJson(Map<String, dynamic> j) => PujaAarti(
    title: PujaContent._string(j, 'title'),
    text: PujaContent._string(j, 'text'),
    note: PujaContent._string(j, 'note'),
  );
}

/// The vrat katha, where a puja has one.
class PujaKatha {
  const PujaKatha({
    required this.title,
    required this.intro,
    required this.incompleteNote,
    required this.chapters,
  });

  final String title;
  final String intro;

  /// Set when what is shown is a summary rather than the katha itself.
  ///
  /// Displayed prominently, not as small print. Somebody performing the
  /// vrat is supposed to hear the whole katha; letting them believe five
  /// paragraphs were it would be the one failure this module cannot
  /// afford. Empty once the full translation is in.
  final String incompleteNote;

  final List<PujaKathaChapter> chapters;

  bool get isSummaryOnly => incompleteNote.isNotEmpty;

  factory PujaKatha.fromJson(Map<String, dynamic> j) => PujaKatha(
    title: PujaContent._string(j, 'title'),
    intro: PujaContent._string(j, 'intro'),
    incompleteNote: PujaContent._string(j, 'incomplete_note'),
    chapters: [
      for (final c in PujaContent._maps(j['chapters']))
        PujaKathaChapter.fromJson(c),
    ],
  );
}

class PujaKathaChapter {
  const PujaKathaChapter({required this.title, required this.summary});

  final String title;
  final String summary;

  factory PujaKathaChapter.fromJson(Map<String, dynamic> j) => PujaKathaChapter(
    title: PujaContent._string(j, 'title'),
    summary: PujaContent._string(j, 'summary'),
  );
}

class PujaClosing {
  const PujaClosing({
    required this.title,
    required this.body,
    required this.mantra,
  });

  final String title;
  final String body;
  final String mantra;

  factory PujaClosing.fromJson(Map<String, dynamic> j) => PujaClosing(
    title: PujaContent._string(j, 'title'),
    body: PujaContent._string(j, 'body'),
    mantra: PujaContent._string(j, 'mantra'),
  );
}
