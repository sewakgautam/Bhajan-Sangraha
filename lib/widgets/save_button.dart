import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/auth_service.dart';
import '../services/bhajan_features.dart';
import '../services/bookmark_service.dart';
import '../services/sign_in_flow.dart';
import '../services/usage_tracker.dart';
import 'bookmark_button.dart';

/// Saves or unsaves one text, from its own page. Asks for a sign-in first,
/// as every bookmark does.
///
/// [bookmarkKey] is what BookmarkService calls the text, kind included.
class SaveButton extends StatefulWidget {
  const SaveButton({super.key, required this.bookmarkKey});

  final String bookmarkKey;

  @override
  State<SaveButton> createState() => _SaveButtonState();
}

class _SaveButtonState extends State<SaveButton> {
  Future<void> _toggle() async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final uid =
        AuthService.instance.accountUid ?? (await signInAndReport(context))?.uid;
    if (uid == null || !mounted) return;
    final saved = await BookmarkService.instance.toggle(
      widget.bookmarkKey,
      uid: uid,
    );
    if (saved) UsageTracker.track(BhajanFeatures.bookmarkAdd);
    if (!mounted) return;
    setState(() {});
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(saved ? l10n.bookmarkAdded : l10n.bookmarkRemoved),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final uid = AuthService.instance.accountUid;
    return BookmarkButton(
      isBookmarked:
          uid != null &&
          BookmarkService.instance.isBookmarked(widget.bookmarkKey, uid: uid),
      onPressed: _toggle,
    );
  }
}
