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
import '../widgets/big_choice.dart';

/// Scan a mandali QR, or type the code. Returns the mandali id if this person
/// is in it, and nothing if they are now waiting to be added.
///
/// Two ways in, one on screen at a time, chosen with two big buttons at the
/// top. Both used to share the screen, which left the camera small and the
/// code field under the keyboard. A phone whose camera is broken or refused
/// is taken to the code by itself: that must never be a dead end.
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
  bool _typing = false;

  void _show({required bool typing}) {
    if (typing == _typing) return;
    setState(() => _typing = typing);
    if (typing) {
      unawaited(_controller.stop());
    } else {
      FocusScope.of(context).unfocus();
      if (!_cameraFailed) unawaited(_restartCamera());
    }
  }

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
    if (!_cameraFailed && !_typing) unawaited(_restartCamera());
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
    return Scaffold(
      appBar: AppBar(title: Text(l10n.mandaliJoinTitle)),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              child: ChoiceButtons<bool>(
                choices: [
                  Choice(
                    false,
                    l10n.mandaliScanChoice,
                    icon: Icons.qr_code_scanner_rounded,
                  ),
                  Choice(
                    true,
                    l10n.mandaliCodeChoice,
                    icon: Icons.dialpad_rounded,
                  ),
                ],
                selected: _typing,
                onChanged: (typing) => _show(typing: typing),
              ),
            ),
            Expanded(
              // Both stay built: taking the scanner off the tree and putting
              // it back would open the camera from scratch every time.
              child: IndexedStack(
                index: _typing ? 1 : 0,
                sizing: StackFit.expand,
                children: [_camera(l10n, theme), _code(l10n, theme)],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _camera(AppLocalizations l10n, ThemeData theme) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Colors.black87),
          if (!_cameraFailed)
            MobileScanner(
              controller: _controller,
              onDetect: _onDetect,
              errorBuilder: (context, error) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted && !_cameraFailed) {
                    setState(() {
                      _cameraFailed = true;
                      _typing = true;
                    });
                  }
                });
                return const SizedBox.shrink();
              },
            ),
          if (_cameraFailed)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  l10n.mandaliScanCameraFailed,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                  ),
                ),
              ),
            )
          else ...[
            // A window to aim through. Without it there is nothing on screen
            // saying where the QR is supposed to go.
            IgnorePointer(
              child: Center(
                child: FractionallySizedBox(
                  widthFactor: 0.68,
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.white, width: 4),
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                width: double.infinity,
                color: Colors.black.withValues(alpha: 0.6),
                padding: const EdgeInsets.all(16),
                child: Text(
                  l10n.mandaliScanHelp,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    height: 1.4,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );

  Widget _code(AppLocalizations l10n, ThemeData theme) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
    children: [
      if (_cameraFailed) ...[
        Text(
          l10n.mandaliScanCameraFailed,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 20),
      ],
      Text(
        l10n.mandaliJoinCode,
        textAlign: TextAlign.center,
        style: theme.textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        l10n.mandaliCodeHelp,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyLarge?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: 22),
      _CodeBoxes(controller: _codeController, onDone: _onTyped),
      const SizedBox(height: 24),
      BigButton(
        onPressed: _onTyped,
        icon: Icons.arrow_forward_rounded,
        label: l10n.mandaliJoinAction,
      ),
    ],
  );
}

/// The code, one letter to a box, so it is plain how many there are and which
/// is still missing. A single text field lies over the boxes and does the
/// typing, which keeps pasting and the keyboard's delete key working.
class _CodeBoxes extends StatelessWidget {
  const _CodeBoxes({required this.controller, required this.onDone});

  final TextEditingController controller;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      height: 76,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ExcludeSemantics(
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) {
                final text = controller.text;
                // Mandalis made long ago have a code of eight.
                final boxes = text.length > MandaliService.codeLength
                    ? MandaliService.legacyCodeLength
                    : MandaliService.codeLength;
                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < boxes; i++)
                      Flexible(
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 66),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              width: i == text.length ? 3 : 1.5,
                              color: i <= text.length
                                  ? scheme.primary
                                  : scheme.outlineVariant,
                            ),
                          ),
                          child: FittedBox(
                            child: Text(
                              i < text.length ? text[i] : ' ',
                              style: theme.textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          TextField(
            controller: controller,
            autocorrect: false,
            enableSuggestions: false,
            showCursor: false,
            expands: true,
            maxLines: null,
            keyboardType: TextInputType.visiblePassword,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => onDone(),
            // The alphabet has no O, I, L, 0 or 1, but someone reading a code
            // aloud does not know that, so the field accepts any letter or
            // digit and upper-cases it rather than silently swallowing
            // keystrokes.
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
              LengthLimitingTextInputFormatter(MandaliService.legacyCodeLength),
              TextInputFormatter.withFunction(
                (_, next) => next.copyWith(text: next.text.toUpperCase()),
              ),
            ],
            style: const TextStyle(color: Colors.transparent),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: l10n.mandaliJoinCode,
              hintStyle: const TextStyle(color: Colors.transparent),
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
      icon: const Icon(Icons.groups_rounded, size: 44),
      title: Text(mandali!.name, textAlign: TextAlign.center),
      scrollable: true,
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
        BigButton(
          onPressed: () => Navigator.of(ctx).pop(controller.text),
          label: l10n.mandaliAskJoin,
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
    say(e is SessionLostException ? l10n.sessionLost : l10n.mandaliJoinFailed);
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
      icon: Icon(sent ? Icons.how_to_reg : Icons.cloud_off, size: 56),
      title: Text(sent ? l10n.mandaliAskSentTitle : l10n.mandaliAskSavedTitle),
      content: Text(message),
      actions: [
        BigButton(
          onPressed: () => Navigator.of(ctx).pop(),
          label: l10n.mandaliOk,
        ),
      ],
    ),
  );
}
