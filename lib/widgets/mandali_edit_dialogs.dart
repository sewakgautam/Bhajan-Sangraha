import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/mandali.dart';
import '../services/mandali_service.dart';

/// Asks for a mandali's name and how its kirtan is arranged. Null if nothing
/// was changed.
Future<({String name, MandaliMode mode})?> askMandaliDetails(
  BuildContext context,
  Mandali mandali,
) => showDialog(
  context: context,
  builder: (_) => _MandaliDialog(mandali: mandali),
);

/// Asks for a member's name and what their house is called. Null if nothing
/// was changed.
Future<({String name, String houseLabel})?> askMemberDetails(
  BuildContext context,
  MandaliMember member,
) => showDialog(
  context: context,
  builder: (_) => _MemberDialog(member: member),
);

class _MandaliDialog extends StatefulWidget {
  const _MandaliDialog({required this.mandali});
  final Mandali mandali;

  @override
  State<_MandaliDialog> createState() => _MandaliDialogState();
}

class _MandaliDialogState extends State<_MandaliDialog> {
  late final _name = TextEditingController(text: widget.mandali.name);
  late MandaliMode _mode = widget.mandali.mode;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final same = name == widget.mandali.name && _mode == widget.mandali.mode;
    Navigator.of(context).pop(same ? null : (name: name, mode: _mode));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.mandaliEdit),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _NameField(controller: _name, label: l10n.mandaliName),
          const SizedBox(height: 16),
          Text(l10n.mandaliModeQuestion),
          RadioGroup<MandaliMode>(
            groupValue: _mode,
            onChanged: (v) => setState(() => _mode = v ?? _mode),
            child: Column(
              children: [
                RadioListTile(
                  contentPadding: EdgeInsets.zero,
                  value: MandaliMode.line,
                  title: Text(l10n.mandaliModeLine),
                  subtitle: Text(l10n.mandaliModeLineHelp),
                ),
                RadioListTile(
                  contentPadding: EdgeInsets.zero,
                  value: MandaliMode.random,
                  title: Text(l10n.mandaliModeRandom),
                  subtitle: Text(l10n.mandaliModeRandomHelp),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: _actions(context, _name, _save),
    );
  }
}

class _MemberDialog extends StatefulWidget {
  const _MemberDialog({required this.member});
  final MandaliMember member;

  @override
  State<_MemberDialog> createState() => _MemberDialogState();
}

class _MemberDialogState extends State<_MemberDialog> {
  late final _name = TextEditingController(text: widget.member.name);
  late final _house = TextEditingController(
    text: widget.member.houseLabel ?? '',
  );

  @override
  void dispose() {
    _name.dispose();
    _house.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final house = _house.text.trim();
    if (name.isEmpty) return;
    final same =
        name == widget.member.name && house == (widget.member.houseLabel ?? '');
    Navigator.of(context).pop(same ? null : (name: name, houseLabel: house));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.mandaliEditMember),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _NameField(controller: _name, label: l10n.mandaliMemberName),
          const SizedBox(height: 16),
          // What is shown when this is empty, following the name as typed.
          ListenableBuilder(
            listenable: _name,
            builder: (context, _) => _NameField(
              controller: _house,
              label: l10n.mandaliHousePlace,
              hint: MandaliMember.placeOf(_name.text.trim()),
            ),
          ),
        ],
      ),
      actions: _actions(context, _name, _save),
    );
  }
}

class _NameField extends StatelessWidget {
  const _NameField({required this.controller, required this.label, this.hint});

  final TextEditingController controller;
  final String label;
  final String? hint;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    maxLength: MandaliService.maxNameLength,
    textCapitalization: TextCapitalization.words,
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      counterText: '',
      floatingLabelBehavior: FloatingLabelBehavior.always,
      border: const OutlineInputBorder(),
    ),
  );
}

List<Widget> _actions(
  BuildContext context,
  TextEditingController name,
  VoidCallback save,
) {
  final l10n = AppLocalizations.of(context)!;
  return [
    TextButton(
      onPressed: () => Navigator.of(context).pop(),
      child: Text(l10n.mandaliCancel),
    ),
    ListenableBuilder(
      listenable: name,
      builder: (context, _) => FilledButton(
        onPressed: name.text.trim().isEmpty ? null : save,
        child: Text(l10n.mandaliSave),
      ),
    ),
  ];
}
