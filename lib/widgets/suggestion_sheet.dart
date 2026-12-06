import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/auth_service.dart';
import '../services/feedback_service.dart';
import '../theme/app_theme.dart';

/// "Something here is wrong" — a correction attached to one thing.
///
/// Distinct from [FeedbackDialog], which asks how the app feels in general
/// and is raised by the app on a timer. This one is raised by the READER,
/// about the page in front of them, and carries [topic]/[subject] so the
/// report says which puja it came from. A correction that doesn't is
/// unactionable: "चरण ७ मा त्रुटि छ" could be any of four vidhis.
///
/// A bottom sheet rather than a dialog because the keyboard takes half the
/// screen on a phone and a centred dialog ends up squeezed above it.
Future<void> showSuggestionSheet(
  BuildContext context, {
  required String topic,
  required String subject,
  required String subjectLabel,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _SuggestionSheet(
      topic: topic,
      subject: subject,
      subjectLabel: subjectLabel,
    ),
  );
}

class _SuggestionSheet extends StatefulWidget {
  const _SuggestionSheet({
    required this.topic,
    required this.subject,
    required this.subjectLabel,
  });

  final String topic;
  final String subject;
  final String subjectLabel;

  @override
  State<_SuggestionSheet> createState() => _SuggestionSheetState();
}

class _SuggestionSheetState extends State<_SuggestionSheet> {
  final _controller = TextEditingController();
  bool _canSend = false;

  @override
  void initState() {
    super.initState();
    // Send stays disabled until there is something to send: an empty
    // report is worse than none, because it looks answered in the console.
    _controller.addListener(() {
      final can = _controller.text.trim().isNotEmpty;
      if (can != _canSend) setState(() => _canSend = can);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _send() {
    final message = _controller.text.trim();
    if (message.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;

    FeedbackService.instance.submit(
      message,
      uid: AuthService.instance.currentUser?.uid,
      topic: widget.topic,
      subject: widget.subject,
    );

    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.suggestThanks),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dev = AppTheme.devanagariTextTheme(theme.textTheme);

    return Padding(
      // Lifts the sheet clear of the keyboard.
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.edit_note_rounded,
                size: 22,
                color: scheme.secondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.suggestSheetTitle,
                  style: dev.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          // What this report will be filed against, shown before they type
          // — so nobody describes which puja they mean in the message
          // itself, and nobody worries that we won't know.
          Text(
            l10n.suggestSheetAbout(widget.subjectLabel),
            style: dev.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            autofocus: true,
            minLines: 3,
            maxLines: 6,
            maxLength: 500,
            textCapitalization: TextCapitalization.sentences,
            style: dev.bodyMedium?.copyWith(height: 1.5),
            decoration: InputDecoration(
              hintText: l10n.suggestSheetHint,
              hintStyle: dev.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.5,
              ),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 2),
          // Said plainly: sending this does not edit the app. Somebody who
          // reports a wrong mantra and sees it unchanged tomorrow should
          // not conclude we ignored them.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 15,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.suggestSheetNote,
                  style: dev.bodySmall?.copyWith(
                    height: 1.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l10n.cancel),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _canSend ? _send : null,
                icon: const Icon(Icons.send_rounded, size: 17),
                label: Text(l10n.suggestSend),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
