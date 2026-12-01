import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../l10n/app_localizations.dart';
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
    await _controller.stop();
    if (!mounted) return;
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

/// Asks for a name, joins, and pops the mandali id back to the caller.
///
/// Shared by the scanner and by a link opened from outside the app, so both
/// routes behave identically.
Future<void> joinFlow(BuildContext context, String code) async {
  final l10n = AppLocalizations.of(context)!;
  final navigator = Navigator.of(context);
  final messenger = ScaffoldMessenger.of(context);

  final mandali = await MandaliService.instance.fetch(code);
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

  await MandaliService.instance.join(id: code, name: name);
  await MyMandalis.instance.add(code);
  // Asked here rather than at app start: the prompt makes sense once there
  // is actually a kirtan to be reminded about.
  await MandaliReminderService.instance.requestPermission();
  await MandaliReminderService.instance.sync();
  navigator.pop(code);
}
