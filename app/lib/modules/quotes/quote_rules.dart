import 'dart:math' as math;

import '../leads/leads_models.dart' show LeadRow, QuoteRow;
import 'quote_engine.dart';
import 'quote_models.dart';
import 'quote_words.dart';

/// Arka's rules for the quote screen (docs/leads-visits-quotes.md, section 20, "Seven rules that make it quick";
/// request R53: no part is left to the office). What Arka works out says Auto on the screen; a person can set it
/// by hand, and one tap gives it back to Arka.

/// A part as the quote keeps it: a copy of the model as it was picked, so a later change to the list never
/// changes a quote already made.
Map<String, dynamic> partOf(Product p, ProductList list, {Map<String, dynamic> extra = const {}}) {
  final years = list.warrantyOf(p), power = list.powerYearsOf(p);
  return {
    'product_id': p.id,
    'brand': list.brandName(p),
    'label': p.label,
    for (final e in p.specs.entries)
      if (e.key != 'spec') e.key: e.value,
    if (years != null) 'warranty_years': years,
    if (power != null) 'power_years': power,
    ...extra,
  };
}

/// The panels for a size: enough of them to reach it.
int panelCount(double kw, int watt) => watt <= 0 ? 0 : (kw * 1000 / watt - 1e-9).ceil();

/// The cable's size by the phase and the kW (Bharat, request R46): 4 sq mm on single phase up to 5 kW, 6 on three
/// phase from 5 kW, 10 from 10 kW.
int cableSqmm(double kw, String? phase) {
  if (kw >= 10) return 10;
  if (phase == 'three' && kw >= 5) return 6;
  return 4;
}

/// The inverter for the size, the type and the phase: the default make (Deye) unless the quote names another; the
/// smallest model at or above the size, else the biggest below it.
Product? pickInverter(ProductList list, {required String type, required double kw, String? phase, String? brandId}) {
  final brand = brandId ?? list.defaultBrand('inverter')?.id;
  List<Product> fits(String? b) => [
        for (final p in list.productsOf('inverter', brandId: b))
          if (p.type == type && (phase == null || p.phase == null || p.phase == phase)) p
      ];
  var c = fits(brand);
  if (c.isEmpty) c = fits(null);
  if (c.isEmpty) return null;
  c.sort((a, b) => (a.kw ?? 0).compareTo(b.kw ?? 0));
  for (final p in c) {
    if ((p.kw ?? 0) >= kw - 0.01) return p;
  }
  return c.last;
}

/// The inverters offered in the picker, best fit first: the type and phase, the closest size first.
List<Product> inverterFits(ProductList list, {required String type, required double? kw, String? phase, String? brandId, bool all = false}) {
  final c = [
    for (final p in list.productsOf('inverter', brandId: brandId))
      if (all || (p.type == type && (phase == null || p.phase == null || p.phase == phase))) p
  ];
  if (kw != null) c.sort((a, b) => ((a.kw ?? 0) - kw).abs().compareTo(((b.kw ?? 0) - kw).abs()));
  return c;
}

/// The default height of the structure (Quote Maker: 6 x 8 ft).
const defaultHeight = '6x8';

/// Fills what Arka works out: the parts a kit or a size leaves empty, the inverter (Auto), the panel count (Auto),
/// the cable size (Auto), the earthing from Settings, and no battery on on-grid. Changes [d] in place.
void fillAuto(QuoteDraft d, ProductList list, {String? phase, QuoteSettings settings = const QuoteSettings({})}) {
  final kw = d.systemKw;
  final type = d.systemType;
  // the panels: the default model when none is picked; the count follows the size while it is Auto
  var panel = d.part('panel');
  if (panel == null) {
    final p = list.defaultProduct('panel');
    if (p != null) panel = partOf(p, list, extra: {'count_auto': true});
  }
  if (panel != null) {
    final watt = (panel['watt'] as num?)?.toInt();
    if (kw != null && watt != null && panel['count_auto'] != false && panel['typed'] != true) panel['count'] = panelCount(kw, watt);
    d.parts['panel'] = panel;
  }
  // the inverter: Arka's pick while it is Auto, of the make the quote has (the default make otherwise)
  final inv = d.part('inverter');
  if (kw != null && (inv == null || (inv['auto'] != false && inv['typed'] != true))) {
    final keepBrand = inv == null ? null : list.productsOf('inverter').where((p) => p.id == inv['product_id']).map((p) => p.brandId).firstOrNull;
    final p = pickInverter(list, type: type == 'off_grid' ? 'on_grid' : type, kw: kw, phase: phase, brandId: keepBrand);
    if (p != null) d.parts['inverter'] = partOf(p, list, extra: {'auto': true});
  }
  // the battery: on hybrid only
  if (type == 'hybrid') {
    if (d.part('battery') == null) {
      final b = list.defaultProduct('battery') ?? (list.productsOf('battery').isEmpty ? null : list.productsOf('battery').first);
      if (b != null) d.parts['battery'] = partOf(b, list, extra: {'count': 1});
    }
  } else {
    d.parts.remove('battery');
  }
  // the structure
  if (d.part('structure') == null) {
    final s = list.defaultProduct('structure');
    if (s != null) d.parts['structure'] = partOf(s, list, extra: {'height': defaultHeight, 'mounting': 'standard'});
  }
  // the cables: the makes of the list (Havells or Polycab), the size by the phase and the kW
  final cable = d.part('cable') ?? {'makes': [for (final b in list.brandsOf('cable')) b.name], 'scope': 'acdc'};
  if (kw != null && cable['sqmm_auto'] != false) {
    cable['sqmm'] = cableSqmm(kw, phase);
    cable['sqmm_auto'] = true;
  }
  d.parts['cable'] = cable;
  // the boxes: one make (note 127), the list's default make; a quote that named two keeps the default among them, or
  // the first
  final box = d.part('box');
  final boxDefault = list.defaultBrand('box')?.name;
  if (box == null) {
    d.parts['box'] = {if (boxDefault != null) 'make': boxDefault};
  } else if (box['make'] == null && box['makes'] is List && (box['makes'] as List).isNotEmpty) {
    final makes = [for (final m in box['makes'] as List) m.toString()];
    box
      ..['make'] = makes.contains(boxDefault) ? boxDefault : makes.first
      ..remove('makes');
    d.parts['box'] = box;
  }
  // the earthing: the rod, its length and the pits from Settings, done by the Boghi process
  if (d.part('earthing') == null) {
    final match = list.productsOf('earthing').where((p) => p.rod == settings.earthRod && (p.lengthM ?? 0) == settings.earthLength).firstOrNull
        ?? list.defaultProduct('earthing');
    d.parts['earthing'] = {
      if (match != null) 'product_id': match.id,
      'rod': match?.rod ?? settings.earthRod,
      'length_m': match?.lengthM ?? settings.earthLength,
      'pits': settings.earthPits,
    };
  }
}

/// A kit's parts in the quote: each model copied from the list, the counts kept, then the rest filled.
void applyKit(QuoteDraft d, QuoteKit k, ProductList list, {String? phase, QuoteSettings settings = const QuoteSettings({})}) {
  d.kitId = k.id;
  d.systemType = k.systemType;
  d.systemKw = k.systemKw;
  final parts = <String, dynamic>{};
  for (final key in ['panel', 'inverter', 'battery', 'structure']) {
    final src = k.parts[key];
    if (src is! Map) continue;
    final p = list.product(src['product_id'] as String?);
    if (p == null) continue;
    parts[key] = partOf(p, list, extra: {
      if (key == 'panel') 'count': src['count'] ?? panelCount(k.systemKw, p.watt ?? 0),
      if (key == 'panel') 'count_auto': src['count'] == null,
      if (key == 'inverter') 'auto': false,
      if (key == 'battery') 'count': src['count'] ?? 1,
      if (key == 'structure') 'height': defaultHeight,
      if (key == 'structure') 'mounting': 'standard',
    });
  }
  final earth = k.parts['earthing'];
  if (earth is Map) {
    final p = list.product(earth['product_id'] as String?);
    parts['earthing'] = {
      if (p != null) 'product_id': p.id,
      'rod': p?.rod ?? settings.earthRod,
      'length_m': p?.lengthM ?? settings.earthLength,
      'pits': earth['pits'] ?? settings.earthPits,
    };
  }
  for (final key in ['cable', 'box']) {
    final src = k.parts[key];
    if (src is Map) parts[key] = Map<String, dynamic>.from(src);
  }
  final keepExtras = d.parts['extras'];
  d.parts = parts;
  if (keepExtras != null) d.parts['extras'] = keepExtras;
  fillAuto(d, list, phase: phase, settings: settings);
}

/// Whether the quote takes the subsidy: a home quote with DCR panels, unless switched off for it. A commercial site
/// never does (note 129).
bool subsidyOn(QuoteDraft d) =>
    d.terms['subsidy'] != 'none' && d.part('panel')?['dcr'] != false && d.systemType != 'off_grid' && d.segment != 'commercial';

/// The segment a new quote starts with (note 117): commercial when the bill's connection says so.
String segmentFor(LeadRow lead) =>
    RegExp(r'commercial|non.?domestic|lmv.?2\b', caseSensitive: false).hasMatch(lead.connectionType ?? '') ? 'commercial' : 'residential';

/// The front page a quote prints (note 126): as set on this quote, else Settings.
String frontOf(QuoteDraft d, QuoteSettings s) {
  final f = d.terms['front'];
  return f == 'a' || f == 'c' ? f as String : s.front;
}

/// The pages a quote of [kind] prints, in their order (notes 111 and 114): as set on this quote, else Settings.
List<String> pagesOf(QuoteDraft d, QuoteSettings s, String kind) {
  final own = d.terms['pages'];
  return own is Map && own[kind] is List ? cleanPages(kind, own[kind]) : s.pages(kind);
}

/// What the check line names as still to do, in the order of the screen.
List<String> missing(QuoteDraft d) => [
      if (d.systemKw == null) 'size',
      if (d.part('panel') == null || ((d.part('panel')?['count'] as num?) ?? 0) <= 0) 'panels',
      if (d.part('inverter') == null) 'inverter',
      if (d.isHybrid && d.part('battery') == null) 'battery',
      if ((d.price ?? 0) <= 0) 'price',
    ];

/// Warnings that never block (rule 7).
List<String> warnings(QuoteDraft d, {double? sanctionedKw}) {
  final out = <String>[];
  final panel = d.part('panel');
  if (panel != null && panel['dcr'] == false && d.terms['subsidy'] != 'none') out.add('Non-DCR panels: no subsidy on this quote');
  final st = d.part('structure');
  if (st != null && st['material'] == 'pregi' && subsidyOn(d)) out.add('Pre-GI is not on the PM Surya Ghar list');
  final inv = (d.part('inverter')?['kw'] as num?)?.toDouble();
  if (inv != null && sanctionedKw != null && sanctionedKw > 0 && inv > sanctionedKw) {
    out.add('${kwText(inv)} kW on a ${kwText(sanctionedKw)} kW connection: load enhancement added');
  }
  final typed = [for (final k in quotePartOrder) if (d.part(k)?['typed'] == true) partName(k)];
  if (typed.isNotEmpty) out.add('Not in our list: ${typed.join(', ')}');
  return out;
}

/// The name Arka gives an option: "5 kW hybrid, 5.12 kWh battery" (as the database names it).
String optionName(QuoteDraft d) {
  final size = d.systemKw == null ? '' : '${kwText(d.systemKw!)} kW ';
  final b = d.part('battery');
  final kwh = b == null ? null : ((b['kwh'] as num?) ?? 0) * ((b['count'] as num?) ?? 1);
  return '$size${systemTypeLower(d.systemType)}${kwh != null && kwh > 0 && d.isHybrid ? ', ${kwText(kwh)} kWh battery' : ''}';
}

/// The file's own number: 0124 from STG/Q/26-27/0124.
String fileShort(String? fileNo) => fileNo == null ? '' : fileNo.split('/').last;

/// A quote's number in the app: short, "0124-B", with Rev 2 when it is one.
String quoteShort(String? fileNo, String? letter, {int revision = 1}) {
  final f = fileShort(fileNo);
  if (f.isEmpty) return 'Draft';
  return '$f${letter == null ? '' : '-$letter'}${revision > 1 ? ' Rev $revision' : ''}';
}

/// A full number's short form: "STG/Q/26-27/0124-B Rev 2" to "0124-B Rev 2".
String quoteNoShort(String? quoteNo) => quoteNo == null ? 'Draft' : quoteNo.split('/').last;

/// The PDF's file name: "ST Green Quote 0124-B, Manoj Tiwari, 5 kW hybrid.pdf" (a file name cannot hold a slash).
String pdfFileName(String? quoteNo, String customer, String option) {
  String clean(String s) => s.replaceAll(RegExp(r'[\\/:*?"<>|]+'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  return '${clean('ST Green Quote ${quoteNoShort(quoteNo)}, $customer, $option')}.pdf';
}

/// A WhatsApp message with its blanks filled: {name}, {quote_no} and the rest; a blank with no value goes.
String fillMessage(String template, Map<String, String?> values) =>
    template.replaceAllMapped(RegExp(r'\{([a-z_]+)\}'), (m) => values[m[1]] ?? '').replaceAll(RegExp(r' {2,}'), ' ');

/// The figures of a draft, by Quote Maker's engine, for the PDF and the screen.
QuoteFigures figuresOf(QuoteDraft d, {double? monthlyUnits, double? monthlyBill, double? sanctionedKw, QuoteSettings settings = const QuoteSettings({})}) {
  final panel = d.part('panel');
  final count = (panel?['count'] as num?)?.toInt() ?? 0;
  final watt = (panel?['watt'] as num?)?.toInt() ?? 0;
  final custom = d.terms['subsidy'] == 'custom';
  return QuoteEngine.work(
    panels: count,
    panelWatt: watt,
    systemKw: d.systemKw ?? (count * watt / 1000),
    price: d.price ?? 0,
    discount: math.min(d.discount ?? 0, d.price ?? 0),
    monthlyUnits: monthlyUnits,
    monthlyBill: monthlyBill,
    sanctionedKw: sanctionedKw,
    inverterKw: (d.part('inverter')?['kw'] as num?)?.toDouble(),
    subsidyOn: subsidyOn(d),
    subsidyCentral: custom ? (d.terms['central'] as num?)?.toInt() : null,
    subsidyState: custom ? (d.terms['state'] as num?)?.toInt() : null,
    subsidyAmounts: {
      for (final k in ['central_1kw', 'central_2kw', 'central_3kw', 'state_1kw', 'state_2kw'])
        k: settings.subsidy(k, const {'central_1kw': 30000, 'central_2kw': 60000, 'central_3kw': 78000, 'state_1kw': 15000, 'state_2kw': 30000}[k]!),
    },
    perKwpYear: settings.perKwpYear,
    payments: settings.payments,
    loan: d.payWay == 'bank_loan',
    loanSplit: settings.loan,
  );
}

/// The warranty years the quote prints for a part: as changed on this quote, else the model's.
double? warrantyYears(QuoteDraft d, String part, {bool power = false}) {
  final w = d.terms['warranty'];
  final key = power ? '${part}_power' : part;
  if (w is Map && w[key] is num) return (w[key] as num).toDouble();
  final p = d.part(part);
  if (p == null) return null;
  final v = p[power ? 'power_years' : 'warranty_years'];
  return v is num ? v.toDouble() : null;
}

/// The bold line and the line under it of a part, as the short PDF's table writes it ("6 x Waaree 580 W" over
/// "TOPCon cells, DCR"), and the screen's rows too.
(String, String) partLines(QuoteDraft d, String key, {String? phase}) {
  final p = d.part(key);
  if (d.leftOut.contains(key)) return ('By the customer', 'Not in this quote');
  if (p == null) {
    return switch (key) {
      'battery' => ('Not picked yet', 'Pick a battery'),
      _ => ('Not picked yet', 'Tap to pick'),
    };
  }
  if (p['typed'] == true) {
    final count = p['count'];
    return ('${count is num && count > 1 ? '$count x ' : ''}${p['text'] ?? ''}', 'Not in our list');
  }
  switch (key) {
    case 'panel':
      final dcr = p['dcr'] == true ? 'DCR' : (p['dcr'] == false ? 'non-DCR' : '');
      final cell = cellWord(p['cell'] as String?);
      return (
        '${p['count'] ?? 0} x ${p['brand']} ${p['watt']} W',
        [if (cell.isNotEmpty) '$cell cells', if (p['bifacial'] == true) 'bifacial', if (dcr.isNotEmpty) dcr].join(', ')
      );
    case 'inverter':
      return ('${p['brand']} ${kwText((p['kw'] as num?) ?? 0)} kW', '${inverterTypeWord(p['type'] as String?)}, ${phaseWord((p['phase'] as String?) ?? phase)}');
    case 'battery':
      final count = ((p['count'] as num?) ?? 1).toInt();
      final kwh = ((p['kwh'] as num?) ?? 0) * count;
      return ('${p['brand']} ${kwText(kwh)} kWh', '${chemWord(p['chem'] as String?)}${count > 1 ? ', $count batteries' : ''}');
    case 'structure':
      final width = p['width_mm'];
      final legs = legsWord(p['height'] as String?);
      return (
        '${materialLong(p['material'] as String?)}${p['mounting'] == 'elevated' ? ', raised' : ''}',
        [if (width != null) 'Width $width mm', if (legs.isNotEmpty) 'legs $legs'].join(', ')
      );
    case 'cable':
      // ST Green fits both makes of cable, so the quote says "Havells and Polycab" (27 Nov, request R56)
      final makes = (p['makes'] as List?)?.join(' and ') ?? '';
      if (p['scope'] == 'none') return ('By the customer', 'Wiring not in this quote');
      final qty = cableQty(p);
      return ('${p['sqmm'] ?? 4} sq mm pure copper', '${scopeWord(p['scope'] as String?)}, $makes${qty == 'As needed' ? '' : ', $qty'}');
    case 'box':
      final make = boxMake(p);
      return (make.isEmpty ? 'ACDB & DCDB' : make, 'Breakers and surge guards');
    case 'earthing':
      return ('${p['pits'] ?? 3} ${rodWord(p['rod'] as String?)} pits', '${kwText((p['length_m'] as num?) ?? 2)} m rods, with a lightning arrester');
  }
  return (p['label']?.toString() ?? '', '');
}

/// The make of the ACDB & DCDB on a quote (note 127): one make; a quote made before names its makes with "or".
String boxMake(Map<String, dynamic>? p) {
  final make = p?['make'];
  if (make is String && make.isNotEmpty) return make;
  final makes = p?['makes'];
  return makes is List ? makes.join(' or ') : '';
}

/// The cables' quantity (note 128): the lengths typed, AC then DC, or As needed.
String cableQty(Map<String, dynamic>? p) {
  final scope = (p?['scope'] as String?) ?? 'acdc';
  String? m(String k) {
    final v = p?[k];
    return v is num && v > 0 ? '${kwText(v)} m' : null;
  }

  final ac = scope == 'dc' ? null : m('ac_m'), dc = scope == 'ac' ? null : m('dc_m');
  if (ac != null && dc != null) return '$ac, $dc';
  if (scope == 'acdc' && ac != null) return '$ac AC';
  if (scope == 'acdc' && dc != null) return '$dc DC';
  return ac ?? dc ?? 'As needed';
}

/// The make of a structure on the PDF: JSW for ZAM and hot-dip, what ST Green fits (request R74); else its make in
/// the list, or its material.
String structureMake(Map<String, dynamic>? p) {
  final m = p?['material'] as String?;
  if (m == 'zam' || m == 'hdg') return 'JSW';
  final b = (p?['brand'] as String?)?.trim() ?? '';
  return b.isNotEmpty && b != 'ST Green' ? b : materialShort(m);
}

/// One row of the short quote's table: the part, its make, its specification, its quantity.
typedef SimpleRow = (String part, String make, String spec, String qty);

/// The parts in the order of the short quote's table: what makes the power, then what holds and joins it.
const simplePartOrder = ['panel', 'inverter', 'battery', 'structure', 'cable', 'box', 'earthing'];

/// The rows of the short quote's table (design/new-look/quote/simple; note 109), in [simplePartOrder]. Only parts:
/// the paperwork is in the steps. The make is the material where a part has none (the earthing's rod).
List<SimpleRow> simpleRows(QuoteDraft d, {String? phase}) {
  final rows = <SimpleRow>[];
  int n(Object? v, [int or = 1]) => v is num ? v.toInt() : or;
  for (final key in simplePartOrder) {
    if (key == 'battery' && !d.isHybrid) continue;
    final p = d.part(key);
    final name = partName(key);
    if (d.leftOut.contains(key) || (key == 'cable' && p?['scope'] == 'none')) {
      rows.add((name, '', 'By the customer', ''));
      continue;
    }
    if (p == null) continue;
    if (p['typed'] == true) {
      rows.add((name, '${p['text'] ?? ''}', '', '${n(p['count'])}'));
      continue;
    }
    switch (key) {
      case 'panel':
        final cell = cellWord(p['cell'] as String?);
        final dcr = p['dcr'] == true ? 'DCR' : (p['dcr'] == false ? 'non-DCR' : '');
        rows.add((
          name,
          '${p['brand'] ?? ''}',
          ['${p['watt'] ?? ''} W', if (cell.isNotEmpty) '$cell${p['bifacial'] == true ? ' bifacial' : ''}', if (dcr.isNotEmpty) dcr].join(', '),
          '${n(p['count'], 0)}',
        ));
      case 'inverter':
        final ph = (p['phase'] as String?) ?? phase;
        final type = inverterTypeWord(p['type'] as String?).toLowerCase();
        rows.add((name, '${p['brand'] ?? ''}', ['${kwText((p['kw'] as num?) ?? 0)} kW${type.isEmpty ? '' : ' $type'}', if (ph != null) phaseWord(ph)].join(', '), '${n(p['count'])}'));
      case 'battery':
        final chem = chemWord(p['chem'] as String?);
        rows.add((name, '${p['brand'] ?? ''}', ['${kwText((p['kwh'] as num?) ?? 0)} kWh', if (chem.isNotEmpty) chem].join(', '), '${n(p['count'])}'));
      case 'structure':
        final width = p['width_mm'];
        final h = p['height'] as String?;
        final legs = h == 'custom' ? 'legs as measured' : (legsWord(h).isEmpty ? '' : 'legs ${legsWord(h)}');
        rows.add((
          name,
          structureMake(p),
          [materialLong(p['material'] as String?), if (p['mounting'] == 'elevated') 'raised', if (width != null) '$width mm wide', if (legs.isNotEmpty) legs].join(', '),
          '1 set',
        ));
      case 'cable':
        rows.add((name, (p['makes'] as List?)?.join(' and ') ?? '', '${p['sqmm'] ?? 4} sq mm pure copper, ${scopeWord(p['scope'] as String?)}', cableQty(p)));
      case 'box':
        rows.add((name, boxMake(p), 'Breakers and surge protection', '1 each'));
      case 'earthing':
        final pits = n(p['pits'], 3);
        rows.add((name, rodWordCap(p['rod'] as String?), '${kwText((p['length_m'] as num?) ?? 2)} m rods, lightning arrester', '$pits ${pits == 1 ? 'pit' : 'pits'}'));
    }
  }
  for (final e in d.extras) {
    final count = (e['count'] as num?) ?? 1;
    final brand = e['typed'] == true ? '' : ((e['brand'] as String?) ?? '');
    final unit = switch (e['unit']) { 'm' => ' m', 'set' => count == 1 ? ' set' : ' sets', _ => '' };
    rows.add(('Extra', brand == 'ST Green' ? '' : brand, '${e['typed'] == true ? e['text'] ?? '' : e['label'] ?? ''}', '${kwText(count)}$unit'));
  }
  return rows;
}

/// The warranties the short quote prints (design/new-look/quote/simple): the panels' two, the inverter's, and the
/// structure's where it has one (JSW ZAM 25 years; hot-dip 15 for now, request R86).
List<(String, double)> simpleWarranties(QuoteDraft d) {
  final structure = switch (d.part('structure')?['material']) { 'zam' => 'JSW ZAM structure', 'hdg' => 'JSW hot-dip structure', _ => 'Structure' };
  return [
    for (final (what, part, power) in [('Panel performance', 'panel', true), ('Panel product', 'panel', false), ('Inverter', 'inverter', false), (structure, 'structure', false)])
      if (!d.leftOut.contains(part) && (warrantyYears(d, part, power: power) ?? 0) > 0) (what, warrantyYears(d, part, power: power)!),
  ];
}

/// Which WhatsApp text goes with a quote (request R55): the first quote to the customer gets Quote Maker's caption
/// (new); after that a changed quote says what changed (revised), another option says it is one more (option), and
/// a quote that already went says it is sent again (again).
String messageKind(QuoteRow quote, List<QuoteRow> all) {
  if (quote.status == 'sent' || quote.status == 'booked' || quote.sentAt != null) return 'again';
  if ((quote.revision ?? 1) > 1) return 'revised';
  final sentBefore = all.any((q) => q.id != quote.id && (q.sentAt != null || q.status == 'sent' || q.status == 'booked'));
  return sentBefore ? 'option' : 'new';
}
