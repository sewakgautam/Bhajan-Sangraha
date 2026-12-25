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
import '../widgets/branded_app_bar_title.dart';
import '../widgets/feedback_dialog.dart';
import '../widgets/font_controls.dart';

import 'gita_quotes_screen.dart';

/// Settings, as grouped cards under an account panel.
///
/// It used to be one flat ListView of Dividers, with three near-identical
/// `Padding(16,16,16,8)` + titleMedium + SegmentedButton blocks written out
/// by hand. Everything sat at the same visual level, so nothing was easy to
/// find, and every new setting added another twenty lines of boilerplate.
///
/// Now there are three pieces — [_SectionLabel], [_SettingsCard] and
/// [_ChoiceRow] — and each setting is a few lines that say what it is.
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
            builder: (context, _) => _AccountPanel(
              busy: _busy,
              onSignIn: _signIn,
              onSignOut: _signOut,
              onDelete: _deleteAccount,
            ),
          ),

          // Gita Gyan used to have its own bottom-nav slot. It was the
          // least-opened of the five and it cost a place that भजन needed,
          // so it lives here — one tap further away, and still findable.
          _SectionLabel(l10n.navQuotes),
          _SettingsCard(
            children: [
              _SettingsRow(
                icon: Icons.auto_stories_outlined,
                title: l10n.homeTileGita,
                subtitle: l10n.moreGitaSubtitle,
                onTap: () {
                  UsageTracker.track(BhajanFeatures.gitaOpen);
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const GitaQuotesScreen()),
                  );
                },
              ),
            ],
          ),

          _SectionLabel(l10n.settingsReading),
          _SettingsCard(
            children: [
              // A real line of Devanagari at the chosen size, because the
              // number alone says nothing about whether it is readable.
              _FontRow(
                fontSize: _fontSize,
                onChanged: _setFontSize,
                devanagari: devanagari,
              ),
            ],
          ),

          _SectionLabel(l10n.settingsAppearance),
          _SettingsCard(
            children: [
              AnimatedBuilder(
                animation: ThemeController.instance,
                builder: (context, _) => _ChoiceRow<ThemeMode>(
                  icon: Icons.brightness_6_outlined,
                  title: l10n.theme,
                  subtitle: l10n.settingsThemeHelp,
                  segments: [
                    ButtonSegment(
                      value: ThemeMode.light,
                      label: Text(l10n.themeLight),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      label: Text(l10n.themeDark),
                    ),
                    ButtonSegment(
                      value: ThemeMode.system,
                      label: Text(l10n.themeSystem),
                    ),
                  ],
                  selected: ThemeController.instance.mode,
                  onChanged: ThemeController.instance.setThemeMode,
                ),
              ),
              AnimatedBuilder(
                animation: LocaleController.instance,
                builder: (context, _) => _ChoiceRow<String>(
                  icon: Icons.translate,
                  title: l10n.language,
                  subtitle: l10n.settingsLanguageHelp,
                  segments: const [
                    ButtonSegment(value: 'ne', label: Text('नेपाली')),
                    ButtonSegment(value: 'en', label: Text('English')),
                  ],
                  selected: LocaleController.instance.locale.languageCode,
                  onChanged: (v) =>
                      LocaleController.instance.setLocale(Locale(v)),
                ),
              ),
              AnimatedBuilder(
                // The locale matters here too: the example line below is
                // written in whichever script the app is currently in.
                animation: Listenable.merge([
                  CalendarController.instance,
                  LocaleController.instance,
                ]),
                builder: (context, _) => _ChoiceRow<CalendarSystem>(
                  icon: Icons.event_outlined,
                  title: l10n.calendar,
                  // Today's date in the chosen calendar, so the effect of
                  // the switch is visible without leaving Settings.
                  subtitle: l10n.calendarExample(
                    AppDates.dateWithWeekday(DateTime.now(), locale),
                  ),
                  segments: [
                    ButtonSegment(
                      value: CalendarSystem.bikramSambat,
                      label: Text(l10n.calendarBs),
                    ),
                    ButtonSegment(
                      value: CalendarSystem.gregorian,
                      label: Text(l10n.calendarAd),
                    ),
                  ],
                  selected: CalendarController.instance.system,
                  onChanged: CalendarController.instance.setSystem,
                ),
              ),
            ],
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
        ],
      ),
    );
  }
}

/// The panel at the top of the page.
///
/// Signed out, it is an invitation with a reason attached; signed in, it is
/// the account with a way out. Either way it anchors the page, which a bare
/// ListTile did not.
class _AccountPanel extends StatelessWidget {
  const _AccountPanel({
    required this.busy,
    required this.onSignIn,
    required this.onSignOut,
    required this.onDelete,
  });

  /// Signing in. The account sync that follows can take several seconds, and
  /// a button that still looks pressable gets pressed again.
  final bool busy;

  final Future<void> Function() onSignIn;
  final Future<void> Function() onSignOut;
  final Future<void> Function() onDelete;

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
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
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
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                // Signing out is offered only to someone who actually has
                // an account to sign out of.
                if (user == null)
                  FilledButton.icon(
                    onPressed: busy ? null : onSignIn,
                    icon: busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(anonymous ? Icons.link : Icons.login, size: 18),
                    label: Text(
                      anonymous ? l10n.settingsLinkAccount : l10n.signIn,
                    ),
                  )
                else
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: busy ? null : onSignOut,
                        icon: const Icon(Icons.logout, size: 18),
                        label: Text(l10n.signOut),
                      ),
                      TextButton(
                        onPressed: busy ? null : onDelete,
                        style: TextButton.styleFrom(
                          foregroundColor: scheme.error,
                        ),
                        child: Text(l10n.deleteAccount),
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

/// A small uppercase label over a group, matching the eyebrows on the site.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
      child: Text(
        text.toUpperCase(),
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.tertiary,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.4,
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
  });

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
      leading: Icon(icon, color: theme.colorScheme.primary),
      title: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w600,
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

/// A row whose control is a segmented button underneath the label.
///
/// Underneath rather than beside it: three Nepali or Devanagari segments do
/// not fit next to a title at phone width, and squeezing them there is what
/// made the old page feel cramped.
class _ChoiceRow<T> extends StatelessWidget {
  const _ChoiceRow({
    required this.icon,
    required this.title,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final List<ButtonSegment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 22, color: theme.colorScheme.primary),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<T>(
              style: SegmentedButton.styleFrom(
                minimumSize: const Size(0, 44),
                visualDensity: VisualDensity.compact,
              ),
              showSelectedIcon: false,
              segments: segments,
              selected: {selected},
              onSelectionChanged: (s) => onChanged(s.first),
            ),
          ),
        ],
      ),
    );
  }
}

/// Font size, with a line of real Devanagari at the chosen size.
class _FontRow extends StatelessWidget {
  const _FontRow({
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

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.format_size, size: 22, color: scheme.primary),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.fontSize,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.settingsFontHelp,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              FontControls(fontSize: fontSize, onChanged: onChanged),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.settingsPreview.toUpperCase(),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 8),
                // A line everyone knows by heart, so the size is judged
                // against text they will actually be reading.
                Text(
                  'ॐ जय जगदीश हरे',
                  style: devanagari.bodyLarge?.copyWith(
                    fontSize: fontSize,
                    height: 1.8,
                    color: scheme.onSurface,
                  ),
                ),
                Text(
                  'Om jaya jagadisha hare',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontSize: fontSize * 0.8,
                    height: 1.6,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
