import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../l10n/app_localizations.dart';
import '../models/mandali.dart';
import '../services/bhajan_features.dart';
import '../services/identity_guard.dart';
import '../services/join_requests.dart';
import '../services/usage_tracker.dart';
import '../services/mandali_background.dart';
import '../services/mandali_links.dart';
import '../services/mandali_reminder_service.dart';
import '../services/mandali_service.dart';
import '../services/my_mandalis.dart';

/// Scan a mandali QR, or type the code. Returns the mandali id if this person
/// is in it, and nothing if they are now waiting to be added.
///
/// The camera takes roughly the top half rather than the whole screen, and
/// the code field is always visible under it. Two reasons, both from use:
/// a full-bleed preview gives no clue where to aim, and a phone with a
/// broken or refused camera had no way in at all — the only route into a
/// mandali was a QR this device could not read. Typing the code is now a
/// first-class path, not a fallback buried behind an error.
class MandaliScanScreen extends StatefulWidget {
  const MandaliScanScreen({super.key});

  @override
  State<MandaliScanScreen> createState() => _MandaliScanScreenState();
}

class _MandaliScanScreenState extends State<MandaliScanScreen> {
  final _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final _codeController = TextEditingController();
  bool _handled = false;
  bool _cameraFailed = false;

  @override
  void dispose() {
    _controller.dispose();
    _codeController.dispose();
    super.dispose();
  }

  /// Both ways in end up here, so a typed code and a scanned one behave
  /// identically — including the guard against a second one arriving while
  /// the first is still being handled.
  Future<void> _submit(String code) async {
    if (_handled) return;
    _handled = true;
    // Not awaited. Stopping the camera takes a noticeable moment on some
    // devices, and waiting for it here is dead time between the scan landing
    // and anything appearing on screen. joinFlow shows its own progress.
    unawaited(_controller.stop());
    final navigator = Navigator.of(context);
    final joined = await joinFlow(context, code);
    if (joined != null) {
      navigator.pop(joined.member ? joined.id : null);
      return;
    }
    // Not joined: wrong code, no connection, or a change of mind. Stay here
    // with whatever was typed still in the field, and look again.
    if (!mounted) return;
    _handled = false;
    if (!_cameraFailed) unawaited(_restartCamera());
  }

  Future<void> _restartCamera() async {
    try {
      await _controller.start();
    } catch (e) {
      debugPrint('Camera did not restart: $e');
    }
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
    await _submit(code);
  }

  Future<void> _onTyped() async {
    final l10n = AppLocalizations.of(context)!;
    final code = parseMandaliCode(_codeController.text);
    if (code == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.mandaliNotFound)));
      return;
    }
    FocusScope.of(context).unfocus();
    await _submit(code);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    // Capped as well as proportional: 42% of a tall phone is an enormous
    // viewfinder, and on a short one it still has to leave room for the
    // field below.
    final cameraHeight = (MediaQuery.sizeOf(context).height * 0.42).clamp(
      180.0,
      340.0,
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.mandaliScanTitle)),
      body: Column(
        children: [
          SizedBox(
            height: cameraHeight,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: theme.colorScheme.surfaceContainerHighest),
                if (!_cameraFailed)
                  MobileScanner(
                    controller: _controller,
                    onDetect: _onDetect,
                    // A refused permission or a broken camera is not a dead
                    // end any more: the code field below still works, so say
                    // so plainly instead of showing a black rectangle.
                    errorBuilder: (context, error) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted && !_cameraFailed) {
                          setState(() => _cameraFailed = true);
                        }
                      });
                      return const SizedBox.shrink();
                    },
                  ),
                if (_cameraFailed)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.no_photography_outlined,
                            size: 38,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            l10n.mandaliScanCameraFailed,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  // A window to aim through. Without it there is nothing on
                  // screen saying where the QR is supposed to go.
                  IgnorePointer(
                    child: Center(
                      child: Container(
                        width: cameraHeight * 0.62,
                        height: cameraHeight * 0.62,
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.white70, width: 2.5),
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                if (!_cameraFailed)
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(
                      width: double.infinity,
                      color: Colors.black.withValues(alpha: 0.55),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      child: Text(
                        l10n.mandaliScanHelp,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(child: Divider()),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          l10n.mandaliScanOr,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const Expanded(child: Divider()),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.mandaliJoinCode,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _codeController,
                    autocorrect: false,
                    enableSuggestions: false,
                    textCapitalization: TextCapitalization.characters,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _onTyped(),
                    // The alphabet has no O, I, L, 0 or 1, but someone
                    // reading a code aloud does not know that, so the field
                    // accepts any letter or digit and upper-cases it rather
                    // than silently swallowing keystrokes.
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
                      LengthLimitingTextInputFormatter(
                        MandaliService.legacyCodeLength,
                      ),
                      TextInputFormatter.withFunction(
                        (_, next) => next.copyWith(
                          text: next.text.toUpperCase(),
                        ),
                      ),
                    ],
                    style: theme.textTheme.headlineSmall?.copyWith(
                      letterSpacing: 8,
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                    decoration: InputDecoration(
                      hintText: '----',
                      helperText: l10n.mandaliCodeHelp,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _onTyped,
                    icon: const Icon(Icons.login),
                    label: Text(l10n.mandaliJoinAction),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ],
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

/// Asks for a name and sends a request to join.
///
/// `member` is true when this person turned out to be in the mandali already
/// and it can simply be opened. Otherwise they are waiting for a
/// representative, and have been told so. Null if nothing was sent, in which
/// case they have been told why.
///
/// It leaves the navigator alone. It used to pop the screen that called it,
/// which is right for the scanner and fatal for a link: a link is handled by
/// the root of the app, so tapping one popped the whole app off and left a
/// blank screen, whether or not the join had worked.
///
/// Shared by the scanner and by a link opened from outside the app, so both
/// routes behave identically.
///
/// Every step that touches the network now sits behind a visible spinner,
/// and the notification permission is asked for after it, because only now is
/// there something to be told: that they have been added.
Future<({String id, bool member})?> joinFlow(
  BuildContext context,
  String code,
) async {
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);
  void say(String message) =>
      messenger.showSnackBar(SnackBar(content: Text(message)));

  var dismiss = _showBlocking(context, l10n.mandaliChecking);
  final Mandali? mandali;
  try {
    // Reading a mandali needs an identity, and a phone that was offline when
    // the app first opened does not have one yet. Without this the read was
    // refused and a perfectly good code was reported as not existing.
    await MandaliService.instance.ensureSignedIn().timeout(
      const Duration(seconds: 25),
    );
    final found = await MandaliService.instance.fetchTracked(code);
    if (found.mandali == null) {
      dismiss();
      // "No such code" only when the server said so.
      say(found.fromCache ? l10n.signInOffline : l10n.mandaliNotFound);
      return null;
    }
    mandali = found.mandali;
    // In it already, from another phone or before this app was reinstalled,
    // or has asked already: neither should have to ask again.
    final standing = await MandaliService.instance.standing(code);
    if (standing == MandaliStanding.member) {
      await MyMandalis.instance.add(code);
      await JoinRequests.instance.remove(code);
      dismiss();
      unawaited(_afterwards());
      return (id: code, member: true);
    }
    dismiss();
    if (standing == MandaliStanding.waiting) {
      await JoinRequests.instance.put(
        PendingJoin(id: code, name: mandali!.name),
      );
      if (!context.mounted) return null;
      await _showWaiting(context, l10n.mandaliAskSentBody(mandali.name));
      return (id: code, member: false);
    }
  } on SessionLostException {
    dismiss();
    say(l10n.sessionLost);
    return null;
  } catch (e) {
    dismiss();
    debugPrint('Mandali lookup failed: $e');
    say(l10n.signInOffline);
    return null;
  }
  if (mandali == null || !context.mounted) return null;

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
      title: Text(mandali!.name),
      content: TextField(
        controller: controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done,
        maxLength: MandaliService.maxNameLength,
        onSubmitted: (v) => Navigator.of(ctx).pop(v),
        decoration: InputDecoration(
          counterText: '',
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
          child: Text(l10n.mandaliAskJoin),
        ),
      ],
    ),
  );

  if (name == null) return null;
  if (name.trim().isEmpty) {
    say(l10n.mandaliNeedName);
    return null;
  }
  if (!context.mounted) return null;

  dismiss = _showBlocking(context, l10n.mandaliJoining);
  final bool sent;
  try {
    sent = await MandaliService.instance.requestToJoin(id: code, name: name);
    await JoinRequests.instance.put(PendingJoin(id: code, name: mandali.name));
    UsageTracker.track(BhajanFeatures.mandaliJoin);
  } catch (e) {
    dismiss();
    debugPrint('Mandali request failed: $e');
    say(
      e is SessionLostException ? l10n.sessionLost : l10n.mandaliJoinFailed,
    );
    return null;
  }
  dismiss();
  if (!context.mounted) return null;
  await _showWaiting(
    context,
    sent ? l10n.mandaliAskSentBody(mandali.name) : l10n.mandaliAskQueued,
    sent: sent,
  );
  unawaited(_afterwards());
  return (id: code, member: false);
}

/// Guarded, and never waited for: a failure here costs a notice, not the
/// request.
Future<void> _afterwards() async {
  try {
    await MandaliReminderService.instance.requestPermission();
    // The periodic check is how they hear of it if no push arrives.
    await MandaliBackground.instance.start();
    await MandaliReminderService.instance.sync();
  } catch (e) {
    debugPrint('After asking to join: $e');
  }
}

/// A dialog rather than a snackbar: somebody expecting to be let straight in
/// has to understand that they are not, and what happens next.
Future<void> _showWaiting(
  BuildContext context,
  String message, {
  bool sent = true,
}) {
  final l10n = AppLocalizations.of(context)!;
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: Icon(sent ? Icons.how_to_reg : Icons.cloud_off, size: 36),
      title: Text(sent ? l10n.mandaliAskSentTitle : l10n.mandaliAskSavedTitle),
      content: Text(message),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(l10n.mandaliOk),
        ),
      ],
    ),
  );
}
