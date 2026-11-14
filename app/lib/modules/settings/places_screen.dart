import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/contact.dart';
import '../../core/location.dart';
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_place.dart';
import '../attendance/attendance_repository.dart';
import '../people/people_actions.dart';
import '../people/people_repository.dart';
import 'places.dart';
import 'settings_models.dart';
import 'settings_repository.dart';
import 'settings_sheets.dart';

/// The icon and tile colour of a kind of place.
(IconData, ArkaTileColor) placeLook(String kind) => switch (kind) {
      'office' => (ArkaIcons.office, ArkaTileColor.green),
      'discom' => (ArkaIcons.discom, ArkaTileColor.yellow),
      'bank' => (ArkaIcons.bank, ArkaTileColor.blue),
      _ => (ArkaIcons.place, ArkaTileColor.gray),
    };

/// Places (Build 15, note 46): the office, the Torrent and DVVNL offices, bank branches and other places, each
/// with its pin and how far around it counts. A location stop within one is named after it. Everyone sees the
/// list; `settings.edit` adds and changes places (place_save) and takes them off. [base] is the Roles and
/// Settings page this one opens from.
class PlacesScreen extends ConsumerWidget {
  const PlacesScreen({super.key, this.base = '/settings'});

  final String base;

  Future<void> _refresh(BuildContext context) async {
    final container = ProviderScope.containerOf(context, listen: false);
    container.invalidate(placesProvider);
    try {
      await container.read(placesProvider.future);
    } catch (_) {
      // the page shows the error itself
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canEdit = (ref.watch(myRightsProvider).valueOrNull ?? const <String>{}).contains('settings.edit');
    final async = ref.watch(placesProvider);
    final places = async.valueOrNull;
    final office = ref.watch(rulesProvider).valueOrNull?.office ?? const OfficePin();
    final wide = ArkaFrame.isWide(context);
    const onlyNote = 'Only someone with Settings changes the places. You can see them.';
    const intro = 'A location stop near one of these is named after it ("Torrent Power office, 11:00 to 12:15"). '
        'Customers\' sites are named from their leads; anywhere else by the area.';

    if (places == null) {
      final body = async.hasError
          ? ArkaNote(icon: ArkaIcons.offline, kind: ArkaNoteKind.gold, text: SettingsRepository.explain(async.error!), margin: wide ? EdgeInsets.zero : const EdgeInsets.fromLTRB(16, 12, 16, 0))
          : const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator(color: ArkaColors.tint)));
      return wide
          ? ArkaWinPage(children: [ArkaCrumb(first: 'Roles and Settings', firstPath: base, name: 'Places'), body])
          : ArkaPage(navBar: const ArkaNavBar(title: 'Places', back: 'Settings'), children: [body]);
    }

    final groups = placesByKind(places);
    final suggestions = canEdit ? placeSuggestions(places, office) : const <PlaceDraft>[];
    final count = places.where((p) => p.active).length;
    void open(PlaceDraft draft) => openPlaceSheet(context, draft: draft, others: places, canEdit: canEdit);

    List<(Widget? leading, String title, String? line, VoidCallback? onTap, bool suggestion)> rowsOf(String kind, List<Place> list) {
      final (icon, color) = placeLook(kind);
      return [
        for (final p in list) (ArkaTile(icon: icon, color: color), p.name, p.line, () => open(PlaceDraft.of(p)), false),
        for (final d in suggestions)
          if (d.kind == kind)
            (
              const ArkaTile(icon: ArkaIcons.add, color: ArkaTileColor.softGray),
              'Add ${d.name.isEmpty ? placeKindWords(kind).toLowerCase() : d.name}',
              d.hasPin ? 'From the office pin: ${OfficePin(lat: d.lat, lng: d.lng).pinWords}' : 'Set its pin at the door, with the phone',
              () => open(d),
              true,
            ),
        if (list.isEmpty && !suggestions.any((d) => d.kind == kind)) (null, 'None yet', canEdit ? 'Add one with Add' : null, null, false),
      ];
    }

    if (wide) {
      Widget card(String kind, List<Place> list) => ArkaWinCard(
            title: placeGroupWords(kind),
            trailing: canEdit ? ArkaButton('Add', icon: ArkaIcons.add, kind: ArkaButtonKind.tint, small: true, onPressed: () => open(PlaceDraft(kind: kind))) : null,
            children: [
              ArkaRows(children: [
                for (final r in rowsOf(kind, list))
                  ArkaRow(
                    leading: r.$1,
                    title: r.$2,
                    subtitle: r.$3,
                    trailing: r.$4 == null ? null : const ArkaChevron(),
                    onTap: r.$4,
                    minHeight: 52,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
              ]),
            ],
          );
      return ArkaWinPage(onRefresh: () => _refresh(context), children: [
        ArkaCrumb(first: 'Roles and Settings', firstPath: base, name: 'Places'),
        ArkaTop(
          title: 'Places',
          sub: count == 1 ? '1 place names location stops' : '$count places name location stops',
          actions: [if (canEdit) ArkaButton('Add a place', icon: ArkaIcons.add, kind: ArkaButtonKind.tint, small: true, onPressed: () => open(const PlaceDraft()))],
        ),
        if (!canEdit) const ArkaNote(icon: ArkaIcons.lock, text: onlyNote, margin: EdgeInsets.zero),
        const ArkaNote(icon: ArkaIcons.info, text: intro, margin: EdgeInsets.zero),
        ArkaWinColumns(children: [
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [card(groups[0].$1, groups[0].$2), const SizedBox(height: 16), card(groups[1].$1, groups[1].$2)]),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [card(groups[2].$1, groups[2].$2), const SizedBox(height: 16), card(groups[3].$1, groups[3].$2)]),
        ]),
      ]);
    }

    return ArkaPage(
      navBar: ArkaNavBar(title: 'Places', back: 'Settings', actions: [
        if (canEdit) ArkaIconButton(icon: ArkaIcons.add, label: 'Add a place', onPressed: () => open(const PlaceDraft())),
      ]),
      onRefresh: () => _refresh(context),
      children: [
        if (!canEdit) const ArkaNote(icon: ArkaIcons.lock, text: onlyNote),
        const ArkaNote(icon: ArkaIcons.info, text: intro),
        for (final (kind, list) in groups) ...[
          ArkaLabel(placeGroupWords(kind), action: canEdit ? 'Add' : null, onAction: canEdit ? () => open(PlaceDraft(kind: kind)) : null),
          ArkaGroup(children: [
            for (final r in rowsOf(kind, list))
              ArkaCell(
                leading: r.$1 ?? const ArkaTile(icon: ArkaIcons.place, color: ArkaTileColor.softGray),
                title: r.$2,
                titleStyle: r.$5 ? ArkaType.title.copyWith(color: ArkaColors.tint) : null,
                subtitle: r.$3,
                chevron: r.$4 != null,
                onTap: r.$4,
              ),
          ]),
        ],
        const ArkaCaption('Each place counts within its radius. Stand at its door to set the pin; on a PC, paste it from Maps.'),
      ],
    );
  }
}

/// Opens a place's sheet; says what happened when it closes.
Future<void> openPlaceSheet(BuildContext context, {required PlaceDraft draft, List<Place> others = const [], bool canEdit = true}) async {
  final messenger = ScaffoldMessenger.of(context);
  final done = await showArkaSheet<String>(context, builder: (_) => PlaceSheet(draft: draft, others: others, canEdit: canEdit));
  if (done != null) messenger.showSnackBar(SnackBar(content: Text(done)));
}

/// One place: its kind, its name, its pin (Set to where I am now, or pasted from Maps) and how far around it
/// counts. Saved with place_save; Take it off the list keeps it on the stops that already name it.
/// [found] is a place already found, to start from (a screenshot).
class PlaceSheet extends ConsumerStatefulWidget {
  const PlaceSheet({super.key, required this.draft, this.others = const [], this.canEdit = true, this.found});

  final PlaceDraft draft;
  final List<Place> others;
  final bool canEdit;
  final ({double lat, double lng, double accuracy})? found;

  @override
  ConsumerState<PlaceSheet> createState() => _PlaceSheetState();
}

class _PlaceSheetState extends ConsumerState<PlaceSheet> {
  late PlaceDraft _d = widget.found == null ? widget.draft : widget.draft.copyWith(lat: widget.found!.lat, lng: widget.found!.lng);
  late double? _accuracy = widget.found?.accuracy;
  late final _name = TextEditingController(text: widget.draft.name);
  bool _finding = false;
  bool _busy = false;
  String? _problem;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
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
        _d = _d.copyWith(lat: p.latitude, lng: p.longitude);
        _accuracy = p.accuracy;
      });
    } catch (e) {
      if (mounted) setState(() => _problem = SettingsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _finding = false);
    }
  }

  void _paste(String typed) {
    final pin = parseLatLng(typed);
    setState(() {
      if (pin == null) {
        _problem = 'Paste the two numbers Maps gives, such as 27.19930, 78.00550.';
      } else {
        _d = _d.copyWith(lat: pin.lat, lng: pin.lng);
        _accuracy = null;
        _problem = null;
      }
    });
  }

  Future<void> _typePin() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final text = data?.text ?? '';
    if (parseLatLng(text) != null) {
      _paste(text);
      return;
    }
    final typed = await showArkaSheet<String>(context, builder: (_) => const _PinTextSheet());
    if (typed != null && mounted) _paste(typed);
  }

  Future<void> _maps() async {
    final messenger = ScaffoldMessenger.of(context);
    if (!_d.hasPin) return;
    final opened = await openMaps(lat: _d.lat, lng: _d.lng);
    if (!opened) {
      final words = OfficePin(lat: _d.lat, lng: _d.lng).pinWords;
      await Clipboard.setData(ClipboardData(text: words));
      messenger.showSnackBar(SnackBar(content: Text('Maps did not open here. The pin $words is copied.')));
    }
  }

  Future<void> _save() async {
    final d = _d.copyWith(name: _name.text.trim());
    final problem = placeProblem(d, others: widget.others);
    if (problem != null) {
      setState(() => _problem = problem);
      return;
    }
    final navigator = Navigator.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final saved = await ref.read(settingsRepositoryProvider).savePlace(id: d.id, kind: d.kind, name: d.name, lat: d.lat!, lng: d.lng!, radiusM: d.radiusM);
      container.invalidate(placesProvider);
      navigator.pop(d.isNew ? '${saved.name} added. Stops within ${saved.radiusM} m are named after it.' : '${saved.name} saved.');
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = SettingsRepository.explain(e);
        });
      }
    }
  }

  Future<void> _takeOff() async {
    final d = _d;
    final navigator = Navigator.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final repo = ref.read(settingsRepositoryProvider);
    final go = await confirmSheet(
      context,
      title: 'Take ${widget.draft.name} off the list?',
      line: 'New stops there are named by the area. The stops that already name it keep the name.',
      yes: 'Take it off',
    );
    if (!go || !mounted) return;
    setState(() => _busy = true);
    try {
      await repo.savePlace(id: d.id, kind: d.kind, name: widget.draft.name, lat: d.lat!, lng: d.lng!, radiusM: d.radiusM, active: false);
      container.invalidate(placesProvider);
      navigator.pop('${widget.draft.name} taken off the list.');
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = SettingsRepository.explain(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final edit = widget.canEdit;
    final d = _d;
    final (icon, color) = placeLook(d.kind);
    final rough = _accuracy != null && _accuracy! > 50;
    final pinLine = !d.hasPin
        ? 'Stand at its door and tap Set to where I am now'
        : (_accuracy != null ? 'Found within ${_accuracy!.round()} m' : (d.lat == widget.draft.lat && d.lng == widget.draft.lng && !d.isNew ? 'The saved pin' : 'Typed in'));
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ArkaSheet(
        title: d.isNew ? 'New place' : (widget.draft.name.isEmpty ? 'Place' : widget.draft.name),
        subtitle: 'A location stop within its radius is named after it.',
        children: [
          const ArkaLabel('Kind'),
          ArkaChips(children: [
            for (final k in placeKinds)
              ArkaChip(placeKindWords(k), state: d.kind == k ? ArkaChipState.on : ArkaChipState.plain, onTap: edit && !_busy ? () => setState(() => _d = _d.copyWith(kind: k)) : null),
          ]),
          const ArkaGap(14),
          ArkaForm(children: [
            ArkaField(
              label: 'Name',
              child: edit
                  ? ArkaFieldText(controller: _name, hint: placeHint(d.kind), textCapitalization: TextCapitalization.words, onChanged: (_) => setState(() => _problem = null))
                  : Text(_name.text, style: ArkaType.fieldValue),
            ),
          ]),
          const ArkaLabel('The pin'),
          ArkaGroup(children: [
            ArkaCell(
              leading: ArkaTile(icon: icon, color: d.hasPin ? color : ArkaTileColor.softGray),
              title: d.hasPin ? OfficePin(lat: d.lat, lng: d.lng).pinWords : 'Not set yet',
              subtitle: pinLine,
              trailing: d.hasPin ? ArkaButton('Maps', kind: ArkaButtonKind.tint, small: true, onPressed: _maps) : null,
            ),
          ]),
          if (rough)
            ArkaNote(
              icon: ArkaIcons.warning,
              kind: ArkaNoteKind.gold,
              text: 'Found only within ${_accuracy!.round()} m. Stand at the door, under the open sky, and try again for a sharper pin.',
            ),
          if (edit)
            ArkaActions(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), columns: 2, children: [
              ArkaButton(_finding ? 'Finding' : 'Set to where I am now', icon: ArkaIcons.place, kind: ArkaButtonKind.tint, block: true, onPressed: _finding || _busy ? null : _here),
              ArkaButton('Paste the pin', kind: ArkaButtonKind.white, block: true, onPressed: _busy ? null : _typePin),
            ]),
          const ArkaLabel('Counts as there within'),
          ArkaChips(children: [
            for (final r in {...placeRadii, d.radiusM}.toList()..sort())
              ArkaChip('$r m', state: r == d.radiusM ? ArkaChipState.on : ArkaChipState.plain, onTap: edit && !_busy ? () => setState(() => _d = _d.copyWith(radiusM: r)) : null),
          ]),
          const ArkaCaption('About 100 m suits an office in a building; a branch in a busy market may need 150 to 200 m.'),
          if (_problem != null) SheetProblem(_problem!),
          ArkaActions(padding: const EdgeInsets.fromLTRB(16, 20, 16, 0), children: [
            if (edit) ArkaButton(_busy ? 'Saving' : (d.isNew ? 'Add the place' : 'Save'), block: true, onPressed: _busy ? null : _save),
            if (edit && !d.isNew) ArkaButton('Take it off the list', kind: ArkaButtonKind.red, block: true, onPressed: _busy ? null : _takeOff),
            ArkaButton(edit ? 'Cancel' : 'Close', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(context)),
          ]),
        ],
      ),
    );
  }
}

/// A pin typed or pasted from Maps, when the clipboard holds none.
class _PinTextSheet extends StatefulWidget {
  const _PinTextSheet();

  @override
  State<_PinTextSheet> createState() => _PinTextSheetState();
}

class _PinTextSheetState extends State<_PinTextSheet> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ArkaSheet(
        title: 'Type or paste the pin',
        subtitle: 'In Maps, press and hold on the door: the two numbers at the top are the pin.',
        children: [
          const ArkaGap(14),
          ArkaForm(children: [
            ArkaField(label: 'Pin', child: ArkaFieldText(controller: _text, hint: '27.19930, 78.00550', keyboardType: TextInputType.text, autofocus: true)),
          ]),
          ArkaActions(padding: const EdgeInsets.fromLTRB(16, 16, 16, 0), children: [
            ArkaButton('Use this pin', block: true, onPressed: () => Navigator.pop(context, _text.text)),
            ArkaButton('Cancel', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(context)),
          ]),
        ],
      ),
    );
  }
}
