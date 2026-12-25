import 'dart:async';

import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../l10n/app_localizations.dart';
import '../services/bhajan_features.dart';
import '../services/usage_tracker.dart';
import '../services/account_deletion.dart';
import '../services/auth_service.dart';
import '../services/consent_service.dart';
import '../services/notification_service.dart';
import '../services/prefs_service.dart';
import '../services/sign_in_flow.dart';
import '../theme/app_theme.dart';
import '../utils/app_dates.dart';
import '../widgets/auth_builder.dart';
import '../widgets/big_choice.dart';
import '../widgets/branded_app_bar_title.dart';
import '../widgets/feedback_dialog.dart';

import 'gita_quotes_screen.dart';

/// The More page: who you are, the Gita, then the settings.
///
/// Every setting shows its choices as large pictures with a word under each,
/// so it can be used by somebody who reads slowly or not at all. The ones
/// people change come first; signing out and deleting the account come last,
/// where they are not pressed by accident.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late double _fontSize = PrefsService.instance.getFontSize();
  late bool _dailyVerse = NotificationService.instance.dailyVerseOn;
  String? _version;

  @override
  void initState() {
    super.initState();
    UsageTracker.track(BhajanFeatures.settingsOpen);
    _loadVersion();
  }

  /// The version was hardcoded as "v1.0.0" and had already drifted from the
  /// build it shipped in, which makes a bug report useless.
  Future<void> _loadVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() => _version = '${info.version} (${info.buildNumber})');
    } catch (_) {
      // Leave it blank rather than print something that might be wrong.
    }
  }

  bool _busy = false;

  Future<void> _signIn() async {
    if (_busy) return;
    setState(() => _busy = true);
    // The same path as every other sign-in button, so they cannot drift
    // apart in what they sync or in what they say when it goes wrong.
    await signInAndReport(context);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _fontSize = PrefsService.instance.getFontSize();
    });
  }

  Future<void> _signOut() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l10n.signOutConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.signOut),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await AuthService.instance.signOut();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.mandaliActionFailed)));
    }
    if (mounted) setState(() {});
  }

  Future<void> _deleteAccount() async {
    final l10n = AppLocalizations.of(context)!;
    final navigator = Navigator.of(context, rootNavigator: true);
    final messenger = ScaffoldMessenger.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(l10n.deleteAccountQuestion),
        content: Text(l10n.deleteAccountBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              l10n.deleteAccount,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;

    // Nothing else may be touched while this runs: a bookmark saved half way
    // through would go to an account that is being taken apart.
    final working = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 20),
              Expanded(child: Text(l10n.deleteAccountWorking)),
            ],
          ),
        ),
      ),
    );
    unawaited(navigator.push(working));
    String said;
    try {
      await AccountDeletion.instance.run();
      said = l10n.deleteAccountDone;
    } catch (e) {
      debugPrint('Account not deleted: $e');
      said = l10n.deleteAccountFailed;
    }
    navigator.removeRoute(working);
    messenger.showSnackBar(
      SnackBar(content: Text(said), duration: const Duration(seconds: 6)),
    );
    if (mounted) setState(() {});
  }

  Future<void> _setDailyVerse(bool on) async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final saving = NotificationService.instance.setDailyVerse(on);
    setState(() => _dailyVerse = on);
    if (!await saving) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.notificationsBlocked)),
      );
    }
  }

  Future<void> _adPrivacy() async {
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    if (!await ConsentService.instance.showPrivacyOptions()) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.adPrivacyFailed)));
    }
  }

  void _setFontSize(double size) {
    setState(() => _fontSize = size);
    PrefsService.instance.setFontSize(
      size,
      uid: AuthService.instance.accountUid,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final devanagari = AppTheme.devanagariTextTheme(theme.textTheme);
    final locale = Localizations.localeOf(context);

    return Scaffold(
      appBar: AppBar(
        title: BrandedAppBarTitle(
          // "More", not "Settings": this tab now holds Gita Gyan as well,
          // and will hold the modules that do not earn a nav slot of their
          // own. Settings are the bulk of it, not the whole of it.
          title: l10n.navMore,
          style: devanagari.headlineSmall,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          // Wrapped so the panel follows the account rather than showing
          // whatever was true when the page was first built.
          AuthBuilder(
            builder: (context, _) =>
                _AccountPanel(busy: _busy, onSignIn: _signIn),
          ),
          const SizedBox(height: 8),

          // Gita Gyan used to have its own bottom-nav slot. It was the
          // least-opened of the five and it cost a place that भजन needed,
          // so it lives here — one tap further away, and still findable.
          BigActionCard(
            icon: Icons.auto_stories_rounded,
            title: l10n.homeTileGita,
            help: l10n.moreGitaSubtitle,
            onTap: () {
              UsageTracker.track(BhajanFeatures.gitaOpen);
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const GitaQuotesScreen()),
              );
            },
          ),

          _SectionLabel(l10n.language),
          AnimatedBuilder(
            animation: LocaleController.instance,
            builder: (context, _) => ChoiceButtons<String>(
              // Each in its own script, whichever the app is in.
              choices: const [
                Choice('ne', 'नेपाली', mark: 'अ'),
                Choice('en', 'English', mark: 'A'),
              ],
              selected: LocaleController.instance.locale.languageCode,
              onChanged: (v) => LocaleController.instance.setLocale(Locale(v)),
            ),
          ),

          _SectionLabel(l10n.fontSize),
          _FontCard(
            fontSize: _fontSize,
            onChanged: _setFontSize,
            devanagari: devanagari,
          ),

          _SectionLabel(l10n.theme),
          AnimatedBuilder(
            animation: ThemeController.instance,
            builder: (context, _) => ChoiceButtons<ThemeMode>(
              choices: [
                Choice(
                  ThemeMode.light,
                  l10n.themeLight,
                  icon: Icons.wb_sunny_rounded,
                ),
                Choice(
                  ThemeMode.dark,
                  l10n.themeDark,
                  icon: Icons.nightlight_round,
                ),
                Choice(
                  ThemeMode.system,
                  l10n.themeSystem,
                  icon: Icons.smartphone_rounded,
                ),
              ],
              selected: ThemeController.instance.mode,
              onChanged: ThemeController.instance.setThemeMode,
            ),
          ),

          _SectionLabel(l10n.calendar),
          AnimatedBuilder(
            // The locale matters here too: the example line below is
            // written in whichever script the app is currently in.
            animation: Listenable.merge([
              CalendarController.instance,
              LocaleController.instance,
            ]),
            builder: (context, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ChoiceButtons<CalendarSystem>(
                  choices: [
                    Choice(
                      CalendarSystem.bikramSambat,
                      l10n.calendarBs,
                      icon: Icons.temple_hindu_rounded,
                    ),
                    Choice(
                      CalendarSystem.gregorian,
                      l10n.calendarAd,
                      icon: Icons.public_rounded,
                    ),
                  ],
                  selected: CalendarController.instance.system,
                  onChanged: CalendarController.instance.setSystem,
                ),
                // Today in the chosen calendar, so the effect of the switch
                // is visible without leaving the page.
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                  child: Text(
                    AppDates.dateWithWeekday(DateTime.now(), locale),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),

          _SectionLabel(l10n.settingsNotifications),
          _SettingsCard(
            children: [
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                secondary: Icon(
                  Icons.notifications_outlined,
                  color: theme.colorScheme.primary,
                ),
                title: Text(
                  l10n.dailyVerse,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  l10n.dailyVerseHelp,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                value: _dailyVerse,
                onChanged: _setDailyVerse,
              ),
            ],
          ),

          _SectionLabel(l10n.settingsMore),
          ValueListenableBuilder<bool>(
            valueListenable: ConsentService.instance.hasPrivacyOptions,
            builder: (context, hasPrivacyOptions, _) => _SettingsCard(
              children: [
                // Only for people who were asked about ads in the first place;
                // they must be able to change their answer.
                if (hasPrivacyOptions)
                  _SettingsRow(
                    icon: Icons.privacy_tip_outlined,
                    title: l10n.adPrivacy,
                    subtitle: l10n.adPrivacyHelp,
                    onTap: _adPrivacy,
                  ),
                _SettingsRow(
                  icon: Icons.rate_review_outlined,
                  title: l10n.giveFeedback,
                  subtitle: l10n.moreFeedbackHelp,
                  onTap: () => showDialog<void>(
                    context: context,
                    barrierDismissible: false,
                    builder: (_) => const FeedbackDialog(),
                  ),
                ),
                // CC BY-SA asks for attribution, and until now the app only
                // carried it per bhajan. This says it once in a findable place.
                _SettingsRow(
                  icon: Icons.menu_book_outlined,
                  title: l10n.settingsSources,
                  subtitle: l10n.settingsSourcesBody,
                ),
                _SettingsRow(
                  icon: Icons.info_outline,
                  title: l10n.about,
                  subtitle: _version == null
                      ? 'Bhajan Sangraha'
                      : 'Bhajan Sangraha · ${l10n.settingsVersion(_version!)}',
                  // Debug-only: confirms the Crashlytics pipeline (Gradle
                  // plugin, Firebase wiring, upload) works end-to-end without
                  // waiting on a real user to hit a real bug. Never reachable
                  // in a release build.
                  onLongPress: kDebugMode
                      ? () => FirebaseCrashlytics.instance.crash()
                      : null,
                ),
              ],
            ),
          ),

          // Only for somebody with an account. Joining a mandali signs the
          // device in anonymously, and offering "Sign out" then would discard
          // the only identity the membership is attached to.
          AuthBuilder(
            builder: (context, _) => !AuthService.instance.hasAccount
                ? const SizedBox.shrink()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SectionLabel(l10n.settingsAccount),
                      _SettingsCard(
                        children: [
                          _SettingsRow(
                            icon: Icons.logout_rounded,
                            title: l10n.signOut,
                            onTap: _busy ? null : _signOut,
                          ),
                          _SettingsRow(
                            icon: Icons.delete_outline_rounded,
                            title: l10n.deleteAccount,
                            danger: true,
                            onTap: _busy ? null : _deleteAccount,
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// The panel at the top of the page.
///
/// Signed out, it is an invitation with a reason attached; signed in, it says
/// whose account this is.
class _AccountPanel extends StatelessWidget {
  const _AccountPanel({required this.busy, required this.onSignIn});

  /// Signing in. The account sync that follows can take several seconds, and
  /// a button that still looks pressable gets pressed again.
  final bool busy;

  final Future<void> Function() onSignIn;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    // Three states, not two. Joining a mandali signs the device in
    // anonymously, so currentUser is non-null for someone who has no
    // account at all — and the first version of this panel offered them
    // "Sign out", which would have discarded the only identity their
    // membership and any admin rights are attached to.
    final anonymous = AuthService.instance.isAnonymous;
    final user = AuthService.instance.hasAccount
        ? AuthService.instance.currentUser
        : null;
    final name = user?.displayName?.trim();
    final photo = user?.photoURL;

    final String title;
    final String body;
    if (user != null) {
      title = name?.isNotEmpty == true ? name! : (user.email ?? l10n.signIn);
      body = user.email ?? '';
    } else if (anonymous) {
      title = l10n.notSignedIn;
      body = l10n.settingsAnonHint;
    } else {
      title = l10n.notSignedIn;
      body = l10n.settingsSignedOutHint;
    }

    return Container(
      margin: const EdgeInsets.only(top: 8, bottom: 8),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        // The saffron-to-gold wash the rest of the app uses, kept faint so
        // the text on it stays comfortably readable in both themes.
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primaryContainer.withValues(alpha: 0.55),
            scheme.tertiaryContainer.withValues(alpha: 0.35),
          ],
        ),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: scheme.primary.withValues(alpha: 0.15),
                foregroundImage: (photo != null && photo.isNotEmpty)
                    ? NetworkImage(photo)
                    : null,
                // Offline this fails every time, and unhandled it is reported
                // as a crash. The initial underneath is the fallback already.
                onForegroundImageError: (photo != null && photo.isNotEmpty)
                    ? (_, _) {}
                    : null,
                child: Text(
                  // First letter of the name, or a neutral glyph with no
                  // account. Not an icon: an initial reads as "you".
                  (name != null && name.isNotEmpty)
                      ? name.characters.first.toUpperCase()
                      : '॥',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: scheme.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (body.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        body,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (user == null) ...[
            const SizedBox(height: 16),
            BigButton(
              onPressed: onSignIn,
              busy: busy,
              icon: anonymous ? Icons.link_rounded : Icons.login_rounded,
              label: anonymous ? l10n.settingsLinkAccount : l10n.signIn,
            ),
          ],
        ],
      ),
    );
  }
}

/// The heading over a group.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 28, 4, 10),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

/// A rounded group with hairlines between its rows.
class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Material, not a Container with a BoxDecoration. A ListTile paints its
    // highlight and ink splash onto the nearest Material ancestor, so a
    // decorated box in between covers them up — Flutter asserts about it in
    // debug, and in release the rows simply stop responding to touch.
    return Material(
      color: scheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.4)),
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                color: scheme.outlineVariant.withValues(alpha: 0.3),
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// One row: icon, title, optional second line, optional tap target.
class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.onLongPress,
    this.danger = false,
  });

  /// Something that cannot be taken back.
  final bool danger;

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: Icon(
        icon,
        size: 28,
        color: danger ? theme.colorScheme.error : theme.colorScheme.primary,
      ),
      title: Text(
        title,
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
          color: danger ? theme.colorScheme.error : null,
        ),
      ),
      subtitle: subtitle == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                subtitle!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
              ),
            ),
      trailing: onTap == null
          ? null
          : Icon(
              Icons.chevron_right,
              color: theme.colorScheme.onSurfaceVariant,
            ),
      onTap: onTap,
      onLongPress: onLongPress,
    );
  }
}

/// Font size, with a line of real Devanagari at the chosen size: the number
/// alone says nothing about whether it is readable.
class _FontCard extends StatelessWidget {
  const _FontCard({
    required this.fontSize,
    required this.onChanged,
    required this.devanagari,
  });

  final double fontSize;
  final ValueChanged<double> onChanged;
  final TextTheme devanagari;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const min = PrefsService.minFontSize;
    const max = PrefsService.maxFontSize;

    Widget step(IconData icon, String label, double to) => IconButton.filled(
      tooltip: label,
      onPressed: to == fontSize ? null : () => onChanged(to),
      iconSize: 30,
      style: IconButton.styleFrom(minimumSize: const Size(60, 60)),
      icon: Icon(icon),
    );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          step(
            Icons.text_decrease_rounded,
            l10n.fontSmaller,
            (fontSize - 2).clamp(min, max),
          ),
          Expanded(
            // The height of the largest size, so the buttons stay put while
            // the line between them grows.
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: max * 3.4),
              child: Center(
                child: Text(
                  // Known by heart, so the size is judged on its own.
                  'ॐ जय जगदीश हरे',
                  textAlign: TextAlign.center,
                  style: devanagari.bodyLarge?.copyWith(
                    fontSize: fontSize,
                    height: 1.6,
                  ),
                ),
              ),
            ),
          ),
          step(
            Icons.text_increase_rounded,
            l10n.fontLarger,
            (fontSize + 2).clamp(min, max),
          ),
        ],
      ),
    );
  }
}
