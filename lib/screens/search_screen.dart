import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/bhajan.dart';
import '../models/devotional_text.dart';
import '../models/shlok.dart';
import '../services/bhajan_features.dart';
import '../services/usage_tracker.dart';
import '../services/hive_service.dart';
import '../widgets/bhajan_card.dart';
import 'bhajan_detail_screen.dart';
import 'shlok_list_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';

  /// Both corpora, searched as one.
  ///
  /// Splitting the shlok out of `bhajans` must not narrow what a search
  /// reaches: somebody typing "लिङ्गाष्टक" wants the stotra, and does not
  /// know or care which collection it is a document in. Searching only the
  /// bhajans here would have quietly taken this screen from 423 texts to
  /// 78 — the kind of regression that reads as "the app lost my text".
  ///
  /// Bhajans first so the Nepali bhajans, which are the smaller and the
  /// more-sung half, lead the results rather than being buried under 345
  /// Sanskrit titles.
  late final List<DevotionalText> _allBhajans = [
    ...HiveService.instance.bhajansByNumber(),
    ...HiveService.instance.shloksByDeity(),
  ];

  /// One lowercased haystack per text, built once when the screen opens.
  ///
  /// The filter used to lowercase the title, both first lines and every
  /// keyword of every bhajan on each pass — around eight throwaway strings
  /// per bhajan, so roughly 3,400 allocations per query across 423 of them,
  /// and it ran from a build-time getter rather than once per query.
  late final List<String> _haystacks = [
    for (final b in _allBhajans)
      [
        b.titleDevanagari,
        b.titleRoman,
        if (b is Bhajan) ...[
          b.firstLineDevanagari,
          b.firstLineRoman,
          ...b.keywords,
        ] else if (b is Shlok) ...[
          b.firstLineDevanagari,
          b.firstLineRoman,
          ...b.keywords,
        ],
      ].join('\u0000').toLowerCase(),
  ];

  /// Memoised so a rebuild that does not change the query — a theme switch,
  /// the keyboard animating — does not refilter the corpus.
  String? _resultsFor;
  List<DevotionalText>? _resultsCache;

  Map<String, String> _categoryLabels(BuildContext context) {
    final isNepali = Localizations.localeOf(context).languageCode == 'ne';
    return {
      for (final entry in HiveService.instance.categoriesById().entries)
        entry.key: isNepali
            ? entry.value.nameDevanagari
            : entry.value.nameEnglish,
    };
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 150), () {
      if (value.trim().isNotEmpty) UsageTracker.track(BhajanFeatures.search);
      setState(() => _query = value.trim());
    });
  }

  List<DevotionalText> get _results {
    if (_query.isEmpty) return const [];
    if (_resultsFor == _query && _resultsCache != null) return _resultsCache!;
    final query = _query.toLowerCase();
    final out = <DevotionalText>[];
    for (var i = 0; i < _allBhajans.length; i++) {
      if (_haystacks[i].contains(query)) out.add(_allBhajans[i]);
    }
    _resultsFor = _query;
    return _resultsCache = out;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final results = _results;
    final categoryLabels = _categoryLabels(context);

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _controller,
          autofocus: true,
          onChanged: _onChanged,
          decoration: InputDecoration(
            hintText: l10n.searchHint,
            border: InputBorder.none,
          ),
        ),
      ),
      body: _query.isEmpty
          ? const SizedBox.shrink()
          : results.isEmpty
          ? Center(child: Text(l10n.noResults))
          : ListView.builder(
              itemCount: results.length,
              itemBuilder: (context, index) {
                final bhajan = results[index];
                // A bhajan is labelled by its category, a shlok by its
                // deity — a shlok has no category any more, and `shlok`
                // was never a useful label for one anyway.
                final label = switch (bhajan) {
                  Shlok(deity: final d) => shlokDeityLabel(d),
                  Bhajan(category: final c) => categoryLabels[c] ?? c,
                  _ => '',
                };
                return BhajanCard(
                  bhajan: bhajan,
                  categoryLabel: label,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => BhajanDetailScreen(
                          bhajans: results,
                          initialIndex: index,
                          // The kind of the row actually tapped. Results
                          // can mix the two, so swiping on from here may
                          // cross from one kind to the other and keep
                          // counting as the first — worth less than making
                          // the reader itself per-item.
                          kind: bhajan is Shlok
                              ? TextKind.shlok
                              : TextKind.bhajan,
                        ),
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}
