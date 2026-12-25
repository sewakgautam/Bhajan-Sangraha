import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/gita_chapter.dart';
import '../models/gita_quote.dart';
import '../models/shlok.dart';
import '../services/bhajan_features.dart';
import '../services/hive_service.dart';
import '../services/usage_tracker.dart';
import 'library_item.dart';

/// Everything on the phone, searched as one: somebody typing "लिङ्गाष्टक" or
/// "गायत्री" does not know or care which module it is filed under.
///
/// Built once when the screen opens, lowercased, so a query is one pass of
/// `contains` and not a dozen throwaway strings per text.
class LibrarySearch {
  LibrarySearch() {
    final hive = HiveService.instance;
    // In the order results are listed. The Nepali bhajans lead, being the
    // most sung; the few mantras and pujas come next so that they are not
    // buried; then the 345 shloks, and the 663 verses of the Gita last.
    for (final b in hive.bhajansByNumber()) {
      _add(TextItem(b), [
        b.titleDevanagari,
        b.titleRoman,
        b.firstLineDevanagari,
        b.firstLineRoman,
        ...b.keywords,
      ]);
    }
    for (final m in hive.getMantras()) {
      _add(MantraItem(m), [
        m.titleDevanagari,
        m.titleRoman,
        m.deityDevanagari,
        m.textDevanagari,
        m.textRoman,
      ]);
    }
    for (final p in hive.getPujas()) {
      _add(PujaItem(p), [
        p.nameDevanagari,
        p.subtitleDevanagari,
        p.id,
        ...p.keywords,
      ]);
    }
    for (final Shlok s in hive.shloksByDeity()) {
      _add(TextItem(s), [
        s.titleDevanagari,
        s.titleRoman,
        s.firstLineDevanagari,
        s.firstLineRoman,
        ...s.keywords,
      ]);
    }
    for (final q
        in hive.getGitaQuotes()..sort((a, b) => a.number.compareTo(b.number))) {
      _add(GitaItem(q), [
        q.textDevanagari,
        q.textRoman,
        q.meaningDevanagari,
        q.chapterName,
        GitaChapters.devanagari(q.chapter),
      ]);
    }
  }

  final _items = <LibraryItem>[];
  final _haystacks = <String>[];

  void _add(LibraryItem item, List<String?> words) {
    _items.add(item);
    _haystacks.add(words.nonNulls.join('\u0000').toLowerCase());
  }

  List<LibraryItem> find(String typed) {
    final query = typed.trim().toLowerCase();
    if (query.isEmpty) return const [];

    // "2.47", "२:४७", "2 47": a verse of the Gita, asked for by number.
    final numbers = RegExp(r'^(\d{1,2})[\s.:,/-]+(\d{1,2})$').firstMatch(
      query.replaceAllMapped(
        RegExp('[०-९]'),
        (m) => '${m[0]!.codeUnitAt(0) - 0x0966}',
      ),
    );
    if (numbers != null) {
      final chapter = int.parse(numbers[1]!);
      final verse = int.parse(numbers[2]!);
      return [
        for (final item in _items)
          if (item case GitaItem(
            :final quote,
          ) when quote.chapter == chapter && _covers(quote, verse))
            item,
      ];
    }

    return [
      for (var i = 0; i < _items.length; i++)
        if (_haystacks[i].contains(query)) _items[i],
    ];
  }

  static bool _covers(GitaQuote quote, int verse) {
    final span = quote.verseSpan.split('-').map(int.parse);
    return verse >= span.first && verse <= span.last;
  }
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  late final _library = LibrarySearch();
  Timer? _debounce;
  String _query = '';

  /// Worked out when the query changes, not in build: a theme switch or the
  /// keyboard sliding up does not search again.
  List<LibraryItem> _results = const [];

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
      setState(() {
        _query = value.trim();
        _results = _library.find(_query);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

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
          : _results.isEmpty
          ? Center(child: Text(l10n.noResults))
          : ListView.builder(
              itemCount: _results.length,
              itemBuilder: (context, index) =>
                  LibraryItemCard(items: _results, index: index),
            ),
    );
  }
}
