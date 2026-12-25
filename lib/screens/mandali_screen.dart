import 'dart:async';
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
import '../services/bhajan_features.dart';
import '../services/join_requests.dart';
import '../services/review_prompt.dart';
import '../services/usage_tracker.dart';
import '../services/mandali_links.dart';
import '../services/mandali_cache.dart';
import '../services/prefs_service.dart';
import '../services/mandali_reminder_service.dart';
import '../services/mandali_service.dart';
import '../services/my_mandalis.dart';
import '../utils/app_dates.dart';
import '../widgets/action_feedback.dart';
import '../widgets/mandali_edit_dialogs.dart';
import '../widgets/mandali_requests.dart';

/// The mandali itself.
///
/// The top of the screen answers the only two questions most people open this
/// for — what is happening now, and whose house is next — before any list.
class MandaliScreen extends StatefulWidget {
  const MandaliScreen({super.key, required this.mandaliId});

  final String mandaliId;

  @override
  State<MandaliScreen> createState() => _MandaliScreenState();
}

class _MandaliScreenState extends State<MandaliScreen> {
  String get mandaliId => widget.mandaliId;

  /// Opened once, in initState, and NOT in build.
  ///
  /// These used to be created inside build(), so every rebuild threw away
  /// the Firestore listeners and started new ones. An update that arrived
  /// during the gap was simply missed, which is how two phones ended up
  /// disagreeing about who the representative is — one had seen the change
  /// to `admins`, the other had been resubscribing at the moment it landed.
  late final Stream<Mandali?> _mandali;
  late final Stream<List<MandaliSession>> _sessions;
  late final Stream<List<MandaliMember>> _members;

  @override
  void initState() {
    super.initState();
    final svc = MandaliService.instance;
    _mandali = _shared(svc.watch(mandaliId));
    _sessions = _shared(svc.watchSessions(mandaliId));
    _members = _shared(svc.watchMembers(mandaliId));
    // The top card is worked out from the clock, so it has to be looked at
    // again as time passes: left open, it went on saying "next" about a
    // kirtan that had started.
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
    // The cached copy is what the first frame draws, and it can be out of
    // date — someone else may have been made representative since. One
    // read corrects it without waiting for the listener's first snapshot.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) svc.fetch(mandaliId);
    });
  }

  /// A broadcast copy that ends with this screen.
  ///
  /// A broadcast stream keeps its source running after its last listener has
  /// gone, so every visit to a mandali used to leave three live Firestore
  /// listeners behind for as long as the app ran.
  Stream<T> _shared<T>(Stream<T> source) =>
      source.asBroadcastStream(onListen: _sources.add);

  final _sources = <StreamSubscription<Object?>>{};

  /// Who is asking to join. Only a representative may read this, so it is
  /// listened to from the moment this person is seen to be one.
  List<MandaliRequest> _requests = const [];
  StreamSubscription<List<MandaliRequest>>? _requestsSub;

  void _followRequests({required bool isAdmin}) {
    if (isAdmin == (_requestsSub != null)) return;
    if (!isAdmin) {
      unawaited(_requestsSub?.cancel());
      _requestsSub = null;
      _requests = const [];
      return;
    }
    _requestsSub = MandaliService.instance.watchRequests(mandaliId).listen((
      list,
    ) {
      unawaited(
        JoinRequests.instance.markSeen(mandaliId, [for (final r in list) r.uid]),
      );
      if (mounted) setState(() => _requests = list);
    }, onError: (Object e) => debugPrint('Requests to join not read: $e'));
  }
  late final Timer _clock;

  @override
  void dispose() {
    _clock.cancel();
    unawaited(_requestsSub?.cancel());
    for (final source in _sources) {
      unawaited(source.cancel());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final svc = MandaliService.instance;

    // initialData, so a mandali already on disk is on screen in the first
    // frame. The cache-first stream alone still yields on a microtask, which
    // is one frame of spinner for data the device already had.
    return StreamBuilder<Mandali?>(
      initialData: MandaliCache.instance.mandali(mandaliId),
      stream: _mandali,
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
        _followRequests(isAdmin: isAdmin);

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
                  if (v == 'edit') {
                    await _editMandali(context, mandali);
                    return;
                  }
                  if (v == 'pause') {
                    await _pause(context, mandali);
                    return;
                  }
                  if (v == 'resume') {
                    await runWrite(context, () => svc.resume(mandali.id));
                    return;
                  }
                  if (v == 'leave') {
                    await _leave(context, mandali);
                  }
                },
                itemBuilder: (_) => [
                  if (isAdmin)
                    PopupMenuItem(value: 'edit', child: Text(l10n.mandaliEdit)),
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
              // Two things a representative actually does: put a kirtan on
              // the programme, and get people into the group. Adding members
              // used to be a small QR icon in the app bar, which is not where
              // anyone looks for it.
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    FloatingActionButton.extended(
                      heroTag: 'mandali-add-member',
                      onPressed: () => _showQr(context, mandali),
                      icon: const Icon(Icons.person_add_alt),
                      label: Text(l10n.mandaliAddMember),
                      // The secondary of the two, so it reads as the quieter
                      // one without being hidden.
                      backgroundColor: Theme.of(
                        context,
                      ).colorScheme.secondaryContainer,
                      foregroundColor: Theme.of(
                        context,
                      ).colorScheme.onSecondaryContainer,
                    ),
                    const SizedBox(height: 12),
                    FloatingActionButton.extended(
                      heroTag: 'mandali-add-session',
                      onPressed: () => _addSession(context, mandali),
                      icon: const Icon(Icons.add),
                      label: Text(l10n.mandaliAddSession),
                    ),
                  ],
                )
              : null,
          body: StreamBuilder<List<MandaliSession>>(
            initialData: MandaliCache.instance.sessions(mandali.id),
            stream: _sessions,
            builder: (context, ss) {
              return StreamBuilder<List<MandaliMember>>(
                initialData: MandaliCache.instance.members(mandali.id),
                stream: _members,
                builder: (context, mems) {
                  final members = mems.data ?? const <MandaliMember>[];
                  final sessions = [
                    for (final s in ss.data ?? const <MandaliSession>[])
                      s.namedFrom(members),
                  ];
                  // Derived from the time the representative set, so the card
                  // is right even if nobody tapped anything.
                  final ongoing = sessions
                      .where(
                        (s) => s.effectiveStatus() == SessionStatus.ongoing,
                      )
                      .firstOrNull;
                  final upcoming = sessions
                      .where(
                        (s) => s.effectiveStatus() == SessionStatus.upcoming,
                      )
                      .toList();
                  return ListView(
                    // Clears two stacked extended FABs, not one.
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 168),
                    children: [
                      // Above everything: somebody is waiting for an answer,
                      // often standing next to the person holding this phone.
                      if (isAdmin && _requests.isNotEmpty) ...[
                        JoinRequestsCard(
                          mandali: mandali,
                          requests: _requests,
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (mandali.isSuspended)
                        _PausedBanner(
                          mandali: mandali,
                          isAdmin: isAdmin,
                          onResume: () => runWrite(
                            context,
                            () => svc.resume(mandali.id),
                          ),
                        )
                      else
                        _StatusCard(
                          mandaliId: mandali.id,
                          myUid: svc.uid,
                          myName: members
                              .where((m) => m.uid == svc.uid)
                              .map((m) => m.name)
                              .firstOrNull,
                          ongoing: ongoing,
                          next: upcoming.firstOrNull,
                          isAdmin: isAdmin,
                          onMark: (s, status) => runWrite(
                            context,
                            () => status == SessionStatus.ongoing
                                ? svc.setOngoing(mandali.id, s.id)
                                : svc.setSessionStatus(
                                    mandali.id,
                                    s.id,
                                    status,
                                  ),
                          ),
                        ),
                      const SizedBox(height: 22),

                      if (upcoming.length > 1) ...[
                        _SectionTitle(l10n.mandaliNextWeek),
                        for (final s in upcoming.skip(1).take(5))
                          _SessionRow(
                            session: s,
                            isAdmin: isAdmin,
                            onDelete: () => _deleteSession(context, mandali, s),
                            onStart: () => runWrite(
                              context,
                              () => svc.setOngoing(mandali.id, s.id),
                            ),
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
                        myUid: svc.uid,
                        onEditSelf: (m) => _editMember(context, mandali, m),
                        onManage: (m) =>
                            _manageMember(context, mandali, members, m),
                      ),

                      if (isAdmin && mandali.mode == MandaliMode.line) ...[
                        const SizedBox(height: 18),
                        OutlinedButton.icon(
                          onPressed: members.isEmpty || _filling
                              ? null
                              : () => _fillWeeks(context, mandali, members),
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

  bool _filling = false;

  /// Puts the next eight weeks on the programme.
  ///
  /// The button is off while this runs. It adds rather than replaces, so an
  /// impatient second tap used to put every kirtan down twice.
  Future<void> _fillWeeks(
    BuildContext context,
    Mandali mandali,
    List<MandaliMember> members,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final now = DateTime.now();
    setState(() => _filling = true);
    await runWrite(
      context,
      () => MandaliService.instance.generateFromLine(
        mandali.id,
        ordered: members,
        firstDate: DateTime(now.year, now.month, now.day + 7, 18),
      ),
      done: l10n.mandaliFilledWeeks,
    );
    if (mounted) setState(() => _filling = false);
  }

  /// Takes one kirtan off the programme, once it is certain that was meant:
  /// it is one tap below "mark ongoing", everyone is told, and everyone's
  /// answers go with it.
  Future<void> _deleteSession(
    BuildContext context,
    Mandali mandali,
    MandaliSession session,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.mandaliDelete),
        content: Text(
          [
            session.venueLabel,
            _StatusCard._when(ctx, session.scheduledAt),
          ].where((s) => s.isNotEmpty).join('\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.mandaliCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              l10n.mandaliDelete,
              style: TextStyle(color: Theme.of(ctx).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (sure != true || !context.mounted) return;
    await runWrite(context, () async {
      await MandaliService.instance.deleteSession(mandali.id, session.id);
      return true;
    });
  }

  // ------------------------------------------------------------- QR sheet

  /// What a representative can do to one member.
  ///
  /// Handing the mandali over lives here rather than in a settings screen
  /// because it is a thing you do TO a person, and the person is who you are
  /// looking at when you decide to.
  Future<void> _editMandali(BuildContext context, Mandali mandali) async {
    final l10n = AppLocalizations.of(context)!;
    final edit = await askMandaliDetails(context, mandali);
    if (edit == null || !context.mounted) return;
    await runWrite(
      context,
      () => MandaliService.instance.updateMandali(
        mandali.id,
        name: edit.name,
        mode: edit.mode,
      ),
      done: l10n.mandaliSaved,
    );
  }

  Future<void> _editMember(
    BuildContext context,
    Mandali mandali,
    MandaliMember member,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final edit = await askMemberDetails(context, member);
    if (edit == null || !context.mounted) return;
    await runWrite(
      context,
      () => MandaliService.instance.updateMember(
        mandali.id,
        member.uid,
        name: edit.name,
        houseLabel: edit.houseLabel,
      ),
      done: l10n.mandaliSaved,
    );
  }

  Future<void> _manageMember(
    BuildContext context,
    Mandali mandali,
    List<MandaliMember> members,
    MandaliMember member,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final svc = MandaliService.instance;
    final isSelf = member.uid == svc.uid;
    final otherAdmins = mandali.admins.where((a) => a != member.uid).length;

    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                member.name,
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              subtitle: Text(member.isAdmin ? l10n.mandaliAdmin : member.venue),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(l10n.mandaliEditMember),
              onTap: () => Navigator.of(ctx).pop('edit'),
            ),
            if (!mandali.isAdmin(member.uid))
              ListTile(
                leading: const Icon(Icons.shield_outlined),
                title: Text(l10n.mandaliMakeAdmin),
                onTap: () => Navigator.of(ctx).pop('promote'),
              ),
            // Handing over is offered on someone else's row only, and only
            // while this device is in fact a representative.
            if (!isSelf && mandali.isAdmin(svc.uid))
              ListTile(
                leading: const Icon(Icons.swap_horiz),
                title: Text(l10n.mandaliHandOverTo(member.name)),
                onTap: () => Navigator.of(ctx).pop('handover'),
              ),
            // Refused for the last one, here and in the security rules.
            if (mandali.isAdmin(member.uid) && otherAdmins >= 1)
              ListTile(
                leading: const Icon(Icons.remove_moderator_outlined),
                title: Text(l10n.mandaliRemoveAdmin),
                onTap: () => Navigator.of(ctx).pop('demote'),
              ),
            if (!isSelf)
              ListTile(
                leading: Icon(
                  Icons.person_remove_outlined,
                  color: Theme.of(ctx).colorScheme.error,
                ),
                title: Text(
                  l10n.mandaliRemoveMember,
                  style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                ),
                onTap: () => Navigator.of(ctx).pop('remove'),
              ),
          ],
        ),
      ),
    );
    if (action == null) return;
    if (action == 'edit') {
      if (context.mounted) await _editMember(context, mandali, member);
      return;
    }

    // Taking someone else out of the group is not undoable from in here
    // either — they would need the QR again — so it asks first.
    if (action == 'remove') {
      if (!context.mounted) return;
      final sure = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.mandaliRemoveMember),
          content: Text(l10n.mandaliRemoveConfirm(member.name)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.mandaliCancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(
                l10n.mandaliRemoveMember,
                style: TextStyle(color: Theme.of(ctx).colorScheme.error),
              ),
            ),
          ],
        ),
      );
      if (sure != true) return;
    }

    if (!context.mounted) return;
    try {
      final sent = await switch (action) {
        'promote' => svc.promoteToAdmin(mandali.id, member.uid),
        'demote' => svc.demoteAdmin(mandali.id, member.uid),
        'handover' => svc.transferAdmin(mandali.id, member.uid),
        _ => svc.removeMember(mandali.id, member.uid),
      };
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            !sent
                ? l10n.savedWillSend
                : switch (action) {
                    'promote' => l10n.mandaliMadeAdmin(member.name),
                    'demote' => l10n.mandaliRemovedAdmin(member.name),
                    'handover' => l10n.mandaliHandedOver(member.name),
                    _ => l10n.mandaliRemovedMember(member.name),
                  },
          ),
        ),
      );
    } on LastAdminException {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.mandaliNeedsOneAdmin)),
      );
    } catch (e) {
      debugPrint('Member action failed: $e');
      messenger.showSnackBar(
        SnackBar(content: Text(mandaliErrorMessage(e, l10n))),
      );
    }
  }

  /// Leaving, with the last representative stopped before they strand the
  /// group. They are offered the two ways out that do not: hand over, or
  /// delete the mandali.
  Future<void> _leave(BuildContext context, Mandali mandali) async {
    final l10n = AppLocalizations.of(context)!;
    final svc = MandaliService.instance;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    if (svc.isLastAdmin(mandali)) {
      // Fetched here rather than passed in: this runs from the app bar menu,
      // which is built before the members stream has produced anything, and
      // the hand-over list has to be the line as it stands now.
      final members = await svc.fetchMembers(mandali.id);
      if (!context.mounted) return;
      final others = members.where((m) => m.uid != svc.uid).toList();
      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.mandaliLastAdminTitle),
          content: Text(l10n.mandaliLastAdminBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l10n.mandaliCancel),
            ),
            if (others.isNotEmpty)
              TextButton(
                onPressed: () => Navigator.of(ctx).pop('handover'),
                child: Text(l10n.mandaliHandOver),
              ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop('delete'),
              child: Text(
                l10n.mandaliDeleteMandali,
                style: TextStyle(color: Theme.of(ctx).colorScheme.error),
              ),
            ),
          ],
        ),
      );
      if (choice == null || !context.mounted) return;

      if (choice == 'handover') {
        // Pick who gets it, then leave through the same path again — by
        // which point this device is no longer the last representative.
        final pick = await showDialog<MandaliMember>(
          context: context,
          builder: (ctx) => SimpleDialog(
            title: Text(l10n.mandaliHandOver),
            children: [
              for (final m in others)
                SimpleDialogOption(
                  onPressed: () => Navigator.of(ctx).pop(m),
                  child: ListTile(
                    leading: const Icon(Icons.person),
                    title: Text(m.name),
                  ),
                ),
            ],
          ),
        );
        if (pick == null || !context.mounted) return;
        try {
          await svc.transferAdmin(mandali.id, pick.uid);
        } catch (_) {
          if (!context.mounted) return;
          messenger.showSnackBar(
            SnackBar(content: Text(l10n.mandaliActionFailed)),
          );
          return;
        }
        if (!context.mounted) return;
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.mandaliHandedOver(pick.name))),
        );
        // Deliberately not leaving automatically: handing over and walking
        // away are two decisions, and the second one can wait.
        return;
      }

      final sure = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.mandaliDeleteMandali),
          content: Text(l10n.mandaliDeleteConfirm),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.mandaliCancel),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(
                l10n.mandaliDeleteMandali,
                style: TextStyle(color: Theme.of(ctx).colorScheme.error),
              ),
            ),
          ],
        ),
      );
      if (sure != true) return;
      try {
        await svc.deleteMandali(mandali.id);
        await MyMandalis.instance.remove(mandali.id);
      } catch (e) {
        debugPrint('Mandali not deleted: $e');
        messenger.showSnackBar(
          SnackBar(content: Text(mandaliErrorMessage(e, l10n))),
        );
        return;
      }
      if (!context.mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(l10n.mandaliDeleted)));
      navigator.pop();
      return;
    }

    // Leaving is one tap from a menu and cannot be undone from inside the
    // app: the member row goes, the turn in the line goes with it, and
    // getting back in needs the QR or the code from someone else.
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.mandaliLeaveConfirmTitle),
        content: Text(l10n.mandaliLeaveConfirmBody(mandali.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.mandaliCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              l10n.mandaliLeave,
              style: TextStyle(color: Theme.of(ctx).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (sure != true || !context.mounted) return;

    try {
      await svc.leave(mandali.id);
    } catch (_) {
      if (!context.mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(l10n.mandaliActionFailed)));
      return;
    }
    await MyMandalis.instance.remove(mandali.id);
    await MandaliCache.instance.forget(mandali.id);
    // The reminders are local alarms for a group this phone is no longer
    // in, so they would otherwise keep going off.
    // Not waited for: with several mandalis this reads every one of them,
    // and the person has already left.
    unawaited(
      MandaliReminderService.instance.sync().then<void>(
        (_) {},
        onError: (Object e) => debugPrint('Reminder sync failed: $e'),
      ),
    );
    if (!context.mounted) return;
    messenger.showSnackBar(SnackBar(content: Text(l10n.mandaliLeft)));
    navigator.pop();
  }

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

    if (days == null || !context.mounted) return;
    await runWrite(
      context,
      () => MandaliService.instance.suspend(
        mandali.id,
        until: DateTime.now().add(Duration(days: days)),
        reason: reason.text,
      ),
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

    String? note;
    if (picked == '__mandir__') {
      isMandir = true;
      venue = l10n.mandaliAtMandir;
      // Going to the mandir instead of the next house always has a reason —
      // Ekadasi, a festival — and it is the first thing everyone asks. The
      // kirtan can be saved without one, so this does not block.
      note = await _askMandirReason(context);
      if (!context.mounted) return;
    } else {
      hostUid = picked;
      venue = members.firstWhere((m) => m.uid == picked).venue;
    }

    UsageTracker.track(BhajanFeatures.mandaliSessionAdd);
    final saved = await runWrite(
      context,
      () => MandaliService.instance.addSession(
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
        note: note,
      ),
    );
    if (!saved) return;
    // After the write, so a failed save never asks for a rating.
    unawaited(ReviewPrompt.maybeAsk());
  }

  /// Asks why the kirtan is at the mandir this week. Empty means no reason
  /// given, which is allowed.
  Future<String?> _askMandirReason(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.mandaliMandirReason),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
          decoration: InputDecoration(
            hintText: l10n.mandaliMandirReasonHint,
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.mandaliMandirReasonSkip),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: Text(l10n.mandaliMandirReasonSave),
          ),
        ],
      ),
    );
    final trimmed = reason?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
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
    required this.mandaliId,
    required this.myUid,
    required this.myName,
    required this.ongoing,
    required this.next,
    required this.isAdmin,
    required this.onMark,
  });

  final String mandaliId;
  final String? myUid;

  /// This device's name as the village knows it, taken from the member row
  /// and stored on the answer so the host reads names, not uids.
  final String? myName;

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
            note: ongoing!.note,
            action: isAdmin
                ? _BannerAction(
                    label: l10n.mandaliMarkDone,
                    onTap: () => onMark(ongoing!, SessionStatus.done),
                  )
                : null,
          ),
        if (ongoing != null) _rsvp(context, ongoing!),
        if (ongoing != null && next != null) const SizedBox(height: 12),
        if (next != null)
          _Banner(
            background: scheme.surfaceContainerHighest,
            foreground: scheme.onSurface,
            icon: next!.isMandir ? Icons.temple_hindu : Icons.home,
            label: ongoing == null ? l10n.mandaliNextUp : l10n.mandaliNextWeek,
            venue: next!.venueLabel,
            when: _when(context, next!.scheduledAt),
            note: next!.note,
            action: isAdmin && next!.canStart()
                ? _BannerAction(
                    label: l10n.mandaliMarkOngoing,
                    onTap: () => onMark(next!, SessionStatus.ongoing),
                  )
                : null,
          ),
        if (next != null) _rsvp(context, next!),
      ],
    );
  }

  /// The RSVP strip under a banner.
  ///
  /// Hidden once the kirtan is over: answering for something that has
  /// already happened is noise, and the host only needs the list up to the
  /// evening itself.
  Widget _rsvp(BuildContext context, MandaliSession session) {
    if (session.effectiveStatus() == SessionStatus.done) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: _RsvpStrip(
        mandaliId: mandaliId,
        session: session,
        myUid: myUid,
        myName: myName,
        // The host sees who is coming, because they are the one cooking
        // and setting out mats. Everyone else just answers.
        isHost: session.hostUid != null && session.hostUid == myUid,
      ),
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

/// Answer buttons for a guest; for the host, who is actually coming.
///
/// The host is never asked whether they are coming. The kirtan is at their
/// house — the question is nonsense, and answering "आउँदिन" to it is not a
/// thing anyone can mean. They get the headcount instead, which is the only
/// reason this strip exists for them: knowing how much to cook and how many
/// mats to put down.
class _RsvpStrip extends StatefulWidget {
  const _RsvpStrip({
    required this.mandaliId,
    required this.session,
    required this.myUid,
    required this.myName,
    required this.isHost,
  });

  final String mandaliId;
  final MandaliSession session;
  final String? myUid;
  final String? myName;

  /// This device is hosting. A mandir kirtan has no host, so everybody
  /// answers for those.
  final bool isHost;

  @override
  State<_RsvpStrip> createState() => _RsvpStripState();
}

class _RsvpStripState extends State<_RsvpStrip> {
  String get mandaliId => widget.mandaliId;
  MandaliSession get session => widget.session;
  String? get myUid => widget.myUid;
  String? get myName => widget.myName;
  bool get isHost => widget.isHost;

  /// Opened once per kirtan and not in build, for the same reason as the
  /// streams in [_MandaliScreenState].
  late Stream<List<MandaliRsvp>> _rsvps = _open();

  Stream<List<MandaliRsvp>> _open() =>
      MandaliService.instance.watchRsvps(mandaliId, session.id);

  @override
  void didUpdateWidget(_RsvpStrip old) {
    super.didUpdateWidget(old);
    if (old.session.id != session.id || old.mandaliId != mandaliId) {
      _rsvps = _open();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return StreamBuilder<List<MandaliRsvp>>(
      key: ValueKey(session.id),
      initialData: MandaliCache.instance.rsvps(mandaliId, session.id),
      stream: _rsvps,
      builder: (context, snap) {
        // By the name they go by now, if it was corrected after answering.
        final names = {
          for (final m in MandaliCache.instance.members(mandaliId) ?? const [])
            m.uid: m.name,
        };
        final all = [
          for (final r in snap.data ?? const <MandaliRsvp>[])
            MandaliRsvp(
              uid: r.uid,
              name: names[r.uid] ?? r.name,
              status: r.status,
            ),
        ];
        final coming = all.where((r) => r.status == RsvpStatus.yes).toList();
        final notComing = all.where((r) => r.status == RsvpStatus.no).toList();
        final mine = all.where((r) => r.uid == myUid).firstOrNull;
        // The host is attending by definition: it is their house. They are
        // never asked, so without this they would be missing from their own
        // headcount — and the count exists precisely so they can cater for
        // everyone who will be in the room, themselves included.
        final addHost = isHost && !coming.any((r) => r.uid == myUid);
        final comingTotal = coming.length + (addHost ? 1 : 0);

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.5),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isHost) ...[
                Row(
                  children: [
                    Icon(Icons.home_filled, size: 18, color: scheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.mandaliRsvpAtMyHouse,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              // How many are coming is the host's business, not everyone's.
              // They are the one working out how much to cook and how many
              // mats to put down; for anyone else it is just a number that
              // invites second-guessing their own answer.
              if (isHost) ...[
                Text(
                  comingTotal == 0
                      ? l10n.mandaliRsvpNone
                      : l10n.mandaliRsvpCount(
                          AppDates.number(
                            comingTotal,
                            Localizations.localeOf(context),
                          ),
                        ),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (isHost)
                Text(
                  l10n.mandaliRsvpHostNote,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                )
              else ...[
                Text(
                  l10n.mandaliRsvpQuestion,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _RsvpButton(
                        label: l10n.mandaliRsvpYes,
                        icon: Icons.check,
                        selected: mine?.status == RsvpStatus.yes,
                        onTap: () => _answer(context, RsvpStatus.yes),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _RsvpButton(
                        label: l10n.mandaliRsvpNo,
                        icon: Icons.close,
                        selected: mine?.status == RsvpStatus.no,
                        onTap: () => _answer(context, RsvpStatus.no),
                      ),
                    ),
                  ],
                ),
                if (mine != null)
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      onPressed: () => _withdraw(context),
                      child: Text(l10n.mandaliRsvpClear),
                    ),
                  ),
              ],
              // Only the host, and only the names — a count is enough for
              // everyone else, and a public list of who declined would
              // make answering honestly harder.
              if (isHost && (all.isNotEmpty || addHost)) ...[
                const SizedBox(height: 14),
                _RsvpNames(
                  label: l10n.mandaliRsvpComing,
                  people: coming,
                  // Listed first, and as "you" rather than by name: the
                  // host is reading their own list.
                  extraFirst: addHost ? l10n.mandaliRsvpYou : null,
                ),
                if (notComing.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _RsvpNames(
                    label: l10n.mandaliRsvpNotComing,
                    people: notComing,
                    muted: true,
                  ),
                ],
              ],
            ],
          ),
        );
      },
    );
  }

  Future<void> _withdraw(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final withdrawn = await runWrite(
      context,
      () => MandaliService.instance.clearRsvp(mandaliId, session.id),
      done: l10n.mandaliRsvpCleared,
    );
    // The receipt for the answer no longer holds.
    if (withdrawn) {
      await MandaliReminderService.instance.dismiss(session.id.hashCode);
    }
  }

  Future<void> _answer(BuildContext context, RsvpStatus status) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    // The member row's name, so the host reads the name the village uses.
    final name = (myName ?? '').trim();
    if (name.isEmpty) {
      // The member list has not arrived, or this phone is not in it.
      messenger.showSnackBar(SnackBar(content: Text(l10n.mandaliActionFailed)));
      return;
    }
    try {
      final sent = await MandaliService.instance.setRsvp(
        mandaliId,
        session.id,
        status: status,
        name: name,
      );
      if (!sent) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.savedWillSend)));
      }
      UsageTracker.track(BhajanFeatures.mandaliRsvp);
      // A local notification as the receipt. It costs nothing, needs no
      // server, and is still in the shade later when someone wants to
      // check what they actually answered — which a snackbar is not.
      await MandaliReminderService.instance.showNow(
        id: session.id.hashCode,
        mandaliId: mandaliId,
        title: session.venueLabel,
        body: status == RsvpStatus.yes
            ? l10n.mandaliRsvpSavedYes(session.venueLabel)
            : l10n.mandaliRsvpSavedNo(session.venueLabel),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(mandaliErrorMessage(e, l10n))),
      );
    }
  }
}

class _RsvpButton extends StatelessWidget {
  const _RsvpButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return selected
        ? FilledButton.icon(
            onPressed: onTap,
            icon: Icon(icon, size: 18),
            label: Text(label, overflow: TextOverflow.ellipsis),
          )
        : OutlinedButton.icon(
            onPressed: onTap,
            icon: Icon(icon, size: 18, color: scheme.onSurfaceVariant),
            label: Text(label, overflow: TextOverflow.ellipsis),
          );
  }
}

class _RsvpNames extends StatelessWidget {
  const _RsvpNames({
    required this.label,
    required this.people,
    this.muted = false,
    this.extraFirst,
  });

  final String label;
  final List<MandaliRsvp> people;
  final bool muted;

  /// A chip with no RSVP document behind it, shown before the rest. The
  /// host is attending without ever having answered, so there is nothing
  /// in [people] to represent them.
  final String? extraFirst;

  @override
  Widget build(BuildContext context) {
    if (people.isEmpty && extraFirst == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
            letterSpacing: 1.1,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final name in [
              if (extraFirst != null) extraFirst!,
              for (final p in people) p.name,
            ])
              Chip(
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                label: Text(name),
                backgroundColor: muted
                    ? scheme.surfaceContainerHighest
                    : scheme.primaryContainer,
              ),
          ],
        ),
      ],
    );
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
    this.note,
    this.action,
  });

  final Color background;
  final Color foreground;
  final IconData icon;
  final String label;
  final String venue;
  final String when;

  /// Why it is at the mandir this week, when it is. The first thing
  /// everyone asks, so it belongs on the card rather than a detail screen.
  final String? note;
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
          if (note != null && note!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline,
                  size: 16,
                  color: foreground.withValues(alpha: 0.8),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    note!.trim(),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: foreground.withValues(alpha: 0.9),
                    ),
                  ),
                ),
              ],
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
        subtitle: Text(
          [
            _StatusCard._when(context, session.scheduledAt),
            if (session.note != null && session.note!.trim().isNotEmpty)
              session.note!.trim(),
          ].join(' · '),
        ),
        trailing: isAdmin
            ? PopupMenuButton<String>(
                onSelected: (v) => v == 'start' ? onStart() : onDelete(),
                itemBuilder: (_) => [
                  if (session.canStart())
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
    required this.myUid,
    required this.onEditSelf,
    required this.onManage,
  });

  final Mandali mandali;
  final List<MandaliMember> members;
  final bool isAdmin;

  final String? myUid;

  /// Opens this person's own name for correcting.
  final void Function(MandaliMember) onEditSelf;

  /// Opens the sheet of things a representative can do to one member.
  final void Function(MandaliMember) onManage;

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
        runWrite(
          context,
          () => MandaliService.instance.reorder(mandali.id, next),
        );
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
    final isMe = m.uid == myUid;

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
        // mandali.admins, not the row's own role: that array is what the
        // security rules and every control on this screen obey, so a badge
        // driven by anything else can promise powers the person lacks.
        subtitle: mandali.isAdmin(m.uid)
            ? Text(l10n.mandaliAdmin)
            : Text(m.venue),
        // Only a representative gets the sheet. Everyone else can correct
        // their own name, and the other rows are just information.
        onTap: isAdmin
            ? () => onManage(m)
            : isMe
            ? () => onEditSelf(m)
            : null,
        trailing: dragIndex == null
            ? (isAdmin
                  ? const Icon(Icons.more_vert, size: 20)
                  : isMe
                  ? const Icon(Icons.edit_outlined, size: 20)
                  : null)
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.more_vert, size: 20),
                  ReorderableDragStartListener(
                    index: dragIndex,
                    child: const Padding(
                      padding: EdgeInsets.all(8),
                      child: Icon(Icons.drag_handle),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
