import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/mandali.dart';
import '../services/join_requests.dart';
import '../services/mandali_service.dart';
import 'action_feedback.dart';

/// The people asking to join, with a yes and a no for each.
class JoinRequestsCard extends StatefulWidget {
  const JoinRequestsCard({
    super.key,
    required this.mandali,
    required this.requests,
  });

  final Mandali mandali;
  final List<MandaliRequest> requests;

  @override
  State<JoinRequestsCard> createState() => _JoinRequestsCardState();
}

class _JoinRequestsCardState extends State<JoinRequestsCard> {
  /// Being answered now, so a second tap does nothing.
  final _busy = <String>{};

  Future<void> _answer(MandaliRequest r, Future<void> Function() work) async {
    if (!_busy.add(r.uid)) return;
    setState(() {});
    try {
      await work();
    } finally {
      _busy.remove(r.uid);
      if (mounted) setState(() {});
    }
  }

  Future<void> _add(MandaliRequest r) => _answer(r, () async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    String message;
    try {
      final number = await MandaliService.instance.approveRequest(
        widget.mandali.id,
        r.uid,
      );
      message = number == null
          ? l10n.mandaliAdded(r.name)
          : l10n.mandaliAddedAt(r.name, '$number');
    } on RequestGoneException {
      message = l10n.mandaliRequestGone;
    } catch (e) {
      debugPrint('Adding a member failed: $e');
      message = l10n.mandaliAddFailed;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  });

  Future<void> _decline(MandaliRequest r) async {
    final l10n = AppLocalizations.of(context)!;
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(l10n.mandaliDeclineQuestion(r.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.mandaliCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.mandaliDecline),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    await _answer(
      r,
      () => runWrite(
        context,
        () => MandaliService.instance.declineRequest(widget.mandali.id, r.uid),
        done: l10n.mandaliDeclined(r.name),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Card(
      margin: EdgeInsets.zero,
      color: colors.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${l10n.mandaliRequests} (${widget.requests.length})',
              style: theme.textTheme.titleMedium?.copyWith(
                color: colors.onSecondaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (widget.mandali.mode == MandaliMode.line)
              Text(
                l10n.mandaliRequestLineHelp,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSecondaryContainer,
                ),
              ),
            for (final r in widget.requests)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                // The name on its own line, whole: it is what the decision
                // is made on, and it does not fit beside two buttons on a
                // small phone with large text.
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      r.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: colors.onSecondaryContainer,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _busy.contains(r.uid)
                                ? null
                                : () => _decline(r),
                            child: Text(l10n.mandaliDecline),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            onPressed: _busy.contains(r.uid)
                                ? null
                                : () => _add(r),
                            child: Text(l10n.mandaliApprove),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A mandali this person has asked to join, on their own list.
///
/// Listens while it is on screen: the representative is often in the same
/// room, and the group should open up as they tap.
class PendingJoinCard extends StatefulWidget {
  const PendingJoinCard({
    super.key,
    required this.pending,
    required this.onAnswered,
    required this.onDismiss,
  });

  final PendingJoin pending;
  final VoidCallback onAnswered;
  final VoidCallback onDismiss;

  @override
  State<PendingJoinCard> createState() => _PendingJoinCardState();
}

class _PendingJoinCardState extends State<PendingJoinCard> {
  StreamSubscription<void>? _answer;

  @override
  void initState() {
    super.initState();
    if (widget.pending.declined) return;
    _answer = MandaliService.instance
        .watchAnswer(widget.pending.id)
        .listen(
          (_) => widget.onAnswered(),
          onError: (Object e) => debugPrint('Request not followed: $e'),
        );
  }

  @override
  void dispose() {
    unawaited(_answer?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final declined = widget.pending.declined;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(18, 10, 6, 10),
        leading: CircleAvatar(
          backgroundColor: theme.colorScheme.surfaceContainerHighest,
          child: Icon(
            declined ? Icons.person_off_outlined : Icons.hourglass_top,
          ),
        ),
        title: Text(widget.pending.name, style: theme.textTheme.titleMedium),
        subtitle: Text(declined ? l10n.mandaliNotAdded : l10n.mandaliWaiting),
        trailing: IconButton(
          tooltip: declined ? l10n.mandaliHide : l10n.mandaliCancelRequest,
          icon: const Icon(Icons.close),
          onPressed: widget.onDismiss,
        ),
      ),
    );
  }
}
