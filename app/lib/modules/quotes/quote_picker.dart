import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ui/arka_ui.dart';
import '../leads/leads_models.dart' show StaffMember;
import 'product_paste.dart';
import 'quote_engine.dart' show kwText;
import 'quote_models.dart';
import 'quote_repository.dart';
import 'quote_rules.dart';
import 'quote_widgets.dart';
import 'quote_words.dart';

/// The picker: one way to choose any part (solution section 20, "The picker"). A sheet from the bottom on the
/// phone, a box over the builder on the PC, the same for every part: what fits, a search, the makes, the models
/// of the chosen make (the best fit first), Show all, Not in our list, and Add to our list for those with the
/// right. There is no Office decides (request R53).

/// Opens [builder] as a sheet on the phone and as a box in the middle on the PC.
Future<T?> showQuoteSheet<T>(BuildContext context, {required WidgetBuilder builder}) {
  if (ArkaFrame.isWide(context)) {
    return showDialog<T>(
      context: context,
      barrierColor: ArkaColors.scrim,
      builder: (ctx) => Dialog(
        backgroundColor: ArkaColors.bg,
        insetPadding: const EdgeInsets.all(40),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(ArkaRadius.card)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 560, maxHeight: 760), child: builder(ctx)),
      ),
    );
  }
  return showArkaSheet<T>(context, builder: builder);
}

/// A sheet's title on the left, as the boards draw the quote's sheets.
class SheetHead extends StatelessWidget {
  const SheetHead(this.title, {super.key, this.line});

  final String title;
  final String? line;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: ArkaType.sectionTitle.copyWith(fontSize: 24, height: 30 / 24)),
          if (line != null) Text(line!, style: ArkaType.sub),
        ]),
      );
}

/// Picks a model of [part] (panel, inverter, battery, structure, extra) for [draft]. Pops with the new part, or
/// null. [canAdd]: Add to our list for a typed one.
Future<Map<String, dynamic>?> pickPart(
  BuildContext context, {
  required String part,
  required QuoteDraft draft,
  required ProductList list,
  String? phase,
  String customer = 'the customer',
  bool canAdd = false,
}) =>
    showQuoteSheet<Map<String, dynamic>>(
      context,
      builder: (ctx) => _PartPicker(part: part, draft: draft, list: list, phase: phase, customer: customer, canAdd: canAdd),
    );

class _PartPicker extends ConsumerStatefulWidget {
  const _PartPicker({required this.part, required this.draft, required this.list, this.phase, required this.customer, required this.canAdd});

  final String part;
  final QuoteDraft draft;
  final ProductList list;
  final String? phase;
  final String customer;
  final bool canAdd;

  @override
  ConsumerState<_PartPicker> createState() => _PartPickerState();
}

class _PartPickerState extends ConsumerState<_PartPicker> {
  late ProductList _list = widget.list;
  String? _brandId;
  String? _productId;
  String _search = '';
  bool _all = false;
  bool _typing = false;
  final _typed = TextEditingController();
  late int _count;
  late bool _countAuto;
  late String _height;
  late String _mounting;
  bool _busy = false;
  String? _error;

  String get _cat => widget.part == 'extras' ? 'extra' : widget.part;
  Map<String, dynamic>? get _current => widget.part == 'extras' ? null : widget.draft.part(widget.part);

  @override
  void initState() {
    super.initState();
    final cur = _current;
    _productId = cur?['product_id'] as String?;
    final p = _list.product(_productId);
    _brandId = p?.brandId ?? _list.defaultBrand(_cat)?.id;
    if (cur?['typed'] == true) {
      _typing = true;
      _typed.text = (cur?['text'] as String?) ?? '';
    }
    _count = ((cur?['count'] as num?) ?? (widget.part == 'battery' || widget.part == 'extras' ? 1 : 0)).toInt();
    _countAuto = cur?['count_auto'] != false;
    _height = (cur?['height'] as String?) ?? defaultHeight;
    _mounting = (cur?['mounting'] as String?) ?? 'standard';
  }

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  double? get _kw => widget.draft.systemKw;
  String get _type => widget.draft.systemType == 'off_grid' ? 'on_grid' : widget.draft.systemType;

  /// The models offered: of the chosen make, what fits first; or what the search finds in every make.
  List<Product> get _models {
    if (_search.trim().isNotEmpty) {
      final words = _search.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
      return [
        for (final p in _list.productsOf(_cat))
          if (words.every((w) => '${_list.brandName(p)} ${p.label}'.toLowerCase().contains(w))) p
      ];
    }
    switch (_cat) {
      case 'inverter':
        return inverterFits(_list, type: _type, kw: _kw, phase: widget.phase, brandId: _brandId, all: _all);
      case 'panel':
        final all = _list.productsOf('panel', brandId: _brandId);
        final dcrOnly = subsidyOn(widget.draft) && !_all;
        return [for (final p in all) if (!dcrOnly || p.flag('dcr') != false) p];
      default:
        return _list.productsOf(_cat, brandId: _brandId);
    }
  }

  Product? get _autoPick =>
      _cat == 'inverter' && _kw != null ? pickInverter(_list, type: _type, kw: _kw!, phase: widget.phase, brandId: _brandId) : null;

  String get _fitsLine {
    final kw = _kw == null ? null : kwText(_kw!);
    final panel = widget.draft.part('panel');
    final kwp = panel == null ? null : ((panel['count'] as num? ?? 0) * (panel['watt'] as num? ?? 0) / 1000);
    return switch (_cat) {
      'panel' => [if (kw != null) 'For $kw kW', 'Arka works out how many', if (subsidyOn(widget.draft)) 'DCR for the subsidy'].join(' · '),
      'inverter' => [systemTypeWord(_type), phaseWord(widget.phase), if (kwp != null && kwp > 0) 'for ${kwText(kwp)} kW of panels'].join(' · '),
      'battery' => 'For the ${widget.draft.part('inverter')?['brand'] ?? ''} hybrid inverter'.replaceAll('  ', ' '),
      'structure' => 'The customer picks the material',
      _ => 'Something more on this quote',
    };
  }

  Map<String, dynamic> _result(Product p) {
    final extra = <String, dynamic>{
      if (_cat == 'panel') 'count': _countAuto && _kw != null ? panelCount(_kw!, p.watt ?? 0) : (_count > 0 ? _count : panelCount(_kw ?? 0, p.watt ?? 0)),
      if (_cat == 'panel') 'count_auto': _countAuto,
      if (_cat == 'inverter') 'auto': p.id == _autoPick?.id,
      if (_cat == 'battery' || _cat == 'extra') 'count': _count < 1 ? 1 : _count,
      if (_cat == 'structure') 'height': _height,
      if (_cat == 'structure') 'mounting': _mounting,
    };
    return partOf(p, _list, extra: extra);
  }

  Future<void> _addTyped() async {
    final text = _typed.text.trim();
    if (text.isEmpty) return;
    final row = readPastedLine(text, category: _cat == 'extra' ? null : _cat, knownBrands: [for (final b in _list.brandsOf(_cat)) b.name]);
    if (!row.ok || row.category != _cat) {
      setState(() => _error = row.problem ?? 'Add it in Settings, Quote Maker, Products, with its details.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repo = ref.read(quoteRepositoryProvider);
      await repo.productsAdd([{...row.toAdd(), 'typed': text}]);
      final fresh = await repo.productList();
      final made = fresh.productsOf(_cat).where((p) => fresh.brandName(p).toLowerCase() == row.brand!.toLowerCase() && p.specs['watt'] == row.specs['watt'] && p.specs['kw'] == row.specs['kw'] && p.specs['kwh'] == row.specs['kwh']).firstOrNull;
      if (!mounted) return;
      setState(() {
        _list = fresh;
        _typing = false;
        if (made != null) {
          _productId = made.id;
          _brandId = made.brandId;
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = QuoteRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final models = _models;
    final picked = _list.product(_productId);
    final auto = _autoPick;
    final brands = _list.brandsOf(_cat);
    final def = _list.defaultBrand(_cat);
    final children = <Widget>[
      SheetHead(partName(_cat), line: _fitsLine),
      if (_cat == 'inverter')
        ArkaNote(
          icon: ArkaIcons.badgeCheck,
          kind: ArkaNoteKind.mint,
          text: 'Arka picks the inverter from the size, the type and the phase. Change it only if ${widget.customer} asks for another.',
        ),
      ArkaSearchField(hint: 'Search a make or a size', onChanged: (v) => setState(() => _search = v)),
      if (_search.trim().isEmpty && brands.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(children: [
            Expanded(
              child: ArkaChips(scroll: true, children: [
                for (final b in brands)
                  ArkaChip(b.name, state: b.id == _brandId ? ArkaChipState.on : ArkaChipState.plain, onTap: () => setState(() => _brandId = b.id)),
              ]),
            ),
            if (def != null) Padding(padding: const EdgeInsets.only(right: 16), child: Text('${def.name} is the default', style: ArkaType.caption)),
          ]),
        ),
      const ArkaGap(10),
      if (!_typing)
        ArkaGroup(inset: ArkaInset.none, children: [
          if (models.isEmpty) const ArkaCell(title: 'Nothing fits here', subtitle: 'Show all, or type it'),
          for (final p in models.take(_all || _search.isNotEmpty ? 60 : 6))
            ArkaCell(
              dense: true,
              color: p.id == _productId ? ArkaColors.okBg : ArkaColors.card,
              leading: Icon(p.id == _productId ? Icons.radio_button_checked : Icons.radio_button_unchecked, size: 22, color: p.id == _productId ? ArkaColors.tint : ArkaColors.ink3),
              title: '${_list.brandName(p)} ${_modelWords(p)}',
              subtitle: _modelLine(p),
              trailing: p.id == auto?.id ? const QuoteMark("Arka's pick", kind: QuoteMarkKind.green) : null,
              onTap: () => setState(() {
                _productId = p.id;
                _brandId = p.brandId;
              }),
            ),
        ]),
      if (!_typing && _search.isEmpty)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => setState(() => _all = !_all),
            child: Text(_all ? 'Show what fits' : 'Show all', style: ArkaType.body.copyWith(color: ArkaColors.tint, fontWeight: FontWeight.w600)),
          ),
        ),
      if (_cat == 'panel' && !_typing) ...[
        const ArkaLabel('How many'),
        ArkaGroup(inset: ArkaInset.none, children: [
          ArkaCell(
            title: _countAuto ? 'Auto: ${picked == null || _kw == null ? '' : panelCount(_kw!, picked.watt ?? 0)} panels' : '$_count panels',
            subtitle: _countAuto ? 'Arka works it out from the size' : 'Set by hand',
            trailing: CountStepper(
              value: _countAuto && picked != null && _kw != null ? panelCount(_kw!, picked.watt ?? 0) : (_count < 1 ? 1 : _count),
              onChanged: (v) => setState(() {
                _count = v;
                _countAuto = false;
              }),
            ),
          ),
          if (!_countAuto) ArkaCell(dense: true, title: 'Give it back to Arka', titleStyle: ArkaType.body.copyWith(color: ArkaColors.tint), onTap: () => setState(() => _countAuto = true)),
        ]),
      ],
      if ((_cat == 'battery' || _cat == 'extra') && !_typing) ...[
        const ArkaLabel('How many'),
        ArkaGroup(inset: ArkaInset.none, children: [
          ArkaCell(title: _cat == 'battery' ? 'Batteries' : 'Count', trailing: CountStepper(value: _count < 1 ? 1 : _count, onChanged: (v) => setState(() => _count = v))),
        ]),
      ],
      if (_cat == 'structure' && !_typing) ...[
        const ArkaLabel('Standard or raised'),
        ArkaSegmented<String>(
          items: const [ArkaSegment('standard', 'Standard'), ArkaSegment('elevated', 'Raised')],
          selected: _mounting,
          onSelect: (v) => setState(() => _mounting = v),
          margin: const EdgeInsets.symmetric(horizontal: 16),
        ),
        const ArkaLabel('The legs'),
        ArkaChips(children: [
          for (final h in const ['4x6', '6x8', '8x10', 'custom'])
            ArkaChip(h == 'custom' ? 'As measured' : '${legsWord(h)} ft'.replaceAll(' ft ft', ' ft'),
                state: _height == h ? ArkaChipState.on : ArkaChipState.plain, onTap: () => setState(() => _height = h)),
        ]),
      ],
      const ArkaGap(8),
      if (!_typing)
        ArkaGroup(children: [
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.addNote),
            title: 'Not in our list',
            subtitle: 'Type it. The office sees what was typed.',
            chevron: true,
            onTap: () => setState(() => _typing = true),
          ),
        ]),
      if (_typing) ...[
        const ArkaLabel('Not in our list'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ArkaInput(hint: _cat == 'panel' ? 'Make and watt, such as Vikram 545 W' : 'Make and size', controller: _typed, autofocus: true, onChanged: (_) => setState(() {})),
        ),
        const ArkaCaption('It goes on this quote as typed, and the office sees it under Typed in quotes.'),
        if (widget.canAdd)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: ArkaButton(_busy ? 'Adding' : 'Add to our list', kind: ArkaButtonKind.tint, block: true, onPressed: _busy || _typed.text.trim().isEmpty ? null : _addTyped),
          ),
      ],
      if (_error != null) ArkaNote(icon: ArkaIcons.warning, kind: ArkaNoteKind.gold, text: _error!),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: _typing
            ? ArkaButton('Use it as typed', block: true, onPressed: _typed.text.trim().isEmpty
                ? null
                : () => Navigator.pop(context, <String, dynamic>{
                      'typed': true,
                      'text': _typed.text.trim(),
                      if (_cat == 'panel') 'count': _count > 0 ? _count : 1,
                      if (_cat == 'panel') 'count_auto': false,
                      if (_cat == 'battery' || _cat == 'extra') 'count': _count < 1 ? 1 : _count,
                    }))
            : ArkaButton(picked == null ? 'Pick one' : 'Use ${_list.brandName(picked)} ${_modelWords(picked)}', block: true,
                onPressed: picked == null ? null : () => Navigator.pop(context, _result(picked))),
      ),
      if (_typing)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: ArkaButton('Back to the list', kind: ArkaButtonKind.white, block: true, onPressed: () => setState(() => _typing = false)),
        ),
    ];
    return ArkaSheet(children: children);
  }

  String _modelWords(Product p) => switch (_cat) {
        'panel' => '${p.watt ?? ''} W',
        'inverter' => '${kwText(p.kw ?? 0)} kW ${inverterTypeWord(p.type).toLowerCase()}',
        'battery' => '${kwText(p.kwh ?? 0)} kWh',
        _ => p.label,
      };

  String _modelLine(Product p) {
    final years = _list.warrantyOf(p);
    final y = years == null ? null : '${kwText(years)} years';
    switch (_cat) {
      case 'panel':
        return [cellWord(p.text('cell')), if (p.flag('bifacial') == true) 'bifacial', p.flag('dcr') == false ? 'non-DCR' : 'DCR', if (y != null) y]
            .where((s) => s.isNotEmpty)
            .join(' · ');
      case 'inverter':
        final max = p.number('max_kw');
        return [phaseWord(p.phase), if (max != null) 'up to ${kwText(max)} kW of panels', if (y != null) y].join(' · ');
      case 'battery':
        return [chemWord(p.chem), if (p.text('model') != null) p.text('model')!, if (y != null) y].join(' · ');
      case 'structure':
        return [if (p.widthMm != null) 'width ${p.widthMm} mm', if (y != null) y, if (p.flag('psg_ok') == false) 'not on the PM Surya Ghar list'].join(' · ');
      default:
        return y ?? '';
    }
  }
}

/// The makes of the cables or of the boxes ("Havells or Polycab"), and for cables which ones the quote has.
Future<Map<String, dynamic>?> pickMakes(BuildContext context, {required String part, required QuoteDraft draft, required ProductList list}) =>
    showQuoteSheet<Map<String, dynamic>>(context, builder: (ctx) => _MakesPicker(part: part, draft: draft, list: list));

class _MakesPicker extends StatefulWidget {
  const _MakesPicker({required this.part, required this.draft, required this.list});

  final String part;
  final QuoteDraft draft;
  final ProductList list;

  @override
  State<_MakesPicker> createState() => _MakesPickerState();
}

class _MakesPickerState extends State<_MakesPicker> {
  late final Map<String, dynamic> _p = widget.draft.part(widget.part) ?? {};
  late final Set<String> _makes = {for (final m in (_p['makes'] as List? ?? const [])) m.toString()};
  // the boxes are one make (note 127): the quote's own, else the list's default
  late String? _make = (_p['make'] as String?) ?? (_makes.isNotEmpty ? _makes.first : widget.list.defaultBrand('box')?.name);
  late String _scope = (_p['scope'] as String?) ?? 'acdc';
  late final _ac = TextEditingController(text: _len('ac_m'));
  late final _dc = TextEditingController(text: _len('dc_m'));

  String _len(String key) => _p[key] is num && (_p[key] as num) > 0 ? kwText(_p[key] as num) : '';

  num? _metres(TextEditingController c) {
    final v = num.tryParse(c.text.trim().replaceAll(',', ''));
    return v == null || v <= 0 ? null : v;
  }

  @override
  void dispose() {
    _ac.dispose();
    _dc.dispose();
    super.dispose();
  }

  Map<String, dynamic> _result(List<ProductBrand> brands) {
    if (widget.part != 'cable') return {..._p, 'make': _make}..remove('makes');
    final ac = _scope == 'dc' || _scope == 'none' ? null : _metres(_ac), dc = _scope == 'ac' || _scope == 'none' ? null : _metres(_dc);
    return {
      ..._p,
      'makes': [for (final b in brands) if (_makes.contains(b.name)) b.name],
      'scope': _scope,
      'ac_m': ac,
      'dc_m': dc,
    }..removeWhere((k, v) => (k == 'ac_m' || k == 'dc_m') && v == null);
  }

  @override
  Widget build(BuildContext context) {
    final brands = widget.list.brandsOf(widget.part);
    final cable = widget.part == 'cable';
    return ArkaSheet(children: [
      SheetHead(partName(widget.part), line: cable ? 'Pure copper. The size is worked out from the phase and the kW.' : 'Breakers and surge protection'),
      ArkaLabel(cable ? 'The makes on the quote' : 'The make on the quote'),
      ArkaChips(children: [
        for (final b in brands)
          ArkaChip(b.name, state: (cable ? _makes.contains(b.name) : _make == b.name) ? ArkaChipState.on : ArkaChipState.plain, onTap: () => setState(() {
                if (!cable) {
                  _make = b.name;
                } else if (!_makes.remove(b.name)) {
                  _makes.add(b.name);
                }
              })),
      ]),
      if (cable) ...[
        const ArkaCaption('Two makes read as "Havells and Polycab" on the PDF.'),
        const ArkaLabel('What the quote has'),
        ArkaChips(children: [
          for (final s in const ['acdc', 'ac', 'dc', 'none']) ArkaChip(scopeWord(s), state: _scope == s ? ArkaChipState.on : ArkaChipState.plain, onTap: () => setState(() => _scope = s)),
        ]),
        if (_scope != 'none') ...[
          const ArkaLabel('Metres, if measured'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              if (_scope != 'dc') Expanded(child: ArkaInput(hint: 'AC metres', controller: _ac, keyboardType: TextInputType.number)),
              if (_scope == 'acdc') const SizedBox(width: 10),
              if (_scope != 'ac') Expanded(child: ArkaInput(hint: 'DC metres', controller: _dc, keyboardType: TextInputType.number)),
            ]),
          ),
          const ArkaCaption('Left empty, the quote says As needed.'),
        ],
      ],
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: ArkaButton('Use these', block: true, onPressed: (cable ? _makes.isEmpty && _scope != 'none' : _make == null) ? null : () => Navigator.pop(context, _result(brands))),
      ),
    ]);
  }
}

/// The earthing: the rod (GI or copper bonded), its length and the number of pits, done by the Boghi process.
Future<Map<String, dynamic>?> pickEarthing(BuildContext context, {required QuoteDraft draft, required ProductList list}) =>
    showQuoteSheet<Map<String, dynamic>>(context, builder: (ctx) => _EarthPicker(draft: draft, list: list));

class _EarthPicker extends StatefulWidget {
  const _EarthPicker({required this.draft, required this.list});

  final QuoteDraft draft;
  final ProductList list;

  @override
  State<_EarthPicker> createState() => _EarthPickerState();
}

class _EarthPickerState extends State<_EarthPicker> {
  late final Map<String, dynamic> _p = widget.draft.part('earthing') ?? {};
  late String _rod = (_p['rod'] as String?) ?? 'copper';
  late double _len = ((_p['length_m'] as num?) ?? 2).toDouble();
  late int _pits = ((_p['pits'] as num?) ?? 3).toInt();

  @override
  Widget build(BuildContext context) {
    final match = widget.list.productsOf('earthing').where((p) => p.rod == _rod && (p.lengthM ?? 0) == _len).firstOrNull;
    return ArkaSheet(children: [
      const SheetHead('Earthing', line: 'Done by the Boghi process: a rod in each pit, and a lightning arrester'),
      const ArkaLabel('The rod'),
      ArkaSegmented<String>(
        items: const [ArkaSegment('copper', 'Copper bonded'), ArkaSegment('gi', 'GI')],
        selected: _rod,
        onSelect: (v) => setState(() => _rod = v),
        margin: const EdgeInsets.symmetric(horizontal: 16),
      ),
      const ArkaLabel('Its length'),
      ArkaSegmented<double>(
        items: const [ArkaSegment(1.0, '1 m'), ArkaSegment(2.0, '2 m'), ArkaSegment(3.0, '3 m')],
        selected: _len,
        onSelect: (v) => setState(() => _len = v),
        margin: const EdgeInsets.symmetric(horizontal: 16),
      ),
      const ArkaLabel('Pits'),
      ArkaGroup(inset: ArkaInset.none, children: [
        ArkaCell(title: '$_pits pits', subtitle: 'For the panels, the inverter and the lightning arrester', trailing: CountStepper(value: _pits, max: 10, onChanged: (v) => setState(() => _pits = v))),
      ]),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: ArkaButton('Use $_pits ${rodWord(_rod)} pits', block: true,
            onPressed: () => Navigator.pop(context, <String, dynamic>{if (match != null) 'product_id': match.id, 'rod': _rod, 'length_m': _len, 'pits': _pits})),
      ),
    ]);
  }
}

/// Whom the customer calls from the quote (note 118): the office number, or anyone in the team with his own phone
/// from People. Pops with the contact to keep in the quote's terms, or null.
Future<Map<String, dynamic>?> pickContact(
  BuildContext context, {
  required String? currentId,
  required List<StaffMember> people,
  required Map<String, String?> phones,
  required String officePhone,
}) =>
    showQuoteSheet<Map<String, dynamic>>(
      context,
      builder: (ctx) {
        Widget? tick(bool on) => on ? const Icon(ArkaIcons.check, color: ArkaColors.tint, size: 20) : null;
        return ArkaSheet(children: [
          const SheetHead('Contact on the quote', line: 'Whom the customer calls from the quote'),
          ArkaGroup(inset: ArkaInset.avatar, children: [
            ArkaCell(
              leading: const ArkaPicture('phone', size: 34),
              title: 'ST Green office',
              subtitle: officePhone.isEmpty ? 'The office number' : officePhone,
              trailing: tick(currentId == null),
              onTap: () => Navigator.pop(ctx, <String, dynamic>{'kind': 'office'}),
            ),
            for (final p in people)
              ArkaCell(
                leading: ArkaAvatar(p.name),
                title: p.name,
                subtitle: (phones[p.id] ?? '').trim().isEmpty ? 'No phone in People' : phones[p.id]!,
                trailing: tick(currentId == p.id),
                onTap: () => Navigator.pop(ctx, <String, dynamic>{'kind': 'person', 'staff_id': p.id}),
              ),
          ]),
          const ArkaCaption('A person with no phone in People: the office number goes on the quote.'),
        ]);
      },
    );

/// The PDF of one quote (notes 111, 114 and 126): Short or Full, the short quote's front page, and the pages of each
/// in their order. Pops with the choice, or null.
Future<QuotePdfChoice?> pickPdf(BuildContext context, {required QuoteDraft draft, required QuoteSettings settings}) =>
    showQuoteSheet<QuotePdfChoice>(context, builder: (ctx) => _PdfPicker(draft: draft, settings: settings));

typedef QuotePdfChoice = ({String kind, String front, Map<String, List<String>> pages});

class _PdfPicker extends StatefulWidget {
  const _PdfPicker({required this.draft, required this.settings});

  final QuoteDraft draft;
  final QuoteSettings settings;

  @override
  State<_PdfPicker> createState() => _PdfPickerState();
}

class _PdfPickerState extends State<_PdfPicker> {
  late String _kind = widget.draft.pdfKind ?? widget.settings.pdf;
  late String _front = frontOf(widget.draft, widget.settings);
  late final _pages = {for (final k in quotePageOrder.keys) k: pagesOf(widget.draft, widget.settings, k)};

  @override
  Widget build(BuildContext context) {
    final s = widget.settings;
    return ArkaSheet(children: [
      const SheetHead('The PDF', line: 'For this quote'),
      ArkaSegmented<String>(
        items: [for (final k in quotePageOrder.keys) ArkaSegment(k, '${pdfKindWord(k)} · ${pagesWord(_pages[k]!.length)}')],
        selected: _kind,
        margin: const EdgeInsets.symmetric(horizontal: 16),
        onSelect: (k) => setState(() => _kind = k),
      ),
      if (_kind == 'short') ...[
        const ArkaLabel('The front page'),
        ArkaSegmented<String>(
          items: [for (final f in const ['a', 'c']) ArkaSegment(f, frontWord(f))],
          selected: _front,
          margin: const EdgeInsets.symmetric(horizontal: 16),
          onSelect: (f) => setState(() => _front = f),
        ),
      ],
      const ArkaLabel('The pages'),
      QuotePagesEditor(kind: _kind, pages: _pages[_kind]!, onChanged: (p) => setState(() => _pages[_kind] = p)),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: ArkaButton('Use these', block: true, onPressed: () => Navigator.pop(context, (kind: _kind, front: _front, pages: _pages))),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
        child: ArkaButton(
          'As in the settings',
          kind: ArkaButtonKind.plain,
          block: true,
          onPressed: () => Navigator.pop(context, (kind: s.pdf, front: s.front, pages: {for (final k in quotePageOrder.keys) k: s.pages(k)})),
        ),
      ),
    ]);
  }
}

/// The pages of a quote in their order, each with a switch; the arrows move a page up or down (notes 111 and 114).
/// One page at least stays on.
class QuotePagesEditor extends StatelessWidget {
  const QuotePagesEditor({super.key, required this.kind, required this.pages, required this.onChanged, this.enabled = true});

  final String kind;

  /// The pages shown, in their order.
  final List<String> pages;
  final ValueChanged<List<String>> onChanged;
  final bool enabled;

  void _move(int i, int by) {
    final p = [...pages];
    final x = p.removeAt(i);
    p.insert(i + by, x);
    onChanged(p);
  }

  @override
  Widget build(BuildContext context) {
    final hidden = [for (final p in quotePageOrder[kind] ?? const <String>[]) if (!pages.contains(p)) p];
    Widget number(String n, {bool on = true}) => SizedBox(
          width: 26,
          child: Text(n, style: ArkaType.body.copyWith(fontWeight: FontWeight.w700, color: on ? ArkaColors.tint : ArkaColors.ink3)),
        );
    Widget arrow(IconData icon, VoidCallback? onTap) =>
        ArkaIconButton(icon: icon, size: 18, color: onTap == null ? ArkaColors.ink3 : ArkaColors.tint, onPressed: onTap);
    return ArkaGroup(inset: ArkaInset.none, children: [
      for (var i = 0; i < pages.length; i++)
        ArkaCell(
          dense: true,
          leading: number('${i + 1}'),
          title: pageName(pages[i]),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            arrow(ArkaIcons.moveUp, !enabled || i == 0 ? null : () => _move(i, -1)),
            arrow(ArkaIcons.moveDown, !enabled || i == pages.length - 1 ? null : () => _move(i, 1)),
            const SizedBox(width: 4),
            ArkaSwitch(value: true, onChanged: !enabled || pages.length == 1 ? null : (_) => onChanged([...pages]..removeAt(i))),
          ]),
        ),
      for (final p in hidden)
        ArkaCell(
          dense: true,
          leading: number('·', on: false),
          title: pageName(p),
          titleStyle: ArkaType.body.copyWith(color: ArkaColors.ink3),
          trailing: ArkaSwitch(value: false, onChanged: !enabled ? null : (_) => onChanged([...pages, p])),
        ),
    ]);
  }
}
