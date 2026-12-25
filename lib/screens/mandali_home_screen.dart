import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/mandali.dart';
import '../services/bhajan_features.dart';
import '../services/join_requests.dart';
import '../services/mandali_reminder_service.dart';
import '../services/usage_tracker.dart';
import '../services/mandali_cache.dart';
import '../services/mandali_service.dart';
import '../services/my_mandalis.dart';
import '../widgets/action_feedback.dart';
import '../widgets/banner_ad_widget.dart';
import '../widgets/big_choice.dart';
import '../widgets/mandali_requests.dart';
import 'mandali_create_screen.dart';
import 'mandali_scan_screen.dart';
import 'mandali_screen.dart';

/// Entry point: the groups this device belongs to, and the two ways in.
class MandaliHomeScreen extends StatefulWidget {
  const MandaliHomeScreen({super.key});

  @override
  State<MandaliHomeScreen> createState() => _MandaliHomeScreenState();
}

class _MandaliHomeScreenState extends State<MandaliHomeScreen> {
  /// What is drawn. Seeded from Hive so the first frame already shows the
  /// groups, then replaced when the network answers. This screen used to
  /// hold a spinner until every mandali had been fetched one after another.
  List<Mandali> _mandalis = const [];
  bool _refreshing = false;
  bool _stale = false;

  /// How many are asking to join, for the mandalis this person runs.
  Map<String, int> _asking = const {};

  @override
  void initState() {
    super.initState();
    UsageTracker.track(BhajanFeatures.mandaliOpen);
    // Read straight from Hive, no setState: this is the first frame's data.
    _mandalis = MandaliCache.instance.many(MyMandalis.instance.ids);
    // The network call waits for that frame to be on screen. Calling
    // setState from initState is not allowed, and there is nothing to gain
    // from starting a request a few milliseconds sooner.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    // Keep showing the cached copy underneath; a refresh is not a reason to
    // blank the screen.
    setState(() {
      _refreshing = true;
      if (_mandalis.isEmpty) {
        _mandalis = MandaliCache.instance.many(MyMandalis.instance.ids);
      }
    });
    try {
      final added = await JoinRequests.instance.reconcile();
      if (added.isNotEmpty) {
        unawaited(
          MandaliReminderService.instance.sync().catchError((Object e) {
            debugPrint('Reminders not set after being added: $e');
            return 0;
          }),
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context)!.mandaliJoined(added.last.name),
              ),
            ),
          );
        }
      }
      final result = await MandaliService.instance.fetchMany(
        MyMandalis.instance.ids,
      );
      // A mandali the representative deleted should leave this device too,
      // not sit in the list forever as a group that cannot be opened.
      for (final gone in result.missing) {
        await MyMandalis.instance.remove(gone);
        await MandaliCache.instance.forget(gone);
      }
      await MandaliCache.instance.pruneTo(MyMandalis.instance.ids);
      if (!mounted) return;
      setState(() {
        _mandalis = result.mandalis;
        _refreshing = false;
        // Reported by the service, because a cache fallback returns a
        // perfectly good Mandali and cannot be spotted from the list alone.
        _stale = result.anyFromCache;
      });
      await _countAsking(result.mandalis);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _refreshing = false;
        _stale = true;
      });
    }
  }

  Future<void> _countAsking(List<Mandali> mandalis) async {
    final svc = MandaliService.instance;
    final counts = <String, int>{};
    await Future.wait([
      for (final m in mandalis)
        if (m.isAdmin(svc.uid))
          svc
              .fetchRequests(m.id)
              .then((r) => counts[m.id] = r.length)
              .catchError((Object e) {
                debugPrint('Requests to join not counted: $e');
                return 0;
              }),
    ]);
    if (mounted) setState(() => _asking = counts);
  }

  Future<void> _cancelRequest(PendingJoin p) async {
    final l10n = AppLocalizations.of(context)!;
    if (!p.declined) {
      final sure = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.mandaliCancelRequest),
          content: Text(l10n.mandaliCancelRequestBody(p.name)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.mandaliKeepWaiting),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l10n.mandaliCancelRequest),
            ),
          ],
        ),
      );
      if (sure != true || !mounted) return;
      final done = await runWrite(
        context,
        () => MandaliService.instance.cancelRequest(p.id),
      );
      if (!done) return;
    }
    await JoinRequests.instance.remove(p.id);
    if (mounted) setState(() {});
  }

  Future<void> _join() async {
    final id = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const MandaliScanScreen()),
    );
    if (!mounted) return;
    if (id != null) {
      _open(id);
    } else {
      // Waiting to be added, perhaps, which belongs on the list.
      setState(() {});
    }
  }

  Future<void> _create() async {
    final id = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const MandaliCreateScreen()),
    );
    if (id != null && mounted) _open(id);
  }

  Future<void> _open(String id) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => MandaliScreen(mandaliId: id)));
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.mandaliTitle),
        // A thin line rather than a full-screen spinner: the list below is
        // already correct, this only says it is being checked.
        bottom: _refreshing
            ? const PreferredSize(
                preferredSize: Size.fromHeight(2),
                child: LinearProgressIndicator(minHeight: 2),
              )
            : null,
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: Builder(
          builder: (context) {
            final mandalis = _mandalis;
            final pending = JoinRequests.instance.all;
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                if (_stale && mandalis.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        Icon(
                          Icons.cloud_off,
                          size: 18,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l10n.mandaliOffline,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                for (final p in pending)
                  PendingJoinCard(
                    key: ValueKey('pending-${p.id}-${p.declined}'),
                    pending: p,
                    onAnswered: _refresh,
                    onDismiss: () => _cancelRequest(p),
                  ),
                if (pending.isNotEmpty) const SizedBox(height: 12),
                if (mandalis.isEmpty && pending.isNotEmpty)
                  const SizedBox.shrink()
                else if (mandalis.isEmpty && _refreshing)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (mandalis.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 20, 8, 28),
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 48,
                          backgroundColor: theme.colorScheme.primaryContainer,
                          child: Icon(
                            Icons.groups_rounded,
                            size: 56,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          l10n.mandaliEmptyTitle,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.mandaliEmptyBody,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  )
                else ...[
                  Text(l10n.mandaliMine, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 10),
                  for (final m in mandalis)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: BigActionCard(
                        icon: Icons.groups_rounded,
                        title: m.name,
                        help: m.mode == MandaliMode.line
                            ? l10n.mandaliModeLine
                            : l10n.mandaliModeRandom,
                        trailing: (_asking[m.id] ?? 0) == 0
                            ? null
                            : Badge(
                                label: Text('${_asking[m.id]}'),
                                child: Icon(
                                  Icons.person_add_alt,
                                  semanticLabel: l10n.mandaliRequests,
                                ),
                              ),
                        onTap: () => _open(m.id),
                      ),
                    ),
                ],
                // The two ways in, on the page itself and in words. Joining
                // is first and filled: most people join a mandali, only the
                // representative makes one.
                const SizedBox(height: 8),
                BigActionCard(
                  icon: Icons.qr_code_scanner_rounded,
                  title: l10n.mandaliJoinTitle,
                  help: l10n.mandaliJoinHelp,
                  strong: mandalis.isEmpty,
                  onTap: _join,
                ),
                const SizedBox(height: 12),
                BigActionCard(
                  icon: Icons.add_rounded,
                  title: l10n.mandaliCreateTitle,
                  help: l10n.mandaliCreateHelp,
                  onTap: _create,
                ),
                if (mandalis.isNotEmpty) ...[
                  // After the last group, never between them: a mandali
                  // list is two or three rows for most people, and an ad
                  // sitting among their own groups would read as one.
                  //
                  // Sized to the width this padded list actually offers.
                  // Asking for the full device width returns an ad 32dp
                  // wider than the space it is given, which overflows.
                  const SizedBox(height: 20),
                  Center(
                    child: BannerAdWidget(
                      width: MediaQuery.sizeOf(context).width - 32,
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
