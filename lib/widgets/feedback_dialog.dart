import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/auth_service.dart';
import '../services/feedback_service.dart';

/// The weekly "how's the app?" prompt: one free-text field plus "send" or
/// "ask me later". Submitting queues the feedback locally and closes
/// immediately — FeedbackService handles getting it to Firestore in the
/// background, so this widget never shows a loading state.
class FeedbackDialog extends StatefulWidget {
  const FeedbackDialog({super.key});

  @override
  State<FeedbackDialog> createState() => _FeedbackDialogState();
}

class _FeedbackDialogState extends State<FeedbackDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _later() {
    FeedbackService.instance.snooze();
    Navigator.of(context).pop();
  }

  void _send() {
    final message = _controller.text.trim();
    if (message.isEmpty) {
      _later();
      return;
    }
    FeedbackService.instance.submit(
      message,
      uid: AuthService.instance.currentUser?.uid,
    );
    final l10n = AppLocalizations.of(context)!;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.feedbackThanks)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.feedbackPromptTitle),
      content: TextField(
        controller: _controller,
        autofocus: true,
        minLines: 3,
        maxLines: 5,
        maxLength: 500,
        decoration: InputDecoration(
          hintText: l10n.feedbackPromptHint,
          border: const OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(onPressed: _later, child: Text(l10n.feedbackLaterButton)),
        FilledButton(onPressed: _send, child: Text(l10n.feedbackSendButton)),
      ],
    );
  }
}
