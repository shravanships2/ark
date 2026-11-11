import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ui/arka_ui.dart';
import '../people/people_repository.dart';
import 'settings_models.dart';
import 'settings_repository.dart';
import 'settings_sheets.dart';

/// Company details for receipts (`settings.company`): the name, address, phone, email and GSTIN every receipt
/// prints. Nothing is filled in by Arka: a field left empty stays off the receipt. Saved with settings_update.
class CompanyScreen extends ConsumerStatefulWidget {
  const CompanyScreen({super.key, this.base = '/settings'});

  final String base;

  @override
  ConsumerState<CompanyScreen> createState() => _CompanyScreenState();
}

class _CompanyScreenState extends ConsumerState<CompanyScreen> {
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _gstin = TextEditingController();
  bool _ready = false;
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    for (final c in [_name, _address, _phone, _email, _gstin]) {
      c.dispose();
    }
    super.dispose();
  }

  void _fill(CompanyDetails c) {
    if (_ready) return;
    _ready = true;
    _name.text = c.name;
    _address.text = c.address;
    _phone.text = c.phone;
    _email.text = c.email;
    _gstin.text = c.gstin;
  }

  CompanyDetails get _typed => CompanyDetails(name: _name.text, address: _address.text, phone: _phone.text, email: _email.text, gstin: _gstin.text);

  bool _changed(CompanyDetails saved) {
    final a = _typed.toJson();
    final b = saved.toJson();
    return a.keys.any((k) => a[k] != b[k]);
  }

  Future<void> _save() async {
    final typed = _typed;
    final problem = companyProblem(typed);
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await saveSetting(ref, container, 'company', typed.toJson());
      _gstin.text = typed.toJson()['gstin'] as String;
      messenger.showSnackBar(const SnackBar(content: Text('Company details saved. The next receipt prints them.')));
    } catch (e) {
      if (mounted) setState(() => _problem = SettingsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = (ref.watch(myRightsProvider).valueOrNull ?? const <String>{}).contains('settings.edit');
    final async = ref.watch(companyProvider);
    final saved = async.valueOrNull;
    final wide = ArkaFrame.isWide(context);

    if (saved == null) {
      final body = async.hasError
          ? ArkaNote(icon: ArkaIcons.offline, kind: ArkaNoteKind.gold, text: SettingsRepository.explain(async.error!), margin: wide ? EdgeInsets.zero : const EdgeInsets.fromLTRB(16, 12, 16, 0))
          : const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator(color: ArkaColors.tint)));
      return wide
          ? ArkaWinPage(children: [ArkaCrumb(first: 'Roles and Settings', firstPath: widget.base, name: 'Company details'), body])
          : ArkaPage(navBar: const ArkaNavBar(title: 'Company details', back: 'Settings'), children: [body]);
    }
    _fill(saved);
    final onSave = canEdit && !_busy && _changed(saved) ? _save : null;

    Widget field(String label, TextEditingController c, String hint, {TextInputType? keyboard, TextCapitalization caps = TextCapitalization.words}) => ArkaField(
          label: label,
          child: canEdit
              ? ArkaFieldText(controller: c, hint: hint, keyboardType: keyboard, textCapitalization: caps, onChanged: (_) => setState(() => _problem = null))
              : Text(c.text.isEmpty ? 'Not given' : c.text, style: c.text.isEmpty ? ArkaType.fieldPlaceholder : ArkaType.fieldValue),
        );
    final form = ArkaForm(
      margin: wide ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16),
      children: [
        field('Name on the receipt', _name, 'ST Green Energy'),
        field('Phone', _phone, 'The office number', keyboard: TextInputType.phone, caps: TextCapitalization.none),
        field('Email', _email, 'For receipts and replies', keyboard: TextInputType.emailAddress, caps: TextCapitalization.none),
        field('GSTIN', _gstin, '15 letters and digits', caps: TextCapitalization.characters),
      ],
    );
    final address = canEdit
        ? ArkaTextArea(
            hint: 'The address as it goes on a receipt',
            controller: _address,
            lines: 3,
            margin: wide ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16),
            onChanged: (_) => setState(() => _problem = null),
          )
        : ArkaCard(
            margin: wide ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16),
            child: Text(_address.text.isEmpty ? 'Not given' : _address.text, style: _address.text.isEmpty ? ArkaType.fieldPlaceholder : ArkaType.textArea),
          );
    const note = 'Every receipt prints these. Leave a field empty rather than guess: a receipt shows only what is here.';
    final typed = _typed;
    final receipt = <String>[
      if (typed.address.trim().isNotEmpty) typed.address.trim(),
      [if (typed.phone.trim().isNotEmpty) typed.phone.trim(), if (typed.email.trim().isNotEmpty) typed.email.trim()].join(' · '),
      if (typed.gstin.trim().isNotEmpty) 'GSTIN ${typed.gstin.trim().toUpperCase()}',
    ]..removeWhere((l) => l.isEmpty);

    if (wide) {
      return ArkaWinPage(children: [
        ArkaCrumb(first: 'Roles and Settings', firstPath: widget.base, name: 'Company details'),
        ArkaTop(title: 'Company details', sub: 'For receipts', actions: [if (canEdit) ArkaButton(_busy ? 'Saving' : 'Save', small: true, onPressed: onSave)]),
        const ArkaNote(icon: ArkaIcons.info, text: note, margin: EdgeInsets.zero),
        if (_problem != null) ArkaNote(icon: ArkaIcons.warning, kind: ArkaNoteKind.red, text: _problem!, margin: EdgeInsets.zero),
        ArkaWinColumns(flex: const [3, 2], children: [
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            form,
            const SizedBox(height: 16),
            Padding(padding: const EdgeInsets.only(left: 4, bottom: 6), child: Text('ADDRESS', style: ArkaType.label)),
            address,
          ]),
          ArkaWinCard(title: 'On a receipt', children: [
            Text(typed.name.trim().isEmpty ? 'The company name' : typed.name.trim(), style: ArkaType.rowName),
            for (final l in receipt) Text(l, style: ArkaType.small),
            if (receipt.isEmpty) Text('Only the name so far.', style: ArkaType.tiny),
          ]),
        ]),
      ]);
    }

    return ArkaPage(
      navBar: ArkaNavBar(title: 'Company details', back: 'Settings', actions: [if (canEdit) NavSaveWord(onTap: onSave)]),
      children: [
        const ArkaNote(icon: ArkaIcons.info, text: note),
        const ArkaLabel('Company'),
        form,
        const ArkaLabel('Address'),
        address,
        if (_problem != null) SheetProblem(_problem!),
        const ArkaLabel('On a receipt'),
        ArkaCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(typed.name.trim().isEmpty ? 'The company name' : typed.name.trim(), style: ArkaType.titleBold),
            for (final l in receipt) Padding(padding: const EdgeInsets.only(top: 2), child: Text(l, style: ArkaType.sub)),
            if (receipt.isEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text('Only the name so far.', style: ArkaType.sub)),
          ]),
        ),
      ],
    );
  }
}
