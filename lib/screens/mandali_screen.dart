import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:nepali_date_picker/nepali_date_picker.dart'
    as picker
    show showAdaptiveDatePicker;
import 'package:nepali_utils/nepali_utils.dart' show Language, NepaliDateTime;

import '../l10n/app_localizations.dart';
import '../models/mandali.dart';
import '../services/mandali_links.dart';
import '../services/mandali_cache.dart';
import '../services/prefs_service.dart';
import '../services/mandali_service.dart';
import '../services/my_mandalis.dart';
import '../utils/app_dates.dart';

/// The mandali itself.
///
/// The top of the screen answers the only two questions most people open this
/// for — what is happening now, and whose house is next — before any list.
class MandaliScreen extends StatelessWidget {
  const MandaliScreen({super.key, required this.mandaliId});

  final String mandaliId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final svc = MandaliService.instance;

    // initialData, so a mandali already on disk is on screen in the first
    // frame. The cache-first stream alone still yields on a microtask, which
    // is one frame of spinner for data the device already had.
    return StreamBuilder<Mandali?>(
      initialData: MandaliCache.instance.mandali(mandaliId),
      stream: svc.watch(mandaliId),
      builder: (context, ms) {
        final mandali = ms.data;
        if (mandali == null && ms.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (mandali == null) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(child: Text(l10n.mandaliNotFound)),
          );
        }
        final isAdmin = mandali.isAdmin(svc.uid);

        return Scaffold(
          appBar: AppBar(
            title: Text(mandali.name),
            actions: [
              IconButton(
                tooltip: l10n.mandaliShowQr,
                icon: const Icon(Icons.qr_code_2),
                onPressed: () => _showQr(context, mandali),
              ),
              PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'pause') {
                    await _pause(context, mandali);
                    return;
                  }
                  if (v == 'resume') {
                    await svc.resume(mandali.id);
                    return;
                  }
                  if (v == 'leave') {
                    await svc.leave(mandali.id);
                    await MyMandalis.instance.remove(mandali.id);
                    await MandaliCache.instance.forget(mandali.id);
                    if (context.mounted) Navigator.of(context).pop();
                  }
                },
                itemBuilder: (_) => [
                  if (isAdmin && !mandali.isSuspended)
                    PopupMenuItem(
                      value: 'pause',
                      child: Text(l10n.mandaliSuspend),
                    ),
                  if (isAdmin && mandali.isSuspended)
                    PopupMenuItem(
                      value: 'resume',
                      child: Text(l10n.mandaliResume),
                    ),
                  PopupMenuItem(value: 'leave', child: Text(l10n.mandaliLeave)),
                ],
              ),
            ],
          ),
          floatingActionButton: isAdmin
              ? FloatingActionButton.extended(
                  onPressed: () => _addSession(context, mandali),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.mandaliAddSession),
                )
              : null,
          body: StreamBuilder<List<MandaliSession>>(
            initialData: MandaliCache.instance.sessions(mandali.id),
            stream: svc.watchSessions(mandali.id),
            builder: (context, ss) {
              final sessions = ss.data ?? const <MandaliSession>[];
              // Derived from the time the representative set, so the card is
              // right even if nobody tapped anything.
              final ongoing = sessions
                  .where((s) => s.effectiveStatus() == SessionStatus.ongoing)
                  .firstOrNull;
              final upcoming = sessions
                  .where((s) => s.effectiveStatus() == SessionStatus.upcoming)
                  .toList();

              return StreamBuilder<List<MandaliMember>>(
                initialData: MandaliCache.instance.members(mandali.id),
                stream: svc.watchMembers(mandali.id),
                builder: (context, mems) {
                  final members = mems.data ?? const <MandaliMember>[];
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                    children: [
                      if (mandali.isSuspended)
                        _PausedBanner(
                          mandali: mandali,
                          isAdmin: isAdmin,
                          onResume: () => svc.resume(mandali.id),
                        )
                      else
                        _StatusCard(
                          ongoing: ongoing,
                          next: upcoming.firstOrNull,
                          isAdmin: isAdmin,
                          onMark: (s, status) => status == SessionStatus.ongoing
                              ? svc.setOngoing(mandali.id, s.id)
                              : svc.setSessionStatus(mandali.id, s.id, status),
                        ),
                      const SizedBox(height: 22),

                      if (upcoming.length > 1) ...[
                        _SectionTitle(l10n.mandaliNextWeek),
                        for (final s in upcoming.skip(1).take(5))
                          _SessionRow(
                            session: s,
                            isAdmin: isAdmin,
                            onDelete: () => svc.deleteSession(mandali.id, s.id),
                            onStart: () => svc.setOngoing(mandali.id, s.id),
                          ),
                        const SizedBox(height: 22),
                      ],

                      _SectionTitle(
                        mandali.mode == MandaliMode.line
                            ? l10n.mandaliLine
                            : l10n.mandaliMembers,
                      ),
                      if (mandali.mode == MandaliMode.line && isAdmin)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            l10n.mandaliLineHelp,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ),
                      _MemberList(
                        mandali: mandali,
                        members: members,
                        isAdmin: isAdmin,
                      ),

                      if (isAdmin && mandali.mode == MandaliMode.line) ...[
                        const SizedBox(height: 18),
                        OutlinedButton.icon(
                          onPressed: members.isEmpty
                              ? null
                              : () async {
                                  final messenger = ScaffoldMessenger.of(
                                    context,
                                  );
                                  final now = DateTime.now();
                                  await svc.generateFromLine(
                                    mandali.id,
                                    ordered: members,
                                    firstDate: DateTime(
                                      now.year,
                                      now.month,
                                      now.day + 7,
                                      18,
                                    ),
                                  );
                                  messenger.showSnackBar(
                                    SnackBar(
                                      content: Text(l10n.mandaliFilledWeeks),
                                    ),
                                  );
                                },
                          icon: const Icon(Icons.event_repeat),
                          label: Text(l10n.mandaliFillWeeks),
                        ),
                      ],
                    ],
                  );
                },
              );
            },
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------- QR sheet

  void _showQr(BuildContext context, Mandali mandali) {
    final l10n = AppLocalizations.of(context)!;
    final link = mandaliLink(mandali.id);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      // Without this the sheet is capped near half the screen height, and a
      // 230px QR plus the code and buttons overflows it on a short phone.
      isScrollControlled: true,
      builder: (ctx) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          24,
          4,
          24,
          36 + MediaQuery.viewInsetsOf(ctx).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(mandali.name, style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              l10n.mandaliQrHelp,
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                color: Theme.of(ctx).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            // White plate: a QR on a dark surface will not scan.
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: QrImageView(
                data: link,
                // Fit the screen rather than assume: 230 is the comfortable
                // size, but a 320dp phone has to shrink it to stay square
                // and fully visible.
                size: math.min(230.0, MediaQuery.sizeOf(ctx).width - 112),
                backgroundColor: Colors.white,
                // Medium recovers from a smudged or partly covered code
                // without making the pattern too dense to read on a phone.
                errorCorrectionLevel: QrErrorCorrectLevel.M,
              ),
            ),
            const SizedBox(height: 18),
            SelectableText(
              mandali.id,
              style: Theme.of(ctx).textTheme.headlineSmall?.copyWith(
                letterSpacing: 4,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(ctx);
                await Clipboard.setData(ClipboardData(text: link));
                messenger.showSnackBar(
                  SnackBar(content: Text(l10n.mandaliLinkCopied)),
                );
              },
              icon: const Icon(Icons.link),
              label: Text(l10n.mandaliCopyLink),
            ),
          ],
        ),
      ),
    );
  }

  /// Pauses the mandali: how long, and why.
  ///
  /// Offered as a few plain choices rather than a date picker, because this
  /// gets used on a bad day and "one week" is easier to mean than a date.
  Future<void> _pause(BuildContext context, Mandali mandali) async {
    final l10n = AppLocalizations.of(context)!;
    final reason = TextEditingController();

    final days = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.mandaliSuspend),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: reason,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l10n.mandaliSuspendReason,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 18),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(l10n.mandaliSuspendUntil),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final d in [7, 13, 30, 45])
                  ActionChip(
                    label: Text(
                      AppDates.number(d, Localizations.localeOf(ctx)),
                    ),
                    onPressed: () => Navigator.of(ctx).pop(d),
                  ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.mandaliCancel),
          ),
        ],
      ),
    );

    if (days == null) return;
    await MandaliService.instance.suspend(
      mandali.id,
      until: DateTime.now().add(Duration(days: days)),
      reason: reason.text,
    );
  }

  // ---------------------------------------------------------- add session

  Future<void> _addSession(BuildContext context, Mandali mandali) async {
    final l10n = AppLocalizations.of(context)!;
    // Fresh, not cache-first: this builds the rotation that gets written
    // back, so it has to reflect the line as it stands now.
    final members = await MandaliService.instance.fetchMembers(mandali.id);
    if (!context.mounted) return;

    final now = DateTime.now();
    // A Bikram Sambat picker when the user is on BS. Picking "December 8"
    // to mean "मंसिर २२" is the translation this setting exists to remove,
    // and it is worse in the picker than anywhere else — that is where the
    // mistake becomes a wrong kirtan date for the whole mandali.
    final date = CalendarController.instance.isBs
        ? (await picker.showAdaptiveDatePicker(
            context: context,
            initialDate: NepaliDateTime.now(),
            firstDate: NepaliDateTime.now().subtract(const Duration(days: 1)),
            lastDate: NepaliDateTime.now().add(const Duration(days: 365)),
            language: Localizations.localeOf(context).languageCode == 'ne'
                ? Language.nepali
                : Language.english,
          ))?.toDateTime()
        : await showDatePicker(
            context: context,
            initialDate: now,
            firstDate: now.subtract(const Duration(days: 1)),
            lastDate: now.add(const Duration(days: 365)),
          );
    if (date == null || !context.mounted) return;

    // The time matters now: it is what decides when the kirtan is announced
    // as started, and when "next week is at…" goes out.
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 18, minute: 0),
    );
    if (time == null || !context.mounted) return;

    String? hostUid;
    var isMandir = false;
    var venue = '';

    // Whose house — or the mandir, which is the "line broken" case.
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      // A mandali with twenty houses would otherwise run off the sheet.
      isScrollControlled: true,
      builder: (ctx) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(ctx).height * 0.7,
        ),
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              leading: const Icon(Icons.temple_hindu),
              title: Text(l10n.mandaliAtMandir),
              onTap: () => Navigator.of(ctx).pop('__mandir__'),
            ),
            const Divider(height: 1),
            for (final m in members)
              ListTile(
                leading: CircleAvatar(
                  child: Text(m.position?.toString() ?? '-'),
                ),
                title: Text(m.venue),
                subtitle: Text(m.name),
                onTap: () => Navigator.of(ctx).pop(m.uid),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !context.mounted) return;

    if (picked == '__mandir__') {
      isMandir = true;
      venue = l10n.mandaliAtMandir;
    } else {
      hostUid = picked;
      venue = members.firstWhere((m) => m.uid == picked).venue;
    }

    await MandaliService.instance.addSession(
      mandali.id,
      scheduledAt: DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      ),
      venueLabel: venue,
      hostUid: hostUid,
      isMandir: isMandir,
    );
  }
}

// =============================================================== widgets

/// Shown in place of the status card while the mandali is paused, so the
/// first thing anyone sees is that there is no kirtan and why.
class _PausedBanner extends StatelessWidget {
  const _PausedBanner({
    required this.mandali,
    required this.isAdmin,
    required this.onResume,
  });

  final Mandali mandali;
  final bool isAdmin;
  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final until = mandali.suspendedUntil;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.pause_circle,
                color: scheme.onErrorContainer,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  l10n.mandaliSuspended,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: scheme.onErrorContainer,
                  ),
                ),
              ),
            ],
          ),
          if (mandali.suspendReason != null &&
              mandali.suspendReason!.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              mandali.suspendReason!,
              style: theme.textTheme.headlineSmall?.copyWith(
                color: scheme.onErrorContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (until != null) ...[
            const SizedBox(height: 6),
            Text(
              l10n.mandaliSuspendedUntil(
                AppDates.dateWithWeekday(
                  until,
                  Localizations.localeOf(context),
                ),
              ),
              style: theme.textTheme.titleMedium?.copyWith(
                color: scheme.onErrorContainer.withValues(alpha: 0.85),
              ),
            ),
          ],
          if (isAdmin) ...[
            const SizedBox(height: 14),
            TextButton(
              onPressed: onResume,
              style: TextButton.styleFrom(
                foregroundColor: scheme.onErrorContainer,
                backgroundColor: scheme.onErrorContainer.withValues(
                  alpha: 0.14,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
              ),
              child: Text(l10n.mandaliResume),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}

/// The card at the top: what is happening now, and what is next.
class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.ongoing,
    required this.next,
    required this.isAdmin,
    required this.onMark,
  });

  final MandaliSession? ongoing;
  final MandaliSession? next;
  final bool isAdmin;
  final void Function(MandaliSession, SessionStatus) onMark;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (ongoing == null && next == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Row(
            children: [
              Icon(Icons.event_busy, color: scheme.onSurfaceVariant),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  l10n.mandaliNoPlan,
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        if (ongoing != null)
          _Banner(
            // Filled and green: the one card that should be unmistakable
            // across a room.
            background: scheme.primary,
            foreground: scheme.onPrimary,
            icon: Icons.volume_up,
            label: l10n.mandaliOngoing,
            venue: ongoing!.venueLabel,
            when: _when(context, ongoing!.scheduledAt),
            action: isAdmin
                ? _BannerAction(
                    label: l10n.mandaliMarkDone,
                    onTap: () => onMark(ongoing!, SessionStatus.done),
                  )
                : null,
          ),
        if (ongoing != null && next != null) const SizedBox(height: 12),
        if (next != null)
          _Banner(
            background: scheme.surfaceContainerHighest,
            foreground: scheme.onSurface,
            icon: next!.isMandir ? Icons.temple_hindu : Icons.home,
            label: ongoing == null ? l10n.mandaliNextUp : l10n.mandaliNextWeek,
            venue: next!.venueLabel,
            when: _when(context, next!.scheduledAt),
            action: isAdmin
                ? _BannerAction(
                    label: l10n.mandaliMarkOngoing,
                    onTap: () => onMark(next!, SessionStatus.ongoing),
                  )
                : null,
          ),
      ],
    );
  }

  /// "Today" and "Tomorrow" beat a date for someone skim-reading.
  static String _when(BuildContext context, DateTime? dt) {
    if (dt == null) return '';
    final l10n = AppLocalizations.of(context)!;
    final now = DateTime.now();
    final d = DateTime(dt.year, dt.month, dt.day);
    final today = DateTime(now.year, now.month, now.day);
    final diff = d.difference(today).inDays;
    final locale = Localizations.localeOf(context);
    final time = AppDates.time(dt, locale);
    if (diff == 0) return '${l10n.mandaliToday} · $time';
    if (diff == 1) return '${l10n.mandaliTomorrow} · $time';
    return AppDates.dateAndTime(dt, locale);
  }
}

class _BannerAction {
  const _BannerAction({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.background,
    required this.foreground,
    required this.icon,
    required this.label,
    required this.venue,
    required this.when,
    this.action,
  });

  final Color background;
  final Color foreground;
  final IconData icon;
  final String label;
  final String venue;
  final String when;
  final _BannerAction? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: foreground, size: 22),
              const SizedBox(width: 10),
              Text(
                label.toUpperCase(),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: foreground,
                  letterSpacing: 1.1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            venue,
            style: theme.textTheme.headlineSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (when.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              when,
              style: theme.textTheme.titleMedium?.copyWith(
                color: foreground.withValues(alpha: 0.85),
              ),
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: 14),
            TextButton(
              onPressed: action!.onTap,
              style: TextButton.styleFrom(
                foregroundColor: foreground,
                backgroundColor: foreground.withValues(alpha: 0.14),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
              ),
              child: Text(action!.label),
            ),
          ],
        ],
      ),
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({
    required this.session,
    required this.isAdmin,
    required this.onDelete,
    required this.onStart,
  });

  final MandaliSession session;
  final bool isAdmin;
  final VoidCallback onDelete;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(session.isMandir ? Icons.temple_hindu : Icons.home),
        title: Text(
          session.venueLabel,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        subtitle: Text(_StatusCard._when(context, session.scheduledAt)),
        trailing: isAdmin
            ? PopupMenuButton<String>(
                onSelected: (v) => v == 'start' ? onStart() : onDelete(),
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'start',
                    child: Text(l10n.mandaliMarkOngoing),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(l10n.mandaliDelete),
                  ),
                ],
              )
            : null,
      ),
    );
  }
}

/// The line. Draggable for an admin in line mode; a plain list otherwise.
class _MemberList extends StatelessWidget {
  const _MemberList({
    required this.mandali,
    required this.members,
    required this.isAdmin,
  });

  final Mandali mandali;
  final List<MandaliMember> members;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    final canReorder = isAdmin && mandali.mode == MandaliMode.line;

    if (!canReorder) {
      return Column(
        children: [for (final m in members) _tile(context, m, null)],
      );
    }

    return ReorderableListView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      // onReorderItem, unlike the deprecated onReorder, already accounts for
      // the item being removed first, so newIndex needs no adjustment.
      onReorderItem: (oldIndex, newIndex) {
        final next = [...members];
        next.insert(newIndex, next.removeAt(oldIndex));
        MandaliService.instance.reorder(mandali.id, next);
      },
      children: [
        for (var i = 0; i < members.length; i++) _tile(context, members[i], i),
      ],
    );
  }

  Widget _tile(BuildContext context, MandaliMember m, int? dragIndex) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final showNumber = mandali.mode == MandaliMode.line;

    return Card(
      key: ValueKey(m.uid),
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: showNumber
            ? CircleAvatar(
                backgroundColor: theme.colorScheme.primaryContainer,
                child: Text(
                  '${m.position ?? '-'}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              )
            : const CircleAvatar(child: Icon(Icons.person)),
        title: Text(m.name, style: theme.textTheme.titleMedium),
        subtitle: m.isAdmin ? Text(l10n.mandaliAdmin) : Text(m.venue),
        trailing: dragIndex == null
            ? null
            : ReorderableDragStartListener(
                index: dragIndex,
                child: const Padding(
                  padding: EdgeInsets.all(8),
                  child: Icon(Icons.drag_handle),
                ),
              ),
      ),
    );
  }
}
