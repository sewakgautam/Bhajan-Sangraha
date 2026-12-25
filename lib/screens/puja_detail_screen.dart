import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../models/puja.dart';
import '../models/puja_audio.dart';
import '../services/bhajan_features.dart';
import '../services/bookmark_service.dart';
import '../services/puja_audio_service.dart';
import '../services/usage_tracker.dart';
import '../theme/app_theme.dart';
import '../utils/app_dates.dart';
import '../widgets/beta_badge.dart';
import '../widgets/save_button.dart';
import '../widgets/suggestion_sheet.dart';
import 'puja_list_screen.dart' show PujaTraditionNote, pujaIcon;

/// One puja's full vidhi, start to finish.
///
/// ## Written for somebody mid-puja
///
/// This is not a page to browse — it is read standing at a chowki with the
/// lamp lit, one hand occupied, looking for where they got to. Everything
/// here follows from that:
///
///   * every part of the vidhi is its own CARD, so the eye can find the
///     boundary between "what this puja is for" and "what to do first"
///     without reading either;
///   * the steps are NUMBERED and the numbers are large, because "where was
///     I" is the question this screen answers most often;
///   * what to SAY is set apart from what to DO, on its own tinted panel,
///     so the mantra can be found without reading the instruction again;
///   * nothing is behind a tab or an expander. A puja is performed in
///     order, and hiding step eight inside a collapsed section means
///     hunting for it with wet fingers;
///   * the materials list comes first, because it is the one part read
///     BEFORE the puja starts rather than during it;
///   * a suggest button floats above all of it. This module states on every
///     page that practice varies by family and region — a reader who knows
///     their tradition does it differently, or spots an outright mistake,
///     needs somewhere to say so without leaving the vidhi, hunting through
///     Settings, and describing from memory which step it was.
///
/// ## Why headings are not small-caps labels
///
/// These headings were once `labelSmall` + `toUpperCase()` + letterspacing —
/// the usual way to mark a quiet section label. On Devanagari that does
/// nothing at all: `toUpperCase` has no effect on the script, so "पूजाको
/// उद्देश्य" rendered as small grey text sitting directly above a paragraph
/// of body text, and the two read as one undifferentiated block. Headings
/// here are therefore marked by SIZE, WEIGHT, an icon and a card edge —
/// devices that work in any script.
class PujaDetailScreen extends StatefulWidget {
  const PujaDetailScreen({super.key, required this.puja});

  final Puja puja;

  @override
  State<PujaDetailScreen> createState() => _PujaDetailScreenState();
}

class _PujaDetailScreenState extends State<PujaDetailScreen> {
  Puja get puja => widget.puja;

  late final PujaAudio _audio = puja.audio;

  /// Whether every clip of this puja is already on disk. Null until the
  /// first check finishes, so the menu does not flicker between labels.
  bool? _cached;

  @override
  void initState() {
    super.initState();
    if (!_audio.isEmpty) {
      unawaited(_refreshCached());
      PujaAudioService.instance.addListener(_showAudioError);
    }
  }

  @override
  void dispose() {
    // Narration belongs to this screen. Walking out of the vidhi stops it
    // rather than leaving a voice reading steps to an empty room.
    PujaAudioService.instance.removeListener(_showAudioError);
    unawaited(PujaAudioService.instance.stop());
    super.dispose();
  }

  /// The service has always kept the reason a clip did not play; nothing
  /// ever showed it, so tapping play offline did nothing visible at all.
  void _showAudioError() {
    final error = PujaAudioService.instance.lastError;
    if (error == null || !mounted) return;
    PujaAudioService.instance.takeError();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(error)));
  }

  Future<void> _refreshCached() async {
    final done = await PujaAudioService.instance.isFullyCached(_audio);
    if (mounted) setState(() => _cached = done);
  }

  Future<void> _download() async {
    final l10n = AppLocalizations.of(context)!;
    UsageTracker.track(BhajanFeatures.pujaAudioDownload);
    final failed = await PujaAudioService.instance.downloadAll(_audio);
    if (!mounted) return;
    await _refreshCached();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          failed == 0
              ? l10n.pujaAudioDownloaded
              : l10n.pujaAudioDownloadFailed(
                  AppDates.number(failed, Localizations.localeOf(context)),
                ),
        ),
      ),
    );
  }

  void _suggest(BuildContext context) {
    UsageTracker.track(BhajanFeatures.pujaSuggest);
    showSuggestionSheet(
      context,
      topic: 'puja',
      // The id, not the name: ids are stable, and a name typed in
      // Devanagari is awkward to match against the corpus later.
      subject: puja.id,
      subjectLabel: puja.nameDevanagari,
    );
  }

  void _copyMantra(BuildContext context, String title, String text) {
    final l10n = AppLocalizations.of(context)!;
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.pujaCopied(title)),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locale = Localizations.localeOf(context);
    final dev = AppTheme.devanagariTextTheme(theme.textTheme);
    final c = puja.content;

    // Numbered continuously across sections, not restarted per section.
    // "चरण ९" has to mean one thing in a vidhi, or the numbers are worse
    // than no numbers.
    var stepNumber = 0;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Icon(pujaIcon(puja.icon), size: 20, color: scheme.secondary),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                puja.nameDevanagari,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: dev.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        actions: [
          if (!_audio.isEmpty) ...[
            // One control, two states: start the vidhi playing, or stop it.
            // A separate stop button would sit dead most of the time.
            ListenableBuilder(
              listenable: PujaAudioService.instance,
              builder: (context, _) {
                final service = PujaAudioService.instance;
                final running = service.isWalkthrough && service.current != null;
                return IconButton(
                  icon: Icon(
                    running
                        ? Icons.stop_circle_outlined
                        : Icons.headphones_rounded,
                  ),
                  tooltip: running ? l10n.pujaListenStop : l10n.pujaListenAll,
                  onPressed: () {
                    if (running) {
                      unawaited(service.stop());
                    } else {
                      UsageTracker.track(BhajanFeatures.pujaListen);
                      unawaited(service.playWalkthrough(_audio));
                    }
                  },
                );
              },
            ),
            ListenableBuilder(
              listenable: PujaAudioService.instance,
              builder: (context, _) {
                final progress = PujaAudioService.instance.downloadProgress;
                if (progress != null) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Center(
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          value: progress,
                        ),
                      ),
                    ),
                  );
                }
                return IconButton(
                  icon: Icon(
                    _cached == true
                        ? Icons.offline_pin_rounded
                        : Icons.download_for_offline_outlined,
                  ),
                  tooltip: _cached == true
                      ? l10n.pujaAudioDownloaded
                      : l10n.pujaAudioDownload,
                  // Already on disk: nothing to fetch, and the filled icon
                  // says so.
                  onPressed: _cached == true ? null : () => unawaited(_download()),
                );
              },
            ),
          ],
          SaveButton(bookmarkKey: BookmarkService.pujaKey(puja.id)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _suggest(context),
        icon: const Icon(Icons.edit_note_rounded),
        label: Text(l10n.suggestFab, style: dev.labelLarge),
        backgroundColor: scheme.secondaryContainer,
        foregroundColor: scheme.onSecondaryContainer,
        // Extended rather than a bare icon: a lone pencil on a page of
        // religious instruction reads as "edit this", which is not on
        // offer. The word says what the button does.
        tooltip: l10n.suggestSheetTitle,
      ),
      body: ListView(
        // Bottom padding clears the FAB, so the last line of the closing
        // mantra is never parked underneath it.
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 92),
        children: [
          const Align(
            alignment: AlignmentDirectional.centerEnd,
            child: BetaBadge(),
          ),
          const SizedBox(height: 8),
          const PujaTraditionNote(),

          // Said once, plainly. Somebody who notices the narration is
          // synthetic should hear it from us first — and should know that
          // the mantras are not.
          if (!_audio.isEmpty) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.graphic_eq_rounded,
                  size: 14,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    l10n.pujaAudioNote,
                    style: dev.bodySmall?.copyWith(
                      height: 1.5,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],

          if (c.purpose.isNotEmpty) ...[
            const SizedBox(height: 12),
            _SectionCard(
              icon: Icons.lightbulb_outline_rounded,
              title: l10n.pujaSectionPurpose,
              accent: scheme.secondary,
              child: Text(
                c.purpose,
                style: dev.bodyMedium?.copyWith(height: 1.65),
              ),
            ),
          ],

          if (c.bestTime.isNotEmpty) ...[
            const SizedBox(height: 12),
            _SectionCard(
              icon: Icons.schedule_rounded,
              title: l10n.pujaSectionBestTime,
              accent: scheme.secondary,
              child: Text(
                c.bestTime,
                style: dev.bodyMedium?.copyWith(height: 1.65),
              ),
            ),
          ],

          if (c.materials.isNotEmpty) ...[
            const SizedBox(height: 12),
            _SectionCard(
              icon: Icons.inventory_2_outlined,
              title: l10n.pujaSectionMaterials,
              accent: scheme.secondary,
              child: _Bullets(items: c.materials),
            ),
          ],

          if (c.preparation.isNotEmpty) ...[
            const SizedBox(height: 12),
            _SectionCard(
              icon: Icons.checklist_rounded,
              title: l10n.pujaSectionPreparation,
              accent: scheme.secondary,
              child: _Numbered(items: c.preparation, locale: locale),
            ),
          ],

          // The vidhi itself. Saffron-edged, so the parts that are performed
          // are distinguishable at a glance from the parts that are read.
          for (var sectionIndex = 0;
              sectionIndex < c.sections.length;
              sectionIndex++) ...[
            const SizedBox(height: 12),
            _SectionCard(
              icon: Icons.format_list_numbered_rounded,
              title: c.sections[sectionIndex].title,
              accent: scheme.primary,
              // How long this stretch is, before they start it.
              trailing: c.sections[sectionIndex].steps.isEmpty
                  ? null
                  : l10n.pujaStepCount(
                      AppDates.number(
                        c.sections[sectionIndex].steps.length,
                        locale,
                      ),
                    ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0;
                      i < c.sections[sectionIndex].steps.length;
                      i++) ...[
                    if (i > 0)
                      Divider(
                        height: 26,
                        thickness: 0.7,
                        color: scheme.outlineVariant.withValues(alpha: 0.6),
                      ),
                    _StepTile(
                      number: ++stepNumber,
                      step: c.sections[sectionIndex].steps[i],
                      instructionClip: _audio.step(sectionIndex, i),
                      mantraClip: _audio.stepMantra(sectionIndex, i),
                      onCopyMantra:
                          c.sections[sectionIndex].steps[i].mantra.isEmpty
                          ? null
                          : () => _copyMantra(
                              context,
                              c.sections[sectionIndex].steps[i].heading,
                              c.sections[sectionIndex].steps[i].mantra,
                            ),
                    ),
                  ],
                ],
              ),
            ),
          ],

          if (c.mantras.isNotEmpty) ...[
            const SizedBox(height: 12),
            _SectionCard(
              icon: Icons.record_voice_over_outlined,
              title: l10n.pujaSectionMantras,
              accent: scheme.tertiary,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < c.mantras.length; i++) ...[
                    if (i > 0) const SizedBox(height: 16),
                    _MantraBlock(
                      title: c.mantras[i].title,
                      text: c.mantras[i].text,
                      note: c.mantras[i].note,
                      onCopy: () => _copyMantra(
                        context,
                        c.mantras[i].title,
                        c.mantras[i].text,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],

          if (c.katha != null) ...[
            const SizedBox(height: 12),
            _SectionCard(
              icon: Icons.menu_book_rounded,
              title: c.katha!.title.isNotEmpty
                  ? c.katha!.title
                  : l10n.pujaSectionKatha,
              accent: scheme.secondary,
              child: _KathaBlock(katha: c.katha!),
            ),
          ],

          if (c.aarti != null) ...[
            const SizedBox(height: 12),
            // Sung, and the high point of the puja — the one card given a
            // gradient rather than a flat surface.
            _SectionCard(
              icon: Icons.local_fire_department_rounded,
              title: c.aarti!.title.isNotEmpty
                  ? c.aarti!.title
                  : l10n.pujaSectionAarti,
              accent: scheme.tertiary,
              emphasis: true,
              onCopy: () =>
                  _copyMantra(context, c.aarti!.title, c.aarti!.text),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Set as verse: selectable, generously leaded, never
                  // truncated.
                  SelectableText(
                    c.aarti!.text,
                    style: dev.bodyMedium?.copyWith(
                      height: 1.9,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (c.aarti!.note.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      c.aarti!.note,
                      style: dev.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],

          if (c.closing != null) ...[
            const SizedBox(height: 12),
            _SectionCard(
              icon: Icons.volunteer_activism_outlined,
              title: c.closing!.title,
              accent: scheme.secondary,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (c.closing!.body.isNotEmpty)
                    Text(
                      c.closing!.body,
                      style: dev.bodyMedium?.copyWith(height: 1.65),
                    ),
                  if (c.closing!.mantra.isNotEmpty) ...[
                    if (c.closing!.body.isNotEmpty) const SizedBox(height: 11),
                    _MantraPanel(
                      text: c.closing!.mantra,
                      onCopy: () => _copyMantra(
                        context,
                        c.closing!.title,
                        c.closing!.mantra,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One part of the vidhi, framed.
///
/// The card edge is what separates "what this puja is for" from "what to do
/// first" — without it the page is one column of body text with faint
/// headings in it, which is how this screen read before.
///
/// [accent] tints the icon and the border, and nothing else: the heading
/// itself stays `onSurface` so a gold-accented card is as legible as a
/// maroon one. Colour here says WHICH KIND of part this is — maroon for
/// what you read, saffron for what you perform, gold for what you say or
/// sing — and never carries text contrast.
class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.icon,
    required this.title,
    required this.child,
    required this.accent,
    this.trailing,
    this.onCopy,
    this.emphasis = false,
  });

  final IconData icon;
  final String title;
  final Widget child;
  final Color accent;

  /// A short fact about this part — the step count, for a stretch of vidhi.
  final String? trailing;

  final VoidCallback? onCopy;

  /// Gradient rather than a flat surface. One card per page at most.
  final bool emphasis;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dev = AppTheme.devanagariTextTheme(theme.textTheme);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 15),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: emphasis ? null : scheme.surfaceContainerLow,
        gradient: emphasis
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  accent.withValues(alpha: 0.16),
                  scheme.primary.withValues(alpha: 0.06),
                ],
              )
            : null,
        border: Border.all(
          color: accent.withValues(alpha: emphasis ? 0.38 : 0.22),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9),
                  color: accent.withValues(alpha: 0.15),
                ),
                child: Icon(icon, size: 17, color: accent),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  title,
                  style: dev.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
              ),
              if (trailing != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    trailing!,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              if (onCopy != null)
                IconButton(
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 34,
                    minHeight: 34,
                  ),
                  color: scheme.onSurfaceVariant,
                  onPressed: onCopy,
                  tooltip: AppLocalizations.of(context)!.copyTooltip,
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 12),
            child: Divider(
              height: 1,
              thickness: 1,
              color: accent.withValues(alpha: 0.18),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _Bullets extends StatelessWidget {
  const _Bullets({required this.items});

  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dev = AppTheme.devanagariTextTheme(theme.textTheme);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 7, right: 9),
                  child: Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    item,
                    style: dev.bodyMedium?.copyWith(height: 1.55),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Numbered extends StatelessWidget {
  const _Numbered({required this.items, required this.locale});

  final List<String> items;
  final Locale locale;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dev = AppTheme.devanagariTextTheme(theme.textTheme);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < items.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 24,
                  child: Text(
                    // Nepali digits when the app is in Nepali: a vidhi in
                    // Devanagari with Latin step numbers reads as two
                    // documents stapled together.
                    '${AppDates.number(i + 1, locale)}.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    items[i],
                    style: dev.bodyMedium?.copyWith(height: 1.55),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// One step: its number, what to do, and what to say.
class _StepTile extends StatelessWidget {
  const _StepTile({
    required this.number,
    required this.step,
    required this.onCopyMantra,
    this.instructionClip,
    this.mantraClip,
  });

  final int number;
  final PujaStep step;
  final VoidCallback? onCopyMantra;

  /// This step's instructions, read aloud. Null if nothing was rendered for
  /// it, in which case no button appears.
  final PujaAudioClip? instructionClip;

  /// A person reciting this step's mantra. Null until somebody has recorded
  /// it — which is most of them, and is why this is a separate clip rather
  /// than part of [instructionClip]. See [PujaAudio].
  final PujaAudioClip? mantraClip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final locale = Localizations.localeOf(context);
    final dev = AppTheme.devanagariTextTheme(theme.textTheme);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The number, in a circle. Big enough to find by scrolling past
        // without reading anything.
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: scheme.primary.withValues(alpha: 0.16),
          ),
          child: Text(
            AppDates.number(number, locale),
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: scheme.primary,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      step.heading,
                      style: dev.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (instructionClip != null)
                    _ClipPlayButton(
                      clip: instructionClip!,
                      tooltip: AppLocalizations.of(context)!.pujaListenStep,
                    ),
                ],
              ),
              if (step.body.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  step.body,
                  style: dev.bodyMedium?.copyWith(
                    height: 1.6,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
              if (step.mantra.isNotEmpty) ...[
                const SizedBox(height: 9),
                _MantraPanel(
                  text: step.mantra,
                  onCopy: onCopyMantra,
                  clip: mantraClip,
                ),
              ],
              if (step.note.isNotEmpty) ...[
                const SizedBox(height: 9),
                // A caveat on a single step, where practice genuinely
                // differs. Marked, not blended into the instruction.
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: 15,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        step.note,
                        style: dev.bodySmall?.copyWith(
                          height: 1.5,
                          fontStyle: FontStyle.italic,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// What to say, on its own ground.
///
/// Selectable, and copyable where a copy handler is given: people send
/// these to family, and read them off a second phone propped by the lamp.
class _MantraPanel extends StatelessWidget {
  const _MantraPanel({required this.text, this.onCopy, this.clip});

  final String text;
  final VoidCallback? onCopy;

  /// A recording of somebody reciting this. Absent for most mantras, and
  /// deliberately never substituted with the synthetic voice that reads the
  /// instructions — see [PujaAudio].
  final PujaAudioClip? clip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dev = AppTheme.devanagariTextTheme(theme.textTheme);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(13, 11, 7, 11),
      decoration: BoxDecoration(
        color: scheme.tertiary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: scheme.tertiary, width: 3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SelectableText(
              text,
              style: dev.bodyMedium?.copyWith(
                height: 1.85,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Column(
            children: [
              if (clip != null)
                _ClipPlayButton(
                  clip: clip!,
                  tooltip: AppLocalizations.of(context)!.pujaListenMantra,
                  // Larger than the step's: this is the one people start
                  // deliberately and chant along with.
                  size: 21,
                ),
              if (onCopy != null)
                IconButton(
                  icon: const Icon(Icons.copy_rounded, size: 17),
                  visualDensity: VisualDensity.compact,
                  color: scheme.onSurfaceVariant,
                  onPressed: onCopy,
                  tooltip: AppLocalizations.of(context)!.copyTooltip,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A named mantra inside the mantra card.
class _MantraBlock extends StatelessWidget {
  const _MantraBlock({
    required this.title,
    required this.text,
    required this.note,
    required this.onCopy,
  });

  final String title;
  final String text;
  final String note;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dev = AppTheme.devanagariTextTheme(theme.textTheme);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title.isNotEmpty) ...[
          Text(
            title,
            style: dev.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
        ],
        _MantraPanel(text: text, onCopy: onCopy),
        if (note.isNotEmpty) ...[
          const SizedBox(height: 5),
          Text(
            note,
            style: dev.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _KathaBlock extends StatelessWidget {
  const _KathaBlock({required this.katha});

  final PujaKatha katha;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dev = AppTheme.devanagariTextTheme(theme.textTheme);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (katha.intro.isNotEmpty)
          Text(katha.intro, style: dev.bodyMedium?.copyWith(height: 1.65)),

        // That these are summaries, said plainly and up front.
        //
        // In warning colours rather than the quiet grey used for the other
        // notes on this page. Somebody performing the vrat is meant to hear
        // the whole katha, and five paragraphs they mistake for it is the
        // one error in this module that would matter religiously rather
        // than cosmetically.
        if (katha.isSummaryOnly) ...[
          if (katha.intro.isNotEmpty) const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: scheme.errorContainer.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: scheme.error.withValues(alpha: 0.35)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.report_problem_outlined,
                  size: 17,
                  color: scheme.onErrorContainer,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    katha.incompleteNote,
                    style: dev.bodySmall?.copyWith(
                      height: 1.55,
                      fontWeight: FontWeight.w600,
                      color: scheme.onErrorContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        // Each chapter on its own ground inside the katha card. Five
        // paragraphs of continuous prose was the other place this page read
        // as one block.
        for (final ch in katha.chapters) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(13, 11, 13, 12),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ch.title,
                  style: dev.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.secondary,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  ch.summary,
                  style: dev.bodyMedium?.copyWith(
                    height: 1.65,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Plays one clip, and shows which of the three things it is doing.
///
/// Rebuilt from [PujaAudioService] rather than from the screen's own state,
/// so the pause icon lands on whichever step is actually sounding while a
/// whole-vidhi walkthrough advances by itself.
class _ClipPlayButton extends StatelessWidget {
  const _ClipPlayButton({
    required this.clip,
    required this.tooltip,
    this.size = 19,
  });

  final PujaAudioClip clip;
  final String tooltip;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return ListenableBuilder(
      listenable: PujaAudioService.instance,
      builder: (context, _) {
        final service = PujaAudioService.instance;
        final loading = service.loadingClipId == clip.id;
        final playing = service.isPlayingClip(clip);

        return IconButton(
          visualDensity: VisualDensity.compact,
          iconSize: size,
          padding: const EdgeInsets.all(4),
          constraints: const BoxConstraints(),
          color: playing ? scheme.primary : scheme.onSurfaceVariant,
          tooltip: tooltip,
          // Disabled only while fetching: a tap mid-download would queue a
          // second play of the same clip.
          onPressed: loading ? null : () => unawaited(service.toggle(clip)),
          icon: loading
              ? SizedBox(
                  width: size,
                  height: size,
                  child: const CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(
                  playing
                      ? Icons.pause_circle_filled_rounded
                      : Icons.play_circle_outline_rounded,
                ),
        );
      },
    );
  }
}
