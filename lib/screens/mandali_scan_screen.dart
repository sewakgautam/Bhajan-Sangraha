import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../l10n/app_localizations.dart';
import '../services/bhajan_features.dart';
import '../services/usage_tracker.dart';
import '../services/mandali_links.dart';
import '../services/mandali_reminder_service.dart';
import '../services/mandali_service.dart';
import '../services/my_mandalis.dart';

/// Scan a mandali QR, then ask for a name. Returns the mandali id.
class MandaliScanScreen extends StatefulWidget {
  const MandaliScanScreen({super.key});

  @override
  State<MandaliScanScreen> createState() => _MandaliScanScreenState();
}

class _MandaliScanScreenState extends State<MandaliScanScreen> {
  final _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _handled = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handled) return;
    final raw = capture.barcodes
        .map((b) => b.rawValue)
        .firstWhere(
          (v) => v != null && parseMandaliCode(v) != null,
          orElse: () => null,
        );
    final code = raw == null ? null : parseMandaliCode(raw);
    if (code == null) return;

    // Guard before any await: detections keep arriving while we navigate.
    _handled = true;
    // Not awaited. Stopping the camera takes a noticeable moment on some
    // devices, and waiting for it here is dead time between the scan landing
    // and anything appearing on screen. joinFlow shows its own progress.
    unawaited(_controller.stop());
    await joinFlow(context, code);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.mandaliScanTitle)),
      body: Stack(
        children: [
          MobileScanner(controller: _controller, onDetect: _onDetect),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              color: Colors.black.withValues(alpha: 0.6),
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 34),
              child: Text(
                l10n.mandaliScanHelp,
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A modal spinner over the current route, with a label.
///
/// Returned function closes it. Barrier-dismiss is off: the work underneath
/// cannot be cancelled, so letting someone tap it away would only hide that
/// it is still running.
VoidCallback _showBlocking(BuildContext context, String label) {
  final navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (_) => PopScope(
      canPop: false,
      child: Center(
        child: Card(
          margin: const EdgeInsets.symmetric(horizontal: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.4),
                ),
                const SizedBox(width: 18),
                Flexible(child: Text(label)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  var closed = false;
  return () {
    if (closed) return;
    closed = true;
    if (navigator.canPop()) navigator.pop();
  };
}

/// Asks for a name, joins, and pops the mandali id back to the caller.
///
/// Shared by the scanner and by a link opened from outside the app, so both
/// routes behave identically.
///
/// Every step that touches the network now sits behind a visible spinner,
/// and the two slow jobs that used to run before the screen closed — the
/// notification permission prompt and the reminder resync — happen after it
/// instead. Joining a mandali took several seconds of frozen UI because
/// `sync()` re-reads every mandali and its sessions, cancels all pending
/// alarms and reschedules four per session. None of that has to finish
/// before the person sees the group they just joined.
Future<void> joinFlow(BuildContext context, String code) async {
  final l10n = AppLocalizations.of(context)!;
  final navigator = Navigator.of(context);
  final messenger = ScaffoldMessenger.of(context);

  var dismiss = _showBlocking(context, l10n.mandaliChecking);
  final mandali = await MandaliService.instance.fetch(code);
  dismiss();
  if (!context.mounted) return;
  if (mandali == null) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.mandaliNotFound)));
    navigator.pop();
    return;
  }

  // Prefilled with the Google name when there is one, and selected, so a
  // single tap replaces it with the village name.
  final suggested = MandaliService.instance.suggestedName ?? '';
  final controller = TextEditingController(text: suggested);
  controller.selection = TextSelection(
    baseOffset: 0,
    extentOffset: suggested.length,
  );
  final name = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(mandali.name),
      content: TextField(
        controller: controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done,
        onSubmitted: (v) => Navigator.of(ctx).pop(v),
        decoration: InputDecoration(
          labelText: l10n.mandaliYourName,
          helperText: l10n.mandaliNameHint,
          helperMaxLines: 2,
          border: const OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(l10n.mandaliCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(controller.text),
          child: Text(l10n.mandaliJoin),
        ),
      ],
    ),
  );

  if (name == null || name.trim().isEmpty) {
    navigator.pop();
    return;
  }
  if (!context.mounted) return;

  dismiss = _showBlocking(context, l10n.mandaliJoining);
  try {
    await MandaliService.instance.join(id: code, name: name);
    await MyMandalis.instance.add(code);
    UsageTracker.track(BhajanFeatures.mandaliJoin);
  } catch (e) {
    dismiss();
    if (!context.mounted) return;
    messenger.showSnackBar(SnackBar(content: Text(l10n.mandaliJoinFailed)));
    navigator.pop();
    return;
  }
  dismiss();
  if (!context.mounted) return;

  // Close first. The reminder work below takes seconds and needs no screen.
  navigator.pop(code);

  // Deliberately not awaited, and guarded: this device is already a member
  // and the cache is already written, so a failure here costs a reminder,
  // not the join. The permission prompt is asked now rather than at app
  // start because only now is there a kirtan to be reminded about.
  unawaited(() async {
    try {
      await MandaliReminderService.instance.requestPermission();
      await MandaliReminderService.instance.sync();
    } catch (_) {
      // Reminders will be rebuilt by the periodic background refresh.
    }
  }());
}
