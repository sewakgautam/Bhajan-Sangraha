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
import '../widgets/big_choice.dart';

/// Make a new mandali: its name, your name, and how the turns go. One question
/// to a screen with one button under it, because the representative is often
/// setting this up standing in someone's front room.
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

  static const _steps = 3;
  int _step = 0;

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

  void _back() => setState(() => _step--);

  /// On to the next question, or say what is missing from this one.
  void _next() {
    final l10n = AppLocalizations.of(context)!;
    final missing = switch (_step) {
      0 when _name.text.trim().isEmpty => l10n.mandaliNeedMandaliName,
      1 when _myName.text.trim().isEmpty => l10n.mandaliNeedName,
      _ => null,
    };
    if (missing != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(missing)));
      return;
    }
    if (_step == _steps - 1) {
      _submit();
      return;
    }
    // The last question has nothing to type.
    if (_step == _steps - 2) FocusScope.of(context).unfocus();
    setState(() => _step++);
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

    // Back goes to the question before, and leaves only from the first.
    return PopScope(
      canPop: _step == 0 && !_busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) _back();
      },
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.mandaliCreateTitle)),
        // AuthBuilder, not a plain read: signing in happens on this screen,
        // and a session Firebase restores a moment after the first frame would
        // otherwise leave a signed-in representative staring at the gate.
        body: SafeArea(
          child: AuthBuilder(
            builder: (context, _) => AuthService.instance.hasAccount
                ? _form(context)
                : _signInGate(context),
          ),
        ),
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
        BigButton(
          onPressed: _signIn,
          busy: _signingIn,
          icon: Icons.login_rounded,
          label: l10n.mandaliSignInAction,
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

    final last = _step == _steps - 1;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Semantics(
            label: l10n.mandaliStep('${_step + 1}', '$_steps'),
            child: Row(
              children: [
                for (var i = 0; i < _steps; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      height: 8,
                      decoration: BoxDecoration(
                        color: i <= _step
                            ? theme.colorScheme.primary
                            : theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView(
            key: ValueKey(_step),
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
            children: switch (_step) {
              0 => _question(
                context,
                icon: Icons.groups_rounded,
                question: l10n.mandaliNameQuestion,
                controller: _name,
                hint: l10n.mandaliNameExample,
              ),
              1 => _question(
                context,
                icon: Icons.person_rounded,
                question: l10n.mandaliYourNameQuestion,
                controller: _myName,
                hint: l10n.mandaliNameHint,
              ),
              _ => [
                ..._heading(
                  context,
                  Icons.calendar_month_rounded,
                  l10n.mandaliModeQuestion,
                ),
                _ModeTile(
                  icon: Icons.format_list_numbered_rounded,
                  title: l10n.mandaliModeLine,
                  help: l10n.mandaliModeLineHelp,
                  selected: _mode == MandaliMode.line,
                  onTap: () => setState(() => _mode = MandaliMode.line),
                ),
                const SizedBox(height: 14),
                _ModeTile(
                  icon: Icons.shuffle_rounded,
                  title: l10n.mandaliModeRandom,
                  help: l10n.mandaliModeRandomHelp,
                  selected: _mode == MandaliMode.random,
                  onTap: () => setState(() => _mode = MandaliMode.random),
                ),
              ],
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Column(
            children: [
              BigButton(
                onPressed: _next,
                busy: _busy,
                icon: last ? Icons.check_rounded : Icons.arrow_forward_rounded,
                label: last ? l10n.mandaliCreate : l10n.mandaliNext,
              ),
              if (_step > 0)
                TextButton(
                  onPressed: _busy ? null : _back,
                  style: TextButton.styleFrom(minimumSize: const Size(120, 48)),
                  child: Text(
                    l10n.mandaliBack,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _heading(BuildContext context, IconData icon, String text) {
    final theme = Theme.of(context);
    return [
      Icon(icon, size: 56, color: theme.colorScheme.primary),
      const SizedBox(height: 14),
      Text(
        text,
        textAlign: TextAlign.center,
        style: theme.textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w700,
          height: 1.35,
        ),
      ),
      const SizedBox(height: 24),
    ];
  }

  List<Widget> _question(
    BuildContext context, {
    required IconData icon,
    required String question,
    required TextEditingController controller,
    required String hint,
  }) => [
    ..._heading(context, icon, question),
    TextField(
      controller: controller,
      autofocus: true,
      maxLength: MandaliService.maxNameLength,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.next,
      onEditingComplete: _next,
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.titleLarge,
      decoration: InputDecoration(
        counterText: '',
        helperText: hint,
        helperMaxLines: 3,
        helperStyle: Theme.of(context).textTheme.bodyMedium,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 20,
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
  ];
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
      color: selected ? scheme.primaryContainer : scheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: selected ? scheme.primary : Colors.transparent,
          width: 2,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Icon(
                icon,
                size: 38,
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
              Icon(
                selected ? Icons.check_circle : Icons.circle_outlined,
                size: 28,
                color: selected ? scheme.primary : scheme.outline,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
