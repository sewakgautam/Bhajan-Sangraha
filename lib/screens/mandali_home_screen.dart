import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/mandali.dart';
import '../services/mandali_cache.dart';
import '../services/mandali_service.dart';
import '../services/my_mandalis.dart';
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

  @override
  void initState() {
    super.initState();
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
    final ids = MyMandalis.instance.ids;
    // Keep showing the cached copy underneath; a refresh is not a reason to
    // blank the screen.
    setState(() {
      _refreshing = true;
      if (_mandalis.isEmpty) {
        _mandalis = MandaliCache.instance.many(ids);
      }
    });
    try {
      final result = await MandaliService.instance.fetchMany(ids);
      await MandaliCache.instance.pruneTo(ids);
      if (!mounted) return;
      setState(() {
        _mandalis = result.mandalis;
        _refreshing = false;
        // Reported by the service, because a cache fallback returns a
        // perfectly good Mandali and cannot be spotted from the list alone.
        _stale = result.anyFromCache;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _refreshing = false;
        _stale = true;
      });
    }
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
                if (mandalis.isEmpty && _refreshing)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (mandalis.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Text(
                      l10n.mandaliNone,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                else ...[
                  Text(l10n.mandaliMine, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 10),
                  for (final m in mandalis)
                    Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        leading: CircleAvatar(
                          backgroundColor: theme.colorScheme.primaryContainer,
                          child: const Icon(Icons.groups),
                        ),
                        title: Text(m.name, style: theme.textTheme.titleMedium),
                        subtitle: Text(
                          m.mode == MandaliMode.line
                              ? l10n.mandaliModeLine
                              : l10n.mandaliModeRandom,
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _open(m.id),
                      ),
                    ),
                ],
                const SizedBox(height: 20),

                // Two big targets. Scanning comes first: most people join a
                // mandali, only the representative makes one.
                _BigButton(
                  icon: Icons.qr_code_scanner,
                  label: l10n.mandaliJoin,
                  filled: true,
                  onTap: () async {
                    final id = await Navigator.of(context).push<String>(
                      MaterialPageRoute(
                        builder: (_) => const MandaliScanScreen(),
                      ),
                    );
                    if (id != null && mounted) _open(id);
                  },
                ),
                const SizedBox(height: 12),
                _BigButton(
                  icon: Icons.add_circle_outline,
                  label: l10n.mandaliCreate,
                  filled: false,
                  onTap: () async {
                    final id = await Navigator.of(context).push<String>(
                      MaterialPageRoute(
                        builder: (_) => const MandaliCreateScreen(),
                      ),
                    );
                    if (id != null && mounted) _open(id);
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// A target big enough to hit without reading it carefully.
class _BigButton extends StatelessWidget {
  const _BigButton({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.filled,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = filled ? scheme.onPrimary : scheme.primary;
    return Material(
      color: filled ? scheme.primary : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: filled
            ? BorderSide.none
            : BorderSide(color: scheme.outlineVariant),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
          child: Row(
            children: [
              Icon(icon, size: 28, color: fg),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
