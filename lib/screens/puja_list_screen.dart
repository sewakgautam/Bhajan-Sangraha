import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/puja.dart';
import '../services/bhajan_features.dart';
import '../services/hive_service.dart';
import '../services/sync_service.dart';
import '../services/usage_tracker.dart';
import '../theme/app_theme.dart';
import '../utils/app_dates.dart';
import '../widgets/beta_badge.dart';
import '../widgets/branded_app_bar_title.dart';
import 'puja_detail_screen.dart';

/// Which icon stands for each deity.
///
/// Material has no Ganesh glyph, so these are approximations chosen to be
/// distinguishable at a glance rather than representational — the name
/// under each one does the identifying. Keyed off the corpus's `icon`
/// field so artwork can be swapped later without touching the data.
IconData pujaIcon(String key) => switch (key) {
  'ganesh' => Icons.auto_awesome_rounded,
  'vishnu' => Icons.brightness_7_rounded,
  'lakshmi' => Icons.spa_rounded,
  'shiva' => Icons.change_history_rounded,
  // The three daily vidhi. `nitya` is the short everyday puja, `surya` the
  // morning routine that opens with sunrise and the sun's arghya, and
  // `panchayatan` the five-seat arrangement — a grid reads as five places
  // laid out, which is the one thing that puja is about.
  'nitya' => Icons.self_improvement_rounded,
  'surya' => Icons.wb_sunny_rounded,
  'panchayatan' => Icons.grid_view_rounded,
  _ => Icons.local_fire_department_rounded,
};

/// गृह पूजा — the pujas a household can perform itself.
class PujaListScreen extends StatefulWidget {
  const PujaListScreen({super.key});

  @override
  State<PujaListScreen> createState() => _PujaListScreenState();
}

class _PujaListScreenState extends State<PujaListScreen> {
  @override
  void initState() {
    super.initState();
    UsageTracker.track(BhajanFeatures.pujaOpen);
  }

  Future<void> _refresh() async {
    await SyncService.instance.forceRefresh();
    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final dev = AppTheme.devanagariTextTheme(theme.textTheme);
    final pujas = HiveService.instance.getPujas();

    return Scaffold(
      appBar: AppBar(
        title: BrandedAppBarTitle(
          title: l10n.pujaScreenTitle,
          style: dev.headlineSmall,
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 14),
            child: Center(child: BetaBadge()),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: pujas.isEmpty
            ? ListView(
                children: [
                  const SizedBox(height: 100),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(
                      l10n.pujaNoPujasYet,
                      textAlign: TextAlign.center,
                      style: dev.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 28),
                // Two extra rows: the subtitle and the tradition note.
                itemCount: pujas.length + 2,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 2),
                      child: Text(
                        l10n.pujaListSubtitle,
                        style: dev.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    );
                  }
                  if (i == 1) return const PujaTraditionNote();
                  return _PujaCard(puja: pujas[i - 2]);
                },
              ),
      ),
    );
  }
}

/// The caution that puja practice varies by family, region and sampradaya.
///
/// Shown at the top of the list and again on every vidhi, because the two
/// are reached independently — the list can be skipped entirely by a deep
/// link or a back-and-forward — and because this is the one thing in the
/// module that is not safe to miss. Nobody should read a step here as the
/// only correct way their family has ever done it.
class PujaTraditionNote extends StatelessWidget {
  const PujaTraditionNote({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.secondaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: 17,
            color: scheme.onSecondaryContainer,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.pujaTraditionNote,
              style: AppTheme.devanagariTextTheme(theme.textTheme).bodySmall
                  ?.copyWith(color: scheme.onSecondaryContainer, height: 1.55),
            ),
          ),
        ],
      ),
    );
  }
}

class _PujaCard extends StatelessWidget {
  const _PujaCard({required this.puja});

  final Puja puja;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locale = Localizations.localeOf(context);
    final dev = AppTheme.devanagariTextTheme(theme.textTheme);
    final content = puja.content;

    return Material(
      color: scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          UsageTracker.track(BhajanFeatures.pujaVidhiOpen);
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => PujaDetailScreen(puja: puja)),
          );
        },
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: scheme.secondary.withValues(alpha: 0.28)),
          ),
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: scheme.secondary.withValues(alpha: 0.14),
                ),
                child: Icon(
                  pujaIcon(puja.icon),
                  size: 22,
                  color: scheme.secondary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      puja.nameDevanagari,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: dev.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (puja.subtitleDevanagari.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        puja.subtitleDevanagari,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: dev.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    // How long this is, before they commit to it.
                    Row(
                      children: [
                        Icon(
                          Icons.format_list_numbered_rounded,
                          size: 13,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          l10n.pujaStepCount(
                            AppDates.number(content.stepCount, locale),
                          ),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
