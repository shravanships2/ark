// The quote maker's story (Build 17, solution section 20, design/new-look/quotemaker): Manoj Tiwari, Kamla Nagar,
// Torrent Power, 3 kW single phase, a bill of about Rs 3,200, with Aryan. His quote file is STG/Q/26-27/0124:
// option A, 3 kW on-grid (Waaree 580 W x 6, Deye 3 kW, HDG), sent on Tue 24 Nov; option B, 5 kW hybrid with a
// Deye 5.12 kWh battery, a draft. Today is Thu 26 Nov 2026, 4:10 pm. The product list is a small copy of the
// seeded one. Nothing here reaches the database.
import 'dart:typed_data';

import 'package:arka/core/clock.dart';
import 'package:arka/core/data/offline.dart' show OfflineCache, offlineCacheProvider;
import 'package:arka/modules/leads/leads_models.dart';
import 'package:arka/modules/leads/leads_repository.dart';
import 'package:arka/modules/quotes/quote_models.dart';
import 'package:arka/modules/quotes/quote_repository.dart';
import 'package:arka/modules/quotes/quote_send.dart';
import 'package:arka/modules/settings/settings_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:supabase_flutter/supabase_flutter.dart' show AuthClientOptions, SupabaseClient;

import 'leads_page_fakes.dart' show ist, rituLeadRow, rituStaff;

final DateTime manojNow = ist(11, 26, 16, 10);
const String manojId = 'manoj';

String _iso(DateTime t) => t.toUtc().toIso8601String();

ProductBrand _b(String id, String cat, String name, {double? years, double? power, bool def = false, bool retired = false, String? why}) =>
    ProductBrand(id: id, category: cat, name: name, warrantyYears: years, powerYears: power, isDefault: def, retired: retired, why: why);

Product _p(String id, String brand, String cat, String label, Map<String, dynamic> specs, {bool def = false, bool retired = false, double? years}) =>
    Product(id: id, brandId: brand, category: cat, label: label, specs: specs, isDefault: def, retired: retired, warrantyYears: years);

/// The product list: a small copy of the seeded one.
final ProductList demoProducts = ProductList(
  brands: [
    _b('b-waaree', 'panel', 'Waaree', years: 12, power: 30, def: true, why: 'India\'s biggest panel maker, DCR for the subsidy'),
    _b('b-premier', 'panel', 'Premier Energies', years: 12, power: 30),
    _b('b-adani', 'panel', 'Adani Solar', years: 12, power: 30),
    _b('b-avaada', 'panel', 'Avaada', years: 12, power: 30),
    _b('b-tata', 'panel', 'Tata Power Solar', years: 12, power: 30),
    _b('b-deye', 'inverter', 'Deye', years: 5, def: true),
    _b('b-growatt', 'inverter', 'Growatt', years: 5),
    _b('b-deyeb', 'battery', 'Deye', years: 5, def: true),
    _b('b-stg', 'structure', 'ST Green', years: 10, def: true),
    _b('b-havells', 'cable', 'Havells', def: true),
    _b('b-polycab', 'cable', 'Polycab'),
    _b('b-havellsbox', 'box', 'Havells', years: 2, def: true),
    _b('b-waareebox', 'box', 'Waaree', years: 2),
    _b('b-earth', 'earthing', 'ST Green', years: 10, def: true),
  ],
  products: [
    _p('p-w580', 'b-waaree', 'panel', '580 W TOPCon bifacial, DCR', {'watt': 580, 'cell': 'topcon', 'bifacial': true, 'dcr': true}, def: true),
    _p('p-w590', 'b-waaree', 'panel', '590 W TOPCon bifacial, DCR', {'watt': 590, 'cell': 'topcon', 'bifacial': true, 'dcr': true}),
    _p('p-w545', 'b-waaree', 'panel', '545 W Mono PERC, DCR', {'watt': 545, 'cell': 'mono_perc', 'dcr': true}),
    _p('p-w615', 'b-waaree', 'panel', '615 W TOPCon bifacial, non-DCR', {'watt': 615, 'cell': 'topcon', 'bifacial': true, 'dcr': false}, retired: true),
    _p('p-pr580', 'b-premier', 'panel', '580 W TOPCon, DCR', {'watt': 580, 'cell': 'topcon', 'dcr': true}),
    _p('p-pr550', 'b-premier', 'panel', '550 W Mono PERC, DCR', {'watt': 550, 'cell': 'mono_perc', 'dcr': true}),
    _p('p-ad545', 'b-adani', 'panel', '545 W Mono PERC, DCR', {'watt': 545, 'cell': 'mono_perc', 'dcr': true}),
    _p('p-av580', 'b-avaada', 'panel', '580 W TOPCon, non-DCR', {'watt': 580, 'cell': 'topcon', 'dcr': false}),
    _p('p-d3', 'b-deye', 'inverter', '3 kW on-grid, single phase', {'kw': 3, 'type': 'on_grid', 'phase': 'single', 'max_kw': 3.9}, def: true),
    _p('p-d5', 'b-deye', 'inverter', '5 kW on-grid, single phase', {'kw': 5, 'type': 'on_grid', 'phase': 'single', 'max_kw': 6.5}),
    _p('p-d5h', 'b-deye', 'inverter', '5 kW hybrid, single phase', {'kw': 5, 'type': 'hybrid', 'phase': 'single', 'max_kw': 6.5}),
    _p('p-g5', 'b-growatt', 'inverter', '5 kW on-grid, single phase', {'kw': 5, 'type': 'on_grid', 'phase': 'single'}),
    _p('p-db5', 'b-deyeb', 'battery', '5.12 kWh lithium (LFP)', {'kwh': 5.12, 'chem': 'lithium'}, def: true),
    _p('p-hdg', 'b-stg', 'structure', 'Hot-dip galvanised steel (HDG)', {'material': 'hdg', 'width_mm': 150, 'psg_ok': true}, def: true),
    _p('p-zam', 'b-stg', 'structure', 'ZAM coated steel', {'material': 'zam', 'width_mm': 150, 'psg_ok': true}),
    _p('p-hdc', 'b-havells', 'cable', 'DC cable, pure copper', {'kind': 'dc', 'copper': true}, def: true),
    _p('p-pac', 'b-polycab', 'cable', 'AC cable, pure copper', {'kind': 'ac', 'copper': true}),
    _p('p-box', 'b-havellsbox', 'box', 'ACDB and DCDB, with surge guards', {'box': 'both', 'surge': true}, def: true),
    _p('p-cu2', 'b-earth', 'earthing', 'Copper bonded rod, 2 m', {'rod': 'copper', 'length_m': 2}, def: true),
  ],
  kits: const [
    QuoteKit(id: 'k-og3', name: '3 kW on-grid: Waaree 580 W x 6, Deye 3 kW', systemType: 'on_grid', systemKw: 3, phase: 'single', parts: {
      'panel': {'product_id': 'p-w580', 'count': 6},
      'inverter': {'product_id': 'p-d3'},
      'structure': {'product_id': 'p-hdg'},
      'earthing': {'product_id': 'p-cu2', 'pits': 3},
      'cable': {'makes': ['Havells', 'Polycab']},
      'box': {'makes': ['Havells', 'Waaree']},
    }),
    QuoteKit(id: 'k-og4', name: '4 kW on-grid: Waaree 580 W x 7, Deye 5 kW', systemType: 'on_grid', systemKw: 4, phase: 'single', parts: {
      'panel': {'product_id': 'p-w580', 'count': 7},
      'inverter': {'product_id': 'p-d5'},
      'structure': {'product_id': 'p-hdg'},
      'earthing': {'product_id': 'p-cu2', 'pits': 3},
      'cable': {'makes': ['Havells', 'Polycab']},
      'box': {'makes': ['Havells', 'Waaree']},
    }),
    QuoteKit(id: 'k-og5', name: '5 kW on-grid: Waaree 580 W x 9, Deye 5 kW', systemType: 'on_grid', systemKw: 5, phase: 'single', parts: {
      'panel': {'product_id': 'p-w580', 'count': 9},
      'inverter': {'product_id': 'p-d5'},
      'structure': {'product_id': 'p-hdg'},
      'earthing': {'product_id': 'p-cu2', 'pits': 3},
      'cable': {'makes': ['Havells', 'Polycab']},
      'box': {'makes': ['Havells', 'Waaree']},
    }),
    QuoteKit(id: 'k-hy5', name: '5 kW hybrid: Waaree 580 W x 9, Deye 5 kW, Deye 5.12 kWh', systemType: 'hybrid', systemKw: 5, phase: 'single', parts: {
      'panel': {'product_id': 'p-w580', 'count': 9},
      'inverter': {'product_id': 'p-d5h'},
      'battery': {'product_id': 'p-db5', 'count': 1},
      'structure': {'product_id': 'p-hdg'},
      'earthing': {'product_id': 'p-cu2', 'pits': 3},
      'cable': {'makes': ['Havells', 'Polycab']},
      'box': {'makes': ['Havells', 'Waaree']},
    }),
  ],
);

Map<String, dynamic> _part(Product p, ProductBrand b, [Map<String, dynamic> extra = const {}]) =>
    {'product_id': p.id, 'brand': b.name, 'label': p.label, ...p.specs, ...extra};

Product _prod(String id) => demoProducts.product(id)!;
ProductBrand _brand(String id) => demoProducts.brandOf(_prod(id))!;

/// Option A's parts: 3 kW on-grid.
final Map<String, dynamic> partsA = {
  // the warranties copied with each part, as partOf copies them: the panels 12 and 30, Deye on-grid 10, hot-dip 15
  'panel': _part(_prod('p-w580'), _brand('p-w580'), {'count': 6, 'warranty_years': 12, 'power_years': 30}),
  'inverter': _part(_prod('p-d3'), _brand('p-d3'), {'auto': true, 'warranty_years': 10}),
  'structure': _part(_prod('p-hdg'), _brand('p-hdg'), {'height': '6x8', 'warranty_years': 15}),
  'cable': {'makes': ['Havells', 'Polycab'], 'sqmm': 4, 'scope': 'acdc'},
  'box': {'make': 'Havells'},
  'earthing': {'rod': 'copper', 'length_m': 2, 'pits': 3},
};

/// Option B's parts: 5 kW hybrid with one battery.
final Map<String, dynamic> partsB = {
  ...partsA,
  'panel': _part(_prod('p-w580'), _brand('p-w580'), {'count': 9, 'warranty_years': 12, 'power_years': 30}),
  'inverter': _part(_prod('p-d5h'), _brand('p-d5h'), {'auto': true, 'warranty_years': 5}),
  'battery': _part(_prod('p-db5'), _brand('p-db5'), {'count': 1, 'warranty_years': 5}),
};

Map<String, dynamic> manojLeadRow({String? fileNo = 'STG/Q/26-27/0124'}) => {
      ...rituLeadRow(),
      'id': manojId,
      'name': 'Manoj Tiwari',
      'phones': ['9811977701'],
      'second_contact_name': null,
      'second_contact_phone': null,
      'address': '22, Kamla Nagar, Agra 282005',
      'area': 'Kamla Nagar',
      'monthly_bill': 3200,
      'monthly_units': null,
      'sanctioned_kw': 3,
      'phase': 'single',
      'suggested_kw': 3,
      'stage': 'quote_sent',
      'stage_label': 'Quote sent',
      'quote_file_no': fileNo,
      'next_task_id': null,
      'next_step': 'Call Manoj Tiwari',
      'next_step_at': _iso(ist(11, 27, 11, 0)),
    };

RequirementLine _line(String id, String? letter, String type, double kw, Map<String, dynamic> parts, {double? price, String name = '', int version = 1}) =>
    RequirementLine.fromMap({
      'id': id,
      'lead_id': manojId,
      'version': version,
      'name': name,
      'letter': letter,
      'basis': 'measured',
      'made_how': 'visit',
      'made_by': 'aryan',
      'updated_by': 'aryan',
      'made_at': _iso(ist(11, 24, 12, 40)),
      'updated_at': _iso(ist(11, 26, 15, 52)),
      'active': true,
      'system_type': type,
      'system_kw': kw,
      'parts': parts,
      'price': price,
      'discount': 0,
      'terms': {'subsidy': 'auto'},
      'panel_brand': 'Waaree',
      'panel_watt': '580',
      'panel_count': parts['panel']?['count'],
      'pay_way': 'own_funds',
    });

final RequirementLine manojA = _line('rl-a', null, 'on_grid', 3, partsA, price: 191000, name: '3 kW on-grid');
final RequirementLine manojB = _line('rl-b', 'B', 'hybrid', 5, partsB, price: 452000, name: '5 kW hybrid, 5.12 kWh battery', version: 3);

final QuoteRow manojQuoteA = QuoteRow(
  id: 'q-a1',
  version: 1,
  status: 'sent',
  isEstimate: false,
  discount: 0,
  requirementChanged: false,
  lineId: 'rl-a',
  lineVersion: 1,
  quoteNo: 'STG/Q/26-27/0124',
  systemKw: 3,
  price: 191000,
  netCost: 191000,
  sentAt: ist(11, 24, 17, 10),
  sentBy: 'aryan',
  sentHow: 'whatsapp',
  madeBy: 'aryan',
  madeAt: ist(11, 24, 17, 5),
  validUntil: DateTime(2026, 12, 9),
  option: 'A',
  revision: 1,
  state: 'current',
  parts: partsA,
  terms: const {'subsidy': 'auto'},
  pdfKind: 'short',
);

/// Manoj's lead page: the two options and the sent quote of A. [lines] none shows the empty file.
LeadPage manojPage({List<RequirementLine>? lines, List<QuoteRow>? quotes, String? fileNo = 'STG/Q/26-27/0124'}) => LeadPage(
      lead: LeadRow.fromMap(manojLeadRow(fileNo: fileNo)),
      tasks: const [],
      visits: const [],
      checks: const [],
      lines: lines ?? [manojA, manojB],
      quotes: quotes ?? [manojQuoteA],
      timeline: const [],
      help: const [],
      helperIds: const [],
      jobs: const [],
    );

/// Settings, Quote Maker as the migration fills it.
const QuoteSettings demoQuoteSettings = QuoteSettings({
  'pdf': 'short',
  'numbers': {'prefix': 'STG/Q', 'digits': 4, 'next_fy': '26-27', 'next': 124},
  'payments': {'booking': 35, 'dispatch': 50, 'after': 15},
  'loan': {'bank': 70, 'own': 30},
  'earthing': {'rod': 'copper', 'length_m': 2, 'pits': 3},
  'generation': {'per_kwp_year': 1533},
});

const CompanyDetails demoCompany = CompanyDetails(
  name: 'ST Green Energy',
  address: 'Shop 4, Sanjay Place, Agra 282002',
  phone: '93190 12345, 93190 54321',
  email: 'hello@stgreenenergy.in',
  gstin: '09ABCDE1234F1Z5',
);

final List<TypedPart> demoTyped = [
  TypedPart(category: 'panel', typed: 'vikram 545 w', words: 'Vikram 545 W', times: 2, leads: 2, lastAt: ist(11, 25, 15, 0), lastBy: 'Aryan'),
  TypedPart(category: 'inverter', typed: 'deye 3kw', words: 'Deye 3kw', times: 1, leads: 1, lastAt: ist(11, 26, 11, 0), lastBy: 'Gaurav'),
];

/// One A4 page as a picture: white with a thin line, in place of the PDF pages (tests have no platform to draw them).
Uint8List blankPage() {
  final page = img.Image(width: 420, height: 594);
  img.fill(page, color: img.ColorRgb8(255, 255, 255));
  img.drawRect(page, x1: 0, y1: 0, x2: 419, y2: 593, color: img.ColorRgb8(221, 229, 221));
  img.fillRect(page, x1: 0, y1: 0, x2: 419, y2: 150, color: img.ColorRgb8(27, 94, 32));
  return Uint8List.fromList(img.encodePng(page));
}

/// The quote maker's calls, answered from Manoj's story: an option saves as it is, the quote of A is the one sent.
class FakeQuoteRepository extends QuoteRepository {
  // no token refresh: its timer would outlive the test
  FakeQuoteRepository() : super(SupabaseClient('https://example.invalid', 'screenshots', authOptions: const AuthClientOptions(autoRefreshToken: false)));

  @override
  Future<RequirementLine> saveOption(String lead, Map<String, dynamic> data, {String? line, String how = 'office', String? copyOf}) async =>
      RequirementLine.fromMap({...(line == 'rl-b' ? manojB.raw : manojA.raw), ...data, 'id': line ?? 'rl-new', 'letter': line == null ? 'C' : null});

  @override
  Future<QuoteRow> issue(String line, {String? note}) async => manojQuoteA;
}

/// No draft kept on this phone: the quote screen reads it at once (a real file read never ends inside a test's clock).
class _NoKeptDraft extends OfflineCache {
  @override
  Future<({Object? data, DateTime at})?> get(String key) async => null;

  @override
  Future<void> put(String key, Object? json) async {}
}

/// The team's phones, for the contact on a quote.
const Map<String, String?> demoStaffPhones = {'shravan': '97626 69500', 'anjali': '97626 69501', 'aryan': '93190 11122', 'gaurav': null};

/// The quote maker's providers with Manoj's story.
List<Override> quoteOverrides({LeadPage? page, Set<String>? rights}) => [
      leadPageProvider(manojId).overrideWith((ref) async => page ?? manojPage()),
      leadStaffProvider.overrideWith((ref) async => rituStaff),
      productListProvider.overrideWith((ref) async => demoProducts),
      quoteSettingsProvider.overrideWith((ref) async => demoQuoteSettings),
      quoteSalesBitsProvider.overrideWith((ref) async => (due: const QuoteDue(), validDays: 15, company: demoCompany)),
      typedPartsProvider.overrideWith((ref) async => demoTyped),
      quoteDueTimesProvider.overrideWith((ref) async => {
            'today': _iso(ist(11, 26, 19, 0)),
            'tomorrow': _iso(ist(11, 27, 12, 0)),
            'own_default': _iso(ist(11, 26, 19, 0)),
            'office': [
              {'hours': 24, 'at': _iso(ist(11, 27, 16, 10))},
              {'hours': 6, 'at': _iso(ist(11, 27, 13, 10))},
              {'hours': 2, 'at': _iso(ist(11, 26, 18, 10))},
            ],
          }),
      staffContactProvider.overrideWith((ref, id) async => (name: 'Aryan Sharma', phone: '93190 11122')),
      staffPhonesProvider.overrideWith((ref) async => demoStaffPhones),
      offlineCacheProvider.overrideWithValue(_NoKeptDraft()),
      quotePdfPagesProvider.overrideWithValue((bytes) async => [blankPage(), blankPage(), blankPage()]),
      quoteRepositoryProvider.overrideWithValue(FakeQuoteRepository()),
      clockProvider.overrideWithValue(() => manojNow),
    ];
