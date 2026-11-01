import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import '../../core/widgets/marks.dart';
import 'lead_actions.dart';
import 'lead_widgets.dart';
import 'leads_models.dart';
import 'leads_products.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'leads_words.dart';

/// The requirement form: one line per quote the customer wants, in sections, in an installer's words.
/// Products work like Quote Maker: pick the brand, then what that brand has in our list, or type either
/// in the same field (saved as Not in our list). Save keeps every version with who and when, and older
/// quotes show Requirement changed. Calls requirement_save. Returns true for Save and quote.
class RequirementPage extends ConsumerStatefulWidget {
  const RequirementPage({super.key, required this.page, this.line, this.how = 'office'});

  final LeadPage page;

  /// The line to change; null makes a new one.
  final RequirementLine? line;

  /// How it was taken: call, visit, whatsapp or office.
  final String how;

  @override
  ConsumerState<RequirementPage> createState() => _RequirementPageState();
}

class _RequirementPageState extends ConsumerState<RequirementPage> {
  final _name = TextEditingController();
  bool _nameEdited = false;
  late String _how = widget.how;
  bool _active = true;

  String? _discom;
  String? _roof;
  final _sanctioned = TextEditingController();
  String? _phase;
  final _units = TextEditingController();
  final _bill = TextEditingController();
  bool? _loadEnh;
  final _loadEnhKw = TextEditingController();

  String? _systemType;
  final _systemKw = TextEditingController();
  String? _subsidy;

  final _panelBrand = TextEditingController();
  final _panelWatt = TextEditingController();
  String? _panelCell;
  String? _panelModule;
  bool? _panelDcr;
  final _panelCount = TextEditingController();
  final _panelNote = TextEditingController();

  final _invBrand = TextEditingController();
  final _invModel = TextEditingController();
  final _invKw = TextEditingController();
  String? _invType;
  final _invNote = TextEditingController();

  String? _material;
  String? _mounting;
  String? _height;
  int? _legs;
  final _legsTyped = TextEditingController();
  final List<TextEditingController> _legHeights = [for (var i = 0; i < 6; i++) TextEditingController()];
  final _structureNote = TextEditingController();

  final _batBrand = TextEditingController();
  final _batModel = TextEditingController();
  String? _batType;
  final _batKwh = TextEditingController();
  final _batNote = TextEditingController();

  String? _payWay;
  final _loanBank = TextEditingController();
  String? _tokenMode;
  bool? _roofDesign;
  DateTime? _decidesBy;
  final _notes = TextEditingController();
  String? _siteCheckId;

  bool _busy = false;
  String? _error;

  List<TextEditingController> get _all => [
        _name, _sanctioned, _units, _bill, _loadEnhKw, _systemKw, _panelBrand, _panelWatt, _panelCount, _panelNote, _invBrand,
        _invModel, _invKw, _invNote, _legsTyped, ..._legHeights, _structureNote, _batBrand, _batModel, _batKwh, _batNote, _loanBank,
        _notes,
      ];

  @override
  void initState() {
    super.initState();
    final line = widget.line;
    if (line == null) {
      _fillFromLead(widget.page.lead);
    } else {
      _fillFromLine(line);
    }
  }

  void _fillFromLead(LeadRow l) {
    _discom = l.discom;
    _roof = l.roofType;
    _sanctioned.text = plainNumber(l.sanctionedKw);
    _phase = l.phase;
    _units.text = l.monthlyUnits?.toString() ?? '';
    _bill.text = plainNumber(l.monthlyBill);
    _payWay = l.payWay == 'own_funds' || l.payWay == 'bank_loan' ? l.payWay : null;
    _loanBank.text = l.loanBank ?? '';
    _decidesBy = l.decidesBy;
  }

  void _fillFromLine(RequirementLine line) {
    String text(String k) => line.text(k) ?? '';
    String number(String k) => plainNumber(line.number(k));
    _name.text = line.name;
    _how = widget.how == 'office' ? line.madeHow : widget.how;
    _active = line.active;
    _discom = line.text('discom');
    _roof = line.text('roof_type');
    _sanctioned.text = number('sanctioned_kw');
    _phase = line.text('phase');
    _units.text = number('monthly_units');
    _bill.text = number('monthly_bill');
    _loadEnh = line.flag('load_enhancement');
    _loadEnhKw.text = number('load_enhancement_kw');
    _systemType = line.text('system_type');
    _systemKw.text = number('system_kw');
    _subsidy = line.text('subsidy');
    _panelBrand.text = text('panel_brand');
    final watt = text('panel_watt');
    final panel = ProductList.panel(_panelBrand.text, watt);
    _panelWatt.text = panel?.label ?? (ProductList.wattFigures(watt) != null ? '$watt W' : watt);
    _panelCell = line.text('panel_cell');
    _panelModule = line.text('panel_module');
    _panelDcr = line.flag('panel_dcr');
    _panelCount.text = number('panel_count');
    _panelNote.text = text('panel_note');
    _invBrand.text = text('inverter_brand');
    _invModel.text = text('inverter_model');
    _invKw.text = number('inverter_kw');
    _invType = line.text('inverter_type');
    _invNote.text = text('inverter_note');
    _material = line.text('structure_material');
    _mounting = line.text('structure_mounting');
    _height = line.text('structure_height');
    final legs = readInt(line.raw['structure_legs']);
    if (legs != null && legs >= 1 && legs <= 3) {
      _legs = legs;
    } else if (legs != null) {
      _legsTyped.text = '$legs';
    }
    final heights = line.raw['structure_leg_heights_ft'];
    if (heights is List) {
      for (var i = 0; i < heights.length && i < _legHeights.length; i++) {
        _legHeights[i].text = plainNumber(readNum(heights[i]));
      }
    }
    _structureNote.text = text('structure_note');
    _batBrand.text = text('battery_brand');
    _batModel.text = text('battery_model');
    _batType = line.text('battery_type');
    _batKwh.text = number('battery_kwh');
    _batNote.text = text('battery_note');
    _payWay = line.text('pay_way');
    _loanBank.text = text('loan_bank');
    _tokenMode = line.text('token_mode');
    _roofDesign = line.flag('roof_design_wanted');
    _decidesBy = readDay(line.raw['decides_by']);
    _notes.text = text('notes');
    _siteCheckId = line.text('site_check_id');
  }

  @override
  void dispose() {
    for (final c in _all) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _hasBattery => _systemType == 'hybrid' || _systemType == 'off_grid';
  int? get _legCount => _height != 'custom' ? null : (_legs ?? int.tryParse(_legsTyped.text.trim()));

  PanelItem? get _panelItem => ProductList.panel(_panelBrand.text, _panelWatt.text);
  InverterItem? get _inverterItem => ProductList.inverter(_invBrand.text, _invModel.text);
  BatteryItem? get _batteryItem => ProductList.battery(_batBrand.text, _batModel.text);

  static String? _s(TextEditingController c) {
    final t = c.text.trim();
    return t.isEmpty ? null : t;
  }

  /// A typed number that is not a number stops the save with a plain message.
  String? _badNumber() {
    final boxes = {
      'Sanctioned load': _sanctioned,
      'Monthly units': _units,
      'Monthly bill': _bill,
      'Load enhancement to': _loadEnhKw,
      'System size': _systemKw,
      'Panel count': _panelCount,
      'Inverter capacity': _invKw,
      'Battery capacity': _batKwh,
      'Legs on each frame': _legsTyped,
      for (var i = 0; i < _legHeights.length; i++) 'Leg ${i + 1} height': _legHeights[i],
    };
    for (final e in boxes.entries) {
      if (e.value.text.trim().isNotEmpty && numberFrom(e.value.text) == null) return '${e.key}: type a number.';
    }
    return null;
  }

  Map<String, dynamic> _data() {
    num? n(TextEditingController c) => numberFrom(c.text);
    final panel = _panelItem;
    final inverter = _inverterItem;
    final battery = _batteryItem;
    final legs = _legCount;
    final heights = legs == null ? <num>[] : [for (final c in _legHeights.take(legs)) numberFrom(c.text)].whereType<num>().toList();
    final panelTyped = _s(_panelBrand) != null || _s(_panelWatt) != null;
    final invTyped = _s(_invBrand) != null || _s(_invModel) != null;
    final batTyped = _hasBattery && (_s(_batBrand) != null || _s(_batModel) != null);
    return {
      'active': _active,
      'discom': _discom,
      'roof_type': _roof,
      'sanctioned_kw': n(_sanctioned),
      'phase': _phase,
      'monthly_units': n(_units)?.round(),
      'monthly_bill': n(_bill),
      'load_enhancement': _loadEnh,
      'load_enhancement_kw': _loadEnh == true ? n(_loadEnhKw) : null,
      'system_type': _systemType,
      'system_kw': n(_systemKw),
      'subsidy': _subsidy,
      'panel_brand': panel?.brand ?? _s(_panelBrand),
      'panel_watt': panel?.watt ?? (_s(_panelWatt) == null ? null : (ProductList.wattFigures(_panelWatt.text) ?? _s(_panelWatt))),
      'panel_cell': panel?.cell ?? _panelCell,
      'panel_module': panel?.module ?? _panelModule,
      'panel_dcr': panel?.dcr ?? _panelDcr,
      'panel_count': n(_panelCount)?.round(),
      'panel_in_list': panelTyped ? panel != null : null,
      'panel_note': _s(_panelNote),
      'inverter_brand': inverter?.brand ?? _s(_invBrand),
      'inverter_model': inverter?.model ?? _s(_invModel),
      'inverter_kw': inverter?.kw ?? n(_invKw),
      'inverter_type': inverter?.type ?? _invType,
      'inverter_in_list': invTyped ? inverter != null : null,
      'inverter_note': _s(_invNote),
      'structure_material': _material,
      'structure_mounting': _mounting,
      'structure_height': _height,
      'structure_legs': legs,
      'structure_leg_heights_ft': heights.isEmpty ? null : heights,
      'structure_note': _s(_structureNote),
      'battery_brand': _hasBattery ? (battery?.brand ?? _s(_batBrand)) : null,
      'battery_model': _hasBattery ? (battery?.model ?? _s(_batModel)) : null,
      'battery_type': _hasBattery ? (battery?.type ?? _batType) : null,
      'battery_kwh': _hasBattery ? (battery?.kwh ?? n(_batKwh)) : null,
      'battery_in_list': batTyped ? battery != null : null,
      'battery_note': _hasBattery ? _s(_batNote) : null,
      'pay_way': _payWay,
      'loan_bank': _payWay == 'bank_loan' ? _s(_loanBank) : null,
      'token_mode': _tokenMode,
      'roof_design_wanted': _roofDesign,
      'decides_by': _decidesBy == null ? null : OfficeTime.dayKey(_decidesBy!),
      'notes': _s(_notes),
      'site_check_id': _siteCheckId,
      if (_nameEdited && _s(_name) != null) 'name': _s(_name),
    };
  }

  Future<void> _save({required bool quote}) async {
    if (_busy) return;
    final bad = _badNumber();
    if (bad != null) {
      setState(() => _error = bad);
      return;
    }
    final repo = ref.read(leadsRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final saved = await repo.saveRequirement(widget.page.lead.id, _data(), line: widget.line?.id, how: _how);
      refreshAfterAction(container, widget.page.lead.id);
      navigator.pop(quote);
      final typed = saved.notInList;
      messenger.showSnackBar(SnackBar(
        content: Text('Saved: ${saved.name}, version ${saved.version}.${typed.isEmpty ? '' : ' ${typed.join(', ')} not in our list.'}'),
      ));
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _refresh(String _) => setState(() {});

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
        child: Text(text, style: const TextStyle(fontSize: 14, color: ArkaColors.ink2)),
      );

  @override
  Widget build(BuildContext context) {
    final lead = widget.page.lead;
    final staff = ref.watch(leadStaffProvider).valueOrNull ?? StaffDirectory(const []);
    final line = widget.line;
    final lines = widget.page.activeLines;
    final index = line == null ? lines.length + 1 : lines.indexWhere((l) => l.id == line.id) + 1;
    final total = line == null ? lines.length + 1 : lines.length;
    final panel = _panelItem;
    final inverter = _inverterItem;
    final battery = _batteryItem;
    final panelTyped = _s(_panelBrand) != null || _s(_panelWatt) != null;
    final invTyped = _s(_invBrand) != null || _s(_invModel) != null;
    final batTyped = _s(_batBrand) != null || _s(_batModel) != null;
    final watts = num.tryParse(panel?.watt ?? ProductList.wattFigures(_panelWatt.text) ?? '');
    final count = numberFrom(_panelCount.text);
    final kwp = watts != null && count != null ? (count * watts / 1000 * 100).round() / 100 : null;
    final legs = _legCount ?? 0;

    return Scaffold(
      appBar: AppBar(title: const Text('Requirement')),
      body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        FormWidth(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            FormBox(
              controller: _name,
              label: 'Name, made from the fields below; change it if you like',
              hint: line == null ? 'Made from the fields when you save' : null,
              onChanged: (_) => _nameEdited = true,
            ),
            Group(children: [
              LeadCell(
                icon: Icons.list_alt_outlined,
                title: '${lead.name}, line $index of $total${line == null ? ', new' : ''}',
                lines: [
                  SubLine(line == null
                      ? 'Starts from what the lead already says. Every change is kept.'
                      : '${staff.nameOf(line.updatedBy ?? line.madeBy)}, ${line.updatedAt == null ? '' : OfficeTime.dayAndTime(line.updatedAt!)}, version ${line.version}. Every change is kept.'),
                ],
                trailing: Pill(LeadWords.of(LeadWords.basis, line?.basis ?? 'before_survey'),
                    fg: line?.basis == 'measured' ? ArkaColors.ok : ArkaColors.wait,
                    bg: line?.basis == 'measured' ? ArkaColors.okBg : ArkaColors.waitBg),
              ),
            ]),
            const SectionLabel('How you got it'),
            OneOf<String>(options: LeadWords.madeHow, value: _how, onChanged: (v) => setState(() => _how = v ?? _how)),
            // ------------------------------------------------ connection
            const SectionLabel('Connection'),
            _label('DISCOM'),
            OneOf<String>(options: {for (final d in LeadWords.discoms) d: d}, value: _discom, canClear: true, onChanged: (v) => setState(() => _discom = v)),
            _label('Roof'),
            OneOf<String>(options: LeadWords.roofs, value: _roof, canClear: true, onChanged: (v) => setState(() => _roof = v)),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: FormBox(controller: _sanctioned, label: 'Sanctioned load', suffix: 'kW', keyboard: TextInputType.number)),
              Expanded(child: FormBox(controller: _units, label: 'Monthly units', keyboard: TextInputType.number)),
              Expanded(child: FormBox(controller: _bill, label: 'Monthly bill', suffix: '₹', keyboard: TextInputType.number)),
            ]),
            _label('Phase'),
            OneOf<String>(options: LeadWords.phases, value: _phase, canClear: true, onChanged: (v) => setState(() => _phase = v)),
            _label('Load enhancement'),
            OneOf<bool>(options: const {true: 'Needed', false: 'Not needed'}, value: _loadEnh, canClear: true, onChanged: (v) => setState(() => _loadEnh = v)),
            if (_loadEnh == true) ...[
              const SizedBox(height: 10),
              FormBox(controller: _loadEnhKw, label: 'To', suffix: 'kW', keyboard: TextInputType.number),
            ],
            // ------------------------------------------------ system
            const SectionLabel('System'),
            _label('Type'),
            OneOf<String>(options: LeadWords.systemTypes, value: _systemType, canClear: true, onChanged: (v) => setState(() => _systemType = v)),
            const SizedBox(height: 12),
            FormBox(
              controller: _systemKw,
              label: 'Size',
              suffix: 'kW',
              keyboard: TextInputType.number,
              hint: lead.suggestedKw == null ? null : 'About ${plainNumber(lead.suggestedKw)} kW fits',
            ),
            _label('Subsidy'),
            OneOf<String>(options: LeadWords.subsidies, value: _subsidy, canClear: true, onChanged: (v) => setState(() => _subsidy = v)),
            // ------------------------------------------------ panels
            const SectionLabel('Panels'),
            _PickOrType(
              controller: _panelBrand,
              label: 'Brand',
              hint: 'From our list, or type a brand here',
              options: ProductList.panelBrands(),
              onChanged: _refresh,
              onPicked: _refresh,
            ),
            _PickOrType(
              controller: _panelWatt,
              label: 'Wattage',
              hint: 'What the brand has in our list, or type it',
              options: [for (final p in ProductList.panelsOf(_panelBrand.text)) p.label],
              onChanged: _refresh,
              onPicked: _refresh,
            ),
            if (panel != null)
              Caption('Filled in from our list: ${LeadWords.of(LeadWords.panelCells, panel.cell)}, '
                  '${LeadWords.of(LeadWords.panelModules, panel.module)}, ${panel.dcr ? 'DCR, for the subsidy' : 'non-DCR'}')
            else if (panelTyped) ...[
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Align(alignment: Alignment.centerLeft, child: Pill('Not in our list: its price comes from Shravan', fg: ArkaColors.cust, bg: ArkaColors.custBg)),
              ),
              OneOf<String>(options: LeadWords.panelCells, value: _panelCell, canClear: true, onChanged: (v) => setState(() => _panelCell = v)),
              const SizedBox(height: 8),
              OneOf<String>(options: LeadWords.panelModules, value: _panelModule, canClear: true, onChanged: (v) => setState(() => _panelModule = v)),
              const SizedBox(height: 8),
              OneOf<bool>(options: const {true: 'DCR', false: 'Non-DCR'}, value: _panelDcr, canClear: true, onChanged: (v) => setState(() => _panelDcr = v)),
            ],
            const SizedBox(height: 12),
            FormBox(
              controller: _panelCount,
              label: 'Count',
              suffix: kwp == null ? 'panels' : 'panels, ${plainNumber(kwp)} kWp',
              keyboard: TextInputType.number,
              onChanged: _refresh,
            ),
            FormBox(controller: _panelNote, label: 'Note', hint: 'What the customer asked about the panels'),
            // ------------------------------------------------ inverter
            const SectionLabel('Inverter'),
            _PickOrType(
              controller: _invBrand,
              label: 'Brand',
              hint: 'From our list, or type a brand here',
              options: ProductList.inverterBrands(),
              onChanged: _refresh,
              onPicked: _refresh,
            ),
            _PickOrType(
              controller: _invModel,
              label: 'Model',
              hint: 'What the brand has in our list, or type it',
              options: [for (final p in ProductList.invertersOf(_invBrand.text)) p.model],
              onChanged: _refresh,
              onPicked: _refresh,
            ),
            if (inverter != null)
              Caption('Filled in from our list: ${plainNumber(inverter.kw)} kW, ${LeadWords.of(LeadWords.inverterTypes, inverter.type).toLowerCase()}')
            else if (invTyped) ...[
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Align(alignment: Alignment.centerLeft, child: Pill('Not in our list: its price comes from Shravan', fg: ArkaColors.cust, bg: ArkaColors.custBg)),
              ),
              FormBox(controller: _invKw, label: 'Capacity', suffix: 'kW', keyboard: TextInputType.number),
              OneOf<String>(options: LeadWords.inverterTypes, value: _invType, canClear: true, onChanged: (v) => setState(() => _invType = v)),
              const SizedBox(height: 10),
            ],
            FormBox(controller: _invNote, label: 'Note', hint: "Such as a model he saw at a neighbour's house"),
            // ------------------------------------------------ structure
            const SectionLabel('Structure'),
            _label('Material'),
            OneOf<String>(options: LeadWords.materials, value: _material, canClear: true, onChanged: (v) => setState(() => _material = v)),
            _label('Mounting'),
            OneOf<String>(options: LeadWords.mountings, value: _mounting, canClear: true, onChanged: (v) => setState(() => _mounting = v)),
            _label('Height, front and back legs'),
            OneOf<String>(options: LeadWords.heights, value: _height, canClear: true, onChanged: (v) => setState(() => _height = v)),
            if (_height == 'custom') ...[
              _label('Legs on each frame, and the height of each, about'),
              ChipWrap(children: [
                for (final n in [1, 2, 3])
                  ArkaChip(
                    label: '$n',
                    selected: _legs == n,
                    onTap: () => setState(() {
                      _legs = n;
                      _legsTyped.clear();
                    }),
                  ),
              ]),
              const SizedBox(height: 10),
              FormBox(
                controller: _legsTyped,
                label: 'Or type how many',
                keyboard: TextInputType.number,
                onChanged: (_) => setState(() => _legs = null),
              ),
              for (var i = 0; i < legs && i < _legHeights.length; i++)
                FormBox(
                  controller: _legHeights[i],
                  label: legs == 2 ? (i == 0 ? 'Front leg' : 'Back leg') : 'Leg ${i + 1}',
                  suffix: 'ft, about',
                  keyboard: TextInputType.number,
                ),
            ],
            FormBox(controller: _structureNote, label: 'Note', hint: 'Some back legs run long; Saurav checks at installation'),
            // ------------------------------------------------ battery
            const SectionLabel('Battery, hybrid and off-grid only'),
            if (!_hasBattery)
              const Caption('Batteries are for hybrid and off-grid lines. Pick Hybrid or Off-grid under System to add one.')
            else ...[
              _PickOrType(
                controller: _batBrand,
                label: 'Brand',
                hint: 'From our list, or type a brand here',
                options: ProductList.batteryBrands(),
                onChanged: _refresh,
                onPicked: _refresh,
              ),
              _PickOrType(
                controller: _batModel,
                label: 'Model',
                hint: 'What the brand has in our list, or type it',
                options: [for (final p in ProductList.batteriesOf(_batBrand.text)) p.model],
                onChanged: _refresh,
                onPicked: _refresh,
              ),
              if (battery != null)
                Caption('Filled in from our list: ${LeadWords.of(LeadWords.batteryTypes, battery.type)}, ${plainNumber(battery.kwh)} kWh')
              else if (batTyped) ...[
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Align(alignment: Alignment.centerLeft, child: Pill('Not in our list: its price comes from Shravan', fg: ArkaColors.cust, bg: ArkaColors.custBg)),
                ),
                OneOf<String>(options: LeadWords.batteryTypes, value: _batType, canClear: true, onChanged: (v) => setState(() => _batType = v)),
                const SizedBox(height: 10),
                FormBox(controller: _batKwh, label: 'Capacity', suffix: 'kWh', keyboard: TextInputType.number),
              ],
              FormBox(controller: _batNote, label: 'Note', hint: 'Backup for fans, lights and the fridge in power cuts'),
            ],
            // ------------------------------------------------ payment and timing
            const SectionLabel('Payment and timing'),
            OneOf<String>(
              options: const {'own_funds': 'Own funds', 'bank_loan': 'Bank loan'},
              value: _payWay,
              canClear: true,
              onChanged: (v) => setState(() => _payWay = v),
            ),
            if (_payWay == 'bank_loan') ...[
              const SizedBox(height: 10),
              FormBox(controller: _loanBank, label: 'Bank', hint: 'SBI, Kamla Nagar'),
            ],
            _label('Token'),
            OneOf<String>(options: LeadWords.tokenModes, value: _tokenMode, canClear: true, onChanged: (v) => setState(() => _tokenMode = v)),
            _label('Roof design'),
            OneOf<bool>(options: const {true: 'Wanted', false: 'Not needed'}, value: _roofDesign, canClear: true, onChanged: (v) => setState(() => _roofDesign = v)),
            _label('Decides by'),
            PickedField(
              icon: Icons.event_outlined,
              text: _decidesBy == null ? 'Not known' : OfficeTime.date(_decidesBy!),
              action: _decidesBy == null ? 'Set' : 'Change',
              onTap: () async {
                final d = await pickDay(context, initial: _decidesBy, first: DateTime(2020));
                if (d != null && mounted) setState(() => _decidesBy = d);
              },
            ),
            if (_decidesBy != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                child: Align(alignment: Alignment.centerLeft, child: RowAction('Not known', onPressed: () => setState(() => _decidesBy = null))),
              ),
            // ------------------------------------------------ notes
            const SectionLabel('Notes'),
            FormBox(controller: _notes, hint: 'In your own words', lines: 3),
            if (widget.page.checks.isNotEmpty) ...[
              const SectionLabel('Technical check beside this line'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: DropdownButtonFormField<String>(
                  value: widget.page.checks.any((c) => c.id == _siteCheckId) ? _siteCheckId : '',
                  isExpanded: true,
                  items: [
                    const DropdownMenuItem(value: '', child: Text('None')),
                    for (final c in widget.page.checks)
                      DropdownMenuItem(
                        value: c.id,
                        child: Text(
                          '${staff.nameOf(c.installerId)}, ${OfficeTime.date(OfficeTime.wall(c.checkAt))}: '
                          '${c.result == null ? LeadWords.plain(c.status) : LeadWords.of(LeadWords.checkResults, c.result)}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() => _siteCheckId = v == null || v.isEmpty ? null : v),
                ),
              ),
            ],
            if (line != null) ...[
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Material(
                  color: ArkaColors.card,
                  borderRadius: BorderRadius.circular(ArkaRadius.button),
                  clipBehavior: Clip.antiAlias,
                  child: SwitchListTile(
                    value: _active,
                    onChanged: (v) => setState(() => _active = v),
                    title: const Text('The customer still wants this line'),
                    subtitle: const Text('Off: the line stays in the history and gets no quote'),
                  ),
                ),
              ),
            ],
            const SectionLabel('When you save'),
            const Group(children: [
              Cell(icon: Icons.history, title: 'This version is kept with your name and time', subtitle: 'The history says what changed'),
              Cell(
                icon: Icons.request_quote_outlined,
                tile: ArkaColors.outBg,
                iconColor: ArkaColors.out,
                title: 'A quote from an older version shows Requirement changed',
                subtitle: 'So a revised quote is made',
              ),
              Cell(icon: Icons.lock_outline, tile: ArkaColors.waitBg, iconColor: ArkaColors.wait, title: 'Nothing goes to the customer from here'),
            ]),
            if (_error != null) Note(icon: Icons.info_outline, text: _error!, gold: true),
          ]),
        ),
      ]),
      bottomNavigationBar: ActionBar(
        label: 'Save and quote',
        busy: _busy,
        onPressed: () => _save(quote: true),
        secondary: QuietButton(label: 'Save', onPressed: _busy ? null : () => _save(quote: false)),
      ),
    );
  }
}

/// A product field like Quote Maker's: pick from our list, or type in the same field.
class _PickOrType extends StatefulWidget {
  const _PickOrType({required this.controller, required this.label, required this.options, this.hint, this.onChanged, this.onPicked});

  final TextEditingController controller;
  final String label;
  final String? hint;
  final List<String> options;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onPicked;

  @override
  State<_PickOrType> createState() => _PickOrTypeState();
}

class _PickOrTypeState extends State<_PickOrType> {
  final _focus = FocusNode();
  double _width = 320;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: LayoutBuilder(builder: (context, box) {
        _width = box.maxWidth;
        return RawAutocomplete<String>(
          textEditingController: widget.controller,
          focusNode: _focus,
          optionsBuilder: (value) {
            final q = value.text.trim().toLowerCase();
            final all = widget.options;
            if (q.isEmpty) return all;
            final hits = [for (final o in all) if (o.toLowerCase().contains(q)) o];
            return hits.length == 1 && hits.first.toLowerCase() == q ? const <String>[] : hits;
          },
          onSelected: (o) => widget.onPicked?.call(o),
          fieldViewBuilder: (context, controller, focusNode, onSubmitted) => TextField(
            controller: controller,
            focusNode: focusNode,
            onChanged: widget.onChanged,
            onSubmitted: (_) => onSubmitted(),
            decoration: InputDecoration(
              labelText: widget.label,
              hintText: widget.hint,
              suffixIcon: widget.options.isEmpty ? null : const Icon(Icons.expand_more),
            ),
          ),
          optionsViewBuilder: (context, select, options) => Align(
            alignment: Alignment.topLeft,
            child: Material(
              elevation: 4,
              color: ArkaColors.card,
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: _width,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 260),
                  child: ListView(padding: EdgeInsets.zero, shrinkWrap: true, children: [
                    for (final o in options) ListTile(dense: true, title: Text(o), onTap: () => select(o)),
                    const ListTile(
                      dense: true,
                      title: Text('Not here? Type it in this field', style: TextStyle(color: ArkaColors.tint, fontWeight: FontWeight.w600)),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}
