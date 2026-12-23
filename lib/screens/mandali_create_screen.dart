import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/mandali.dart';
import '../services/auth_service.dart';
import '../services/bhajan_features.dart';
import '../services/usage_tracker.dart';
import '../services/mandali_reminder_service.dart';
import '../services/mandali_service.dart';
import '../services/my_mandalis.dart';
import '../services/sign_in_flow.dart';
import '../widgets/action_feedback.dart';
import '../widgets/auth_builder.dart';

/// Make a new mandali. Two text fields and one choice — nothing else, because
/// the representative is often setting this up standing in someone's front room.
///
/// The one thing asked for first is a Google account, and only here. A
/// mandali belongs to the uid that created it: that uid is what `admins`
/// holds and what the rules check before anyone may add a kirtan, set the
/// line or rename the group. An anonymous uid lives in one app's auth store
/// on one phone, so a representative who lost, broke, wiped or replaced that
/// phone lost the group with it — not the data, which is untouched in
/// Firestore, but every way back to it: nobody could be promoted, because
/// promoting needs an admin, and the code itself was only written down on
/// the phone that was gone.
///
/// With an account the same uid comes back on any phone, and
/// [MyMandalis.syncWithAccount] brings the code back with it. Joining is
/// deliberately left open — a village member scanning a QR at kirtan should
/// not be stopped at a Google screen; it is only the person taking
/// responsibility for the group who is asked to be reachable.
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
  bool _signingIn = false;

  @override
  void dispose() {
    _name.dispose();
    _myName.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_signingIn) return;
    setState(() => _signingIn = true);
    final user = await signInAndReport(context);
    if (!mounted) return;
    setState(() => _signingIn = false);
    if (user == null) return;
    // The account's name is a better suggestion than the empty field or the
    // anonymous blank that was offered a moment ago, but only when the
    // person has not already typed their own.
    final suggested = MandaliService.instance.suggestedName;
    if (_myName.text.trim().isEmpty && suggested != null) {
      _myName.text = suggested;
    }
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    if (!AuthService.instance.hasAccount) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.mandaliSignInWhy)));
      return;
    }
    if (_name.text.trim().isEmpty) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.mandaliNeedMandaliName)),
      );
      return;
    }
    if (_myName.text.trim().isEmpty) {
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
      if (!mounted) return;
      navigator.pop(id);
      // After closing, and on its own: the mandali exists by now, so a
      // problem asking about notifications must not be reported as a failure
      // to create it. Trying again made a second one.
      unawaited(
        MandaliReminderService.instance.requestPermission().then<void>(
          (_) {},
          onError: (Object e) => debugPrint('Permission not asked: $e'),
        ),
      );
    } catch (e) {
      debugPrint('Mandali not created: $e');
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(
        SnackBar(content: Text(mandaliErrorMessage(e, l10n))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.mandaliCreate)),
      // AuthBuilder, not a plain read: signing in happens on this screen, and
      // a session Firebase restores a moment after the first frame would
      // otherwise leave a signed-in representative staring at the gate.
      body: AuthBuilder(
        builder: (context, _) => AuthService.instance.hasAccount
            ? _form(context)
            : _signInGate(context),
      ),
    );
  }

  /// Why an account is needed, in terms of the group rather than of
  /// accounts: the person wants to make a mandali, not to sign in.
  Widget _signInGate(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 40, 24, 32),
      children: [
        Icon(Icons.shield_outlined, size: 64, color: scheme.primary),
        const SizedBox(height: 24),
        Text(
          l10n.mandaliSignInTitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: 14),
        Text(
          l10n.mandaliSignInWhy,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: scheme.onSurfaceVariant,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 32),
        FilledButton.icon(
          onPressed: _signingIn ? null : _signIn,
          icon: _signingIn
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.login),
          label: Text(
            l10n.mandaliSignInAction,
            style: theme.textTheme.titleMedium,
          ),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 18),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          l10n.mandaliSignInJoinNote,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _form(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
      children: [
        TextField(
          controller: _name,
          maxLength: MandaliService.maxNameLength,
          textCapitalization: TextCapitalization.words,
          style: theme.textTheme.titleMedium,
          decoration: InputDecoration(
            counterText: '',
            labelText: l10n.mandaliName,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _myName,
          maxLength: MandaliService.maxNameLength,
          textCapitalization: TextCapitalization.words,
          style: theme.textTheme.titleMedium,
          decoration: InputDecoration(
            counterText: '',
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
