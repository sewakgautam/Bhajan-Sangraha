import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../main.dart';
import '../services/sync_service.dart';
import '../theme/app_theme.dart';
import '../utils/app_dates.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  int _done = 0;
  int? _total;

  Future<void> _sync() async {
    setState(() {
      _failed = false;
      _done = 0;
    });
    try {
      await SyncService.instance.firstRunSync(
        onProgress: (done, total) {
          if (!mounted) return;
          setState(() {
            _done = done;
            _total = total;
          });
        },
      );
      if (!mounted) return;
      Navigator.of(
        context,
      ).pushReplacement(MaterialPageRoute(builder: (_) => const RootShell()));
    } catch (e) {
      debugPrint('First-run sync failed: $e');
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final devanagariTextTheme = AppTheme.devanagariTextTheme(
      Theme.of(context).textTheme,
    );
    final colorScheme = Theme.of(context).colorScheme;
    final locale = Localizations.localeOf(context);

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: Image.asset(
                'assets/branding/logo.webp',
                width: 140,
                height: 140,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'भजन संग्रह',
              style: devanagariTextTheme.headlineMedium?.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 32),
            if (_failed)
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(AppLocalizations.of(context)!.syncFailedMessage),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _sync,
                    child: Text(AppLocalizations.of(context)!.retry),
                  ),
                ],
              )
            else ...[
              // A determinate bar once the count is known. Downloading 423
              // bhajans behind an indeterminate spinner gives no idea
              // whether to keep waiting.
              if (_total != null && _total! > 0)
                SizedBox(
                  width: 180,
                  child: Column(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: (_done / _total!).clamp(0.0, 1.0),
                          minHeight: 6,
                          color: colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        // Through AppDates so the digits match the script
                        // the rest of the app is drawn in.
                        AppLocalizations.of(context)!.syncProgress(
                          AppDates.number(_done, locale),
                          AppDates.number(_total!, locale),
                        ),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                )
              else
                CircularProgressIndicator(color: colorScheme.primary),
            ],
          ],
        ),
      ),
    );
  }
}
