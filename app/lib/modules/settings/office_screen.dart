import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/contact.dart';
import '../../core/location.dart';
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_place.dart';
import '../attendance/attendance_repository.dart';
import '../people/people_repository.dart';
import 'settings_models.dart';
import 'settings_repository.dart';
import 'settings_sheets.dart';

/// The office pin (note 7): where the office is, how far around it still counts as the office, and the name a
/// check-in there reads ("Office, Sanjay Place"). "Set to where I am now" takes the phone's place (the PC's
/// works too, roughly); a pin can also be pasted from Maps. Saved with office_set (`settings.edit`). [found] is
/// a place already found, to start from (a screenshot).
class OfficeScreen extends ConsumerStatefulWidget {
  const OfficeScreen({super.key, this.base = '/settings', this.found});

  final String base;
  final ({double lat, double lng, double accuracy})? found;

  @override
  ConsumerState<OfficeScreen> createState() => _OfficeScreenState();
}

class _OfficeScreenState extends ConsumerState<OfficeScreen> {
  final _name = TextEditingController();
  late double? _lat = widget.found?.lat;
  late double? _lng = widget.found?.lng;
  late double? _accuracy = widget.found?.accuracy;
  int? _radius;
  bool _ready = false;
  bool _finding = false;
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _fill(OfficePin pin) {
    if (_ready) return;
    _ready = true;
    _name.text = pin.name;
  }

  Future<void> _here() async {
    setState(() {
      _finding = true;
      _problem = null;
    });
    try {
      final p = await currentPosition();
      if (!mounted) return;
      setState(() {
        _lat = p.latitude;
        _lng = p.longitude;
        _accuracy = p.accuracy;
      });
    } catch (e) {
      if (mounted) setState(() => _problem = SettingsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _finding = false);
    }
  }

  Future<void> _typePin() async {
    final typed = await showArkaSheet<({double lat, double lng})>(context, builder: (_) => const _PinSheet());
    if (typed == null || !mounted) return;
    setState(() {
      _lat = typed.lat;
      _lng = typed.lng;
      _accuracy = null;
      _problem = null;
    });
  }

  Future<void> _maps(double lat, double lng) async {
    final messenger = ScaffoldMessenger.of(context);
    final opened = await openMaps(lat: lat, lng: lng);
    if (!opened) {
      final words = OfficePin(lat: lat, lng: lng).pinWords;
      await Clipboard.setData(ClipboardData(text: words));
      messenger.showSnackBar(SnackBar(content: Text('Maps did not open here. The pin $words is copied.')));
    }
  }

  Future<void> _save(OfficePin pin) async {
    final lat = _lat ?? pin.lat;
    final lng = _lng ?? pin.lng;
    final name = _name.text.trim();
    if (lat == null || lng == null) {
      setState(() => _problem = 'Set the pin first: stand at the office door and tap Set to where I am now.');
      return;
    }
    if (name.isEmpty) {
      setState(() => _problem = 'Give the office a name, such as Office, Sanjay Place.');
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await ref.read(settingsRepositoryProvider).setOffice(lat: lat, lng: lng, radiusM: _radius ?? pin.radiusM, name: name);
      refreshSettings(container);
      messenger.showSnackBar(const SnackBar(content: Text('Office pin saved. Every check-in follows it from now on.')));
    } catch (e) {
      if (mounted) setState(() => _problem = SettingsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = (ref.watch(myRightsProvider).valueOrNull ?? const <String>{}).contains('settings.edit');
    final rulesAsync = ref.watch(rulesProvider);
    final rules = rulesAsync.valueOrNull;
    final wide = ArkaFrame.isWide(context);

    if (rules == null) {
      final body = rulesAsync.hasError
          ? ArkaNote(icon: ArkaIcons.offline, kind: ArkaNoteKind.gold, text: SettingsRepository.explain(rulesAsync.error!), margin: wide ? EdgeInsets.zero : const EdgeInsets.fromLTRB(16, 12, 16, 0))
          : const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator(color: ArkaColors.tint)));
      return wide
          ? ArkaWinPage(children: [ArkaCrumb(first: 'Roles and Settings', firstPath: widget.base, name: 'Office pin'), body])
          : ArkaPage(navBar: const ArkaNavBar(title: 'Office pin', back: 'Settings'), children: [body]);
    }

    final pin = rules.office;
    _fill(pin);
    final newPin = _lat != null && _lng != null && (_lat != pin.lat || _lng != pin.lng);
    final radius = _radius ?? pin.radiusM;
    final name = _name.text.trim();
    final shown = OfficePin(lat: _lat ?? pin.lat, lng: _lng ?? pin.lng, radiusM: radius, name: name.isEmpty ? pin.name : name);
    final changed = newPin || radius != pin.radiusM || (name.isNotEmpty && name != pin.name);
    final onSave = canEdit && changed && !_busy ? () => _save(pin) : null;
    final moved = newPin && pin.isSet ? distanceMeters(pin.lat!, pin.lng!, _lat!, _lng!).round() : null;
    final rough = newPin && (_accuracy ?? 0) > 50;

    final String pinLine;
    if (newPin) {
      pinLine = [
        _accuracy == null ? 'Typed in' : 'Found within ${_accuracy!.round()} m',
        if (moved != null) '$moved m from the saved pin',
        'Save to use it',
      ].join(' · ');
    } else if (pin.isSet) {
      pinLine = 'The saved pin';
    } else {
      pinLine = 'Until it is set, nobody counts as away';
    }

    final pinCell = (
      leading: ArkaTile(icon: ArkaIcons.place, color: newPin ? ArkaTileColor.orange : (shown.isSet ? ArkaTileColor.green : ArkaTileColor.softGray)),
      title: shown.isSet ? shown.pinWords : 'Not set yet',
      maps: shown.isSet ? ArkaButton('Maps', kind: ArkaButtonKind.tint, small: true, onPressed: () => _maps(shown.lat!, shown.lng!)) : null,
    );
    final hereLabel = _finding ? 'Finding the place' : 'Set to where I am now';
    final roughNote = ArkaNote(
      icon: ArkaIcons.warning,
      kind: ArkaNoteKind.gold,
      text: 'Found only within ${(_accuracy ?? 0).round()} m. Stand at the office door, under the open sky, and try again for a sharper pin.',
      margin: wide ? const EdgeInsets.only(top: 12) : const EdgeInsets.fromLTRB(16, 12, 16, 0),
    );
    const howTo = 'Stand at the office door and tap Set to where I am now. On a PC, copy the pin from Maps and paste it.';
    final radiusChips = ArkaChips(
      padding: wide ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16),
      children: [
        for (final r in {...officeRadii, pin.radiusM}.toList()..sort())
          ArkaChip('$r m', state: r == radius ? ArkaChipState.on : ArkaChipState.plain, onTap: canEdit ? () => setState(() => _radius = r) : null),
      ],
    );
    final nameForm = ArkaForm(
      margin: wide ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16),
      children: [
        ArkaField(
          label: 'At the office a check-in reads',
          child: canEdit
              ? ArkaFieldText(controller: _name, hint: 'Office, Sanjay Place', textCapitalization: TextCapitalization.words, onChanged: (_) => setState(() {}))
              : Text(_name.text, style: ArkaType.fieldValue),
        ),
      ],
    );
    final away = PlaceHere(pin: shown, meters: 2400, area: 'Sikandra').words;
    final reads = <(IconData, ArkaTileColor, String, String)>[
      (ArkaIcons.place, ArkaTileColor.soft, shown.name, 'Within $radius m of the pin'),
      (ArkaIcons.place, ArkaTileColor.softGold, away, 'Further: the area comes from the phone, and the check-in waits for approval'),
    ];

    if (wide) {
      return ArkaWinPage(children: [
        ArkaCrumb(first: 'Roles and Settings', firstPath: widget.base, name: 'Office pin'),
        ArkaTop(
          title: 'Office pin',
          sub: 'Where the office is, how far around it counts as the office, and the name a check-in reads',
          actions: [if (canEdit) ArkaButton(_busy ? 'Saving' : 'Save', small: true, onPressed: onSave)],
        ),
        if (!canEdit) const ArkaNote(icon: ArkaIcons.lock, text: 'Only someone with Settings changes the office pin.', margin: EdgeInsets.zero),
        if (_problem != null) ArkaNote(icon: ArkaIcons.warning, kind: ArkaNoteKind.red, text: _problem!, margin: EdgeInsets.zero),
        ArkaWinColumns(flex: const [3, 2], children: [
          ArkaWinCard(title: 'The pin', children: [
            ArkaRows(children: [ArkaRow(leading: pinCell.leading, title: pinCell.title, subtitle: pinLine, trailing: pinCell.maps)]),
            // read only (View everything, or no Settings right): no button that changes anything
            if (canEdit) ...[
              const SizedBox(height: 12),
              Wrap(spacing: 10, runSpacing: 10, children: [
                ArkaButton(hereLabel, icon: ArkaIcons.place, kind: ArkaButtonKind.tint, small: true, onPressed: !_finding ? _here : null),
                ArkaButton('Type or paste the pin', kind: ArkaButtonKind.gray, small: true, onPressed: _typePin),
              ]),
            ],
            if (rough) roughNote,
            const SizedBox(height: 10),
            Text(howTo, style: ArkaType.tiny),
          ]),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(padding: const EdgeInsets.only(left: 4, bottom: 8), child: Text('COUNTS AS THE OFFICE WITHIN', style: ArkaType.label)),
            radiusChips,
            const SizedBox(height: 18),
            Padding(padding: const EdgeInsets.only(left: 4, bottom: 8), child: Text('NAME', style: ArkaType.label)),
            nameForm,
            const SizedBox(height: 16),
            ArkaWinCard(title: 'What a check-in reads', children: [
              ArkaRows(children: [for (final r in reads) ArkaRow(leading: ArkaTile(icon: r.$1, color: r.$2), title: r.$3, subtitle: r.$4)]),
            ]),
          ]),
        ]),
      ]);
    }

    return ArkaPage(
      navBar: ArkaNavBar(title: 'Office pin', back: 'Settings', actions: [if (canEdit) NavSaveWord(onTap: onSave)]),
      children: [
        if (!canEdit) const ArkaNote(icon: ArkaIcons.lock, text: 'Only someone with Settings changes the office pin.'),
        ArkaLabel('The pin', first: canEdit),
        ArkaGroup(children: [ArkaCell(leading: pinCell.leading, title: pinCell.title, subtitle: pinLine, trailing: pinCell.maps)]),
        if (rough) roughNote,
        if (canEdit)
          ArkaActions(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), children: [
            ArkaButton(hereLabel, icon: ArkaIcons.place, block: true, onPressed: !_finding ? _here : null),
            ArkaButton('Type or paste the pin', kind: ArkaButtonKind.white, block: true, onPressed: _typePin),
          ]),
        const ArkaCaption(howTo),
        const ArkaLabel('Counts as the office within'),
        radiusChips,
        const ArkaLabel('Name'),
        nameForm,
        const ArkaLabel('What a check-in reads'),
        ArkaGroup(children: [for (final r in reads) ArkaCell(leading: ArkaTile(icon: r.$1, color: r.$2), title: r.$3, subtitle: r.$4)]),
        if (_problem != null) SheetProblem(_problem!),
        if (canEdit)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
            child: ArkaButton(_busy ? 'Saving' : 'Save the office pin', block: true, onPressed: onSave),
          ),
      ],
    );
  }
}

/// A pin typed or pasted from Maps.
class _PinSheet extends StatefulWidget {
  const _PinSheet();

  @override
  State<_PinSheet> createState() => _PinSheetState();
}

class _PinSheetState extends State<_PinSheet> {
  final _text = TextEditingController();
  String? _problem;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _use() {
    final pin = parseLatLng(_text.text);
    if (pin == null) {
      setState(() => _problem = 'Paste the two numbers Maps gives, such as 27.19930, 78.00550.');
      return;
    }
    Navigator.pop(context, pin);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ArkaSheet(
        title: 'Type or paste the pin',
        subtitle: 'In Maps, press and hold on the office door: the two numbers at the top are the pin.',
        children: [
          const ArkaGap(14),
          ArkaForm(children: [
            ArkaField(
              label: 'Pin',
              child: ArkaFieldText(controller: _text, hint: '27.19930, 78.00550', keyboardType: TextInputType.text, autofocus: true),
            ),
          ]),
          if (_problem != null) SheetProblem(_problem!),
          ArkaActions(padding: const EdgeInsets.fromLTRB(16, 16, 16, 0), children: [
            ArkaButton('Use this pin', block: true, onPressed: _use),
            ArkaButton('Cancel', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(context)),
          ]),
        ],
      ),
    );
  }
}
