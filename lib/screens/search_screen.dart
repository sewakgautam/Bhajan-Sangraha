import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/bhajan.dart';
import '../services/bhajan_features.dart';
import '../services/usage_tracker.dart';
import '../services/hive_service.dart';
import '../widgets/bhajan_card.dart';
import 'bhajan_detail_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';

  late final List<Bhajan> _allBhajans = HiveService.instance.bhajansByNumber();

  /// One lowercased haystack per bhajan, built once when the screen opens.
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
        b.firstLineDevanagari,
        b.firstLineRoman,
        ...b.keywords,
      ].join('\u0000').toLowerCase(),
  ];

  /// Memoised so a rebuild that does not change the query — a theme switch,
  /// the keyboard animating — does not refilter the corpus.
  String? _resultsFor;
  List<Bhajan>? _resultsCache;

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

  List<Bhajan> get _results {
    if (_query.isEmpty) return const [];
    if (_resultsFor == _query && _resultsCache != null) return _resultsCache!;
    final query = _query.toLowerCase();
    final out = <Bhajan>[];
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
                return BhajanCard(
                  bhajan: bhajan,
                  categoryLabel:
                      categoryLabels[bhajan.category] ?? bhajan.category,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => BhajanDetailScreen(
                          bhajans: results,
                          initialIndex: index,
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
