import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/devotional_text.dart';
import '../services/bhajan_features.dart';
import '../services/usage_tracker.dart';
import '../services/auth_service.dart';
import '../services/bookmark_service.dart';
import '../services/hive_service.dart';
import '../services/sign_in_flow.dart';
import '../theme/app_theme.dart';
import '../widgets/branded_app_bar_title.dart';
import 'library_item.dart';

class BookmarksScreen extends StatefulWidget {
  const BookmarksScreen({super.key});

  @override
  State<BookmarksScreen> createState() => _BookmarksScreenState();
}

class _BookmarksScreenState extends State<BookmarksScreen> {
  @override
  void initState() {
    super.initState();
    UsageTracker.track(BhajanFeatures.bookmarksOpen);
    // A sync can finish while this is open.
    _changes = HiveService.instance.bookmarksBox.watch().listen((_) {
      if (mounted) setState(() {});
    });
  }

  late final StreamSubscription<Object?> _changes;

  /// Built once: it goes through every verse of the Gita.
  Map<String, LibraryItem>? _others;

  @override
  void dispose() {
    _changes.cancel();
    super.dispose();
  }

  Future<void> _signIn() async {
    await signInAndReport(context);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final uid = AuthService.instance.accountUid;
    final devanagariTextTheme = AppTheme.devanagariTextTheme(
      Theme.of(context).textTheme,
    );
    final appBarTitle = BrandedAppBarTitle(
      title: l10n.navBookmarks,
      style: devanagariTextTheme.headlineSmall,
    );

    if (uid == null) {
      return Scaffold(
        appBar: AppBar(title: appBarTitle),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.star_border,
                  size: 64,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.signInToViewBookmarks,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 16),
                FilledButton(onPressed: _signIn, child: Text(l10n.signIn)),
              ],
            ),
          ),
        ),
      );
    }

    // A bare id is a bhajan or a shlok, looked for in both: nothing records
    // which, and they are numbered out of one sequence so cannot collide.
    // One that resolves to nothing is unpublished, or not on this phone yet.
    final bhajans = HiveService.instance.bhajansById();
    final shloks = HiveService.instance.shloksById();
    final others = _others ??= otherItemsByKey();
    LibraryItem? resolve(String key) {
      final DevotionalText? text = bhajans[key] ?? shloks[key];
      return text != null ? TextItem(text) : others[key];
    }

    final bookmarks = BookmarkService.instance.getAll(uid: uid)
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final items = [
      for (final bookmark in bookmarks) ?resolve(bookmark.bhajanId),
    ];

    return Scaffold(
      appBar: AppBar(title: appBarTitle),
      body: items.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  l10n.noBookmarksYet,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            )
          : ReorderableListView.builder(
              itemCount: items.length,
              onReorderItem: (oldIndex, newIndex) async {
                final reordered = [...items];
                final moved = reordered.removeAt(oldIndex);
                reordered.insert(newIndex, moved);
                await BookmarkService.instance.reorder([
                  for (final item in reordered) item.key,
                ], uid: uid);
                if (mounted) setState(() {});
              },
              itemBuilder: (context, index) {
                final item = items[index];
                return LibraryItemCard(
                  key: ValueKey(item.key),
                  items: items,
                  index: index,
                  isBookmarked: true,
                  onBookmarkToggle: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final nowBookmarked = await BookmarkService.instance.toggle(
                      item.key,
                      uid: uid,
                    );
                    if (!mounted) return;
                    setState(() {});
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          nowBookmarked
                              ? l10n.bookmarkAdded
                              : l10n.bookmarkRemoved,
                        ),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}
