import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/mandali.dart';
import '../services/bhajan_features.dart';
import '../services/usage_tracker.dart';
import '../services/mandali_reminder_service.dart';
import '../services/mandali_service.dart';
import '../services/my_mandalis.dart';

/// Make a new mandali. Two text fields and one choice — nothing else, because
/// the representative is often setting this up standing in someone's front room.
class MandaliCreateScreen extends StatefulWidget {
  const MandaliCreateScreen({super.key});

  @override
  State<MandaliCreateScreen> createState() => _MandaliCreateScreenState();
}

class _MandaliCreateScreenState extends State<MandaliCreateScreen> {
  final _name = TextEditingController();
  late final _myName = TextEditingController(
    text: MandaliService.instance.suggestedName ?? '',
  );
  MandaliMode _mode = MandaliMode.line;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _myName.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    if (_name.text.trim().isEmpty || _myName.text.trim().isEmpty) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.mandaliNeedName)));
      return;
    }
    setState(() => _busy = true);
    try {
      final id = await MandaliService.instance.create(
        name: _name.text,
        mode: _mode,
        adminName: _myName.text,
      );
      await MyMandalis.instance.add(id);
      UsageTracker.track(BhajanFeatures.mandaliCreate);
      await MandaliReminderService.instance.requestPermission();
      navigator.pop(id);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.mandaliCreate)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
        children: [
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            style: theme.textTheme.titleMedium,
            decoration: InputDecoration(
              labelText: l10n.mandaliName,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _myName,
            textCapitalization: TextCapitalization.words,
            style: theme.textTheme.titleMedium,
            decoration: InputDecoration(
              labelText: l10n.mandaliYourName,
              helperText: l10n.mandaliNameHint,
              helperMaxLines: 2,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 28),

          Text(l10n.mandaliModeQuestion, style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          _ModeTile(
            icon: Icons.format_list_numbered,
            title: l10n.mandaliModeLine,
            help: l10n.mandaliModeLineHelp,
            selected: _mode == MandaliMode.line,
            onTap: () => setState(() => _mode = MandaliMode.line),
          ),
          const SizedBox(height: 10),
          _ModeTile(
            icon: Icons.shuffle,
            title: l10n.mandaliModeRandom,
            help: l10n.mandaliModeRandomHelp,
            selected: _mode == MandaliMode.random,
            onTap: () => setState(() => _mode = MandaliMode.random),
          ),

          const SizedBox(height: 32),
          FilledButton(
            onPressed: _busy ? null : _submit,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 18),
            ),
            child: _busy
                ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(l10n.mandaliCreate, style: theme.textTheme.titleMedium),
          ),
        ],
      ),
    );
  }
}

/// A choice shown as a card with an icon and a plain-language explanation,
/// rather than a radio button with a label.
class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.icon,
    required this.title,
    required this.help,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String help;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: selected
          ? scheme.primaryContainer
          : scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(
                icon,
                size: 30,
                color: selected
                    ? scheme.onPrimaryContainer
                    : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 3),
                    Text(
                      help,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (selected) Icon(Icons.check_circle, color: scheme.primary),
            ],
          ),
        ),
      ),
    );
  }
}
