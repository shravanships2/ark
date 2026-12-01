import '../leads/leads_models.dart' show readBool, readInt, readMoment, readNum, readText;

/// The quote maker's data (Build 17, docs/build-17.md; supabase/SCHEMA.md, "Build 17").

/// A make of the product list (product_brands).
class ProductBrand {
  const ProductBrand({
    required this.id,
    required this.category,
    required this.name,
    this.why,
    this.warrantyYears,
    this.powerYears,
    this.isDefault = false,
    this.retired = false,
    this.position = 0,
  });

  factory ProductBrand.fromMap(Map<String, dynamic> m) => ProductBrand(
        id: m['id'] as String,
        category: readText(m['category']) ?? 'extra',
        name: readText(m['name']) ?? '',
        why: readText(m['why']),
        warrantyYears: readNum(m['warranty_years']),
        powerYears: readNum(m['power_years']),
        isDefault: m['is_default'] == true,
        retired: m['retired'] == true,
        position: readInt(m['position']) ?? 0,
      );

  final String id;
  final String category;
  final String name;
  final String? why;
  final double? warrantyYears;
  final double? powerYears;
  final bool isDefault;
  final bool retired;
  final int position;
}

/// A model of the product list (products): its specs are what the category asks.
class Product {
  const Product({
    required this.id,
    required this.brandId,
    required this.category,
    required this.label,
    this.specs = const {},
    this.warrantyYears,
    this.powerYears,
    this.isDefault = false,
    this.retired = false,
    this.position = 0,
  });

  factory Product.fromMap(Map<String, dynamic> m) => Product(
        id: m['id'] as String,
        brandId: m['brand_id'] as String,
        category: readText(m['category']) ?? 'extra',
        label: readText(m['label']) ?? '',
        specs: m['specs'] is Map ? Map<String, dynamic>.from(m['specs'] as Map) : const {},
        warrantyYears: readNum(m['warranty_years']),
        powerYears: readNum(m['power_years']),
        isDefault: m['is_default'] == true,
        retired: m['retired'] == true,
        position: readInt(m['position']) ?? 0,
      );

  final String id;
  final String brandId;
  final String category;
  final String label;
  final Map<String, dynamic> specs;
  final double? warrantyYears;
  final double? powerYears;
  final bool isDefault;
  final bool retired;
  final int position;

  double? number(String key) => readNum(specs[key]);
  String? text(String key) => readText(specs[key]);
  bool? flag(String key) => readBool(specs[key]);

  int? get watt => number('watt')?.round();
  double? get kw => number('kw');
  String? get type => text('type');
  String? get phase => text('phase');
  double? get kwh => number('kwh');
  String? get chem => text('chem');
  String? get material => text('material');
  int? get widthMm => number('width_mm')?.round();
  String? get rod => text('rod');
  double? get lengthM => number('length_m');
}

/// A kit: one tap fills every part of a quote of its size and type.
class QuoteKit {
  const QuoteKit({
    required this.id,
    required this.name,
    required this.systemType,
    required this.systemKw,
    this.phase,
    this.parts = const {},
    this.retired = false,
    this.position = 0,
  });

  factory QuoteKit.fromMap(Map<String, dynamic> m) => QuoteKit(
        id: m['id'] as String,
        name: readText(m['name']) ?? '',
        systemType: readText(m['system_type']) ?? 'on_grid',
        systemKw: readNum(m['system_kw']) ?? 0,
        phase: readText(m['phase']),
        parts: m['parts'] is Map ? Map<String, dynamic>.from(m['parts'] as Map) : const {},
        retired: m['retired'] == true,
        position: readInt(m['position']) ?? 0,
      );

  final String id;
  final String name;
  final String systemType;
  final double systemKw;
  final String? phase;
  final Map<String, dynamic> parts;
  final bool retired;
  final int position;

  /// The kit's name without its size and type: "Waaree 580 W x 6, Deye 3 kW".
  String get line {
    final i = name.indexOf(': ');
    return i < 0 ? name : name.substring(i + 2);
  }
}

/// The whole product list, with what the screens look up.
class ProductList {
  ProductList({required this.brands, required this.products, required this.kits}) {
    for (final b in brands) {
      _brands[b.id] = b;
    }
    for (final p in products) {
      _products[p.id] = p;
    }
  }

  static final empty = ProductList(brands: const [], products: const [], kits: const []);

  final List<ProductBrand> brands;
  final List<Product> products;
  final List<QuoteKit> kits;
  final _brands = <String, ProductBrand>{};
  final _products = <String, Product>{};

  ProductBrand? brand(String? id) => id == null ? null : _brands[id];
  Product? product(String? id) => id == null ? null : _products[id];
  ProductBrand? brandOf(Product p) => _brands[p.brandId];
  String brandName(Product p) => _brands[p.brandId]?.name ?? '';

  /// The makes of a category in their order, retired ones left out unless asked.
  List<ProductBrand> brandsOf(String category, {bool retired = false}) =>
      [for (final b in brands) if (b.category == category && (retired || !b.retired)) b]
        ..sort((a, b) => a.isDefault != b.isDefault ? (a.isDefault ? -1 : 1) : a.position.compareTo(b.position));

  List<Product> productsOf(String category, {String? brandId, bool retired = false}) => [
        for (final p in products)
          if (p.category == category && (brandId == null || p.brandId == brandId) && (retired || (!p.retired && !(brand(p.brandId)?.retired ?? false)))) p
      ]..sort((a, b) {
          final ba = brand(a.brandId)?.position ?? 0, bb = brand(b.brandId)?.position ?? 0;
          return ba != bb ? ba.compareTo(bb) : a.position.compareTo(b.position);
        });

  ProductBrand? defaultBrand(String category) {
    for (final b in brandsOf(category)) {
      if (b.isDefault) return b;
    }
    final all = brandsOf(category);
    return all.isEmpty ? null : all.first;
  }

  Product? defaultProduct(String category) {
    for (final p in productsOf(category)) {
      if (p.isDefault) return p;
    }
    return null;
  }

  List<QuoteKit> kitsFor(String type, double kw, {String? phase}) => [
        for (final k in kits)
          if (!k.retired && k.systemType == type && (k.systemKw - kw).abs() < 0.01 && (k.phase == null || phase == null || k.phase == phase)) k
      ]..sort((a, b) => a.position.compareTo(b.position));

  /// The sizes there are kits for, of a type: the size chips.
  List<double> kitSizes(String type, {String? phase}) {
    final s = <double>{for (final k in kits) if (!k.retired && k.systemType == type && (k.phase == null || phase == null || k.phase == phase)) k.systemKw};
    return s.toList()..sort();
  }

  /// A model's warranty: its own years, else its make's.
  double? warrantyOf(Product p) => p.warrantyYears ?? brand(p.brandId)?.warrantyYears;
  double? powerYearsOf(Product p) => p.powerYears ?? brand(p.brandId)?.powerYears;
}

/// A part typed in quotes, not in the list (product_typed_list).
class TypedPart {
  const TypedPart({required this.category, required this.typed, required this.words, required this.times, required this.leads, this.lastAt, this.lastBy});

  factory TypedPart.fromMap(Map<String, dynamic> m) => TypedPart(
        category: readText(m['category']) ?? 'extra',
        typed: readText(m['typed']) ?? '',
        words: readText(m['words']) ?? '',
        times: readInt(m['times']) ?? 0,
        leads: readInt(m['leads']) ?? 0,
        lastAt: readMoment(m['last_at']),
        lastBy: readText(m['last_by']),
      );

  final String category;
  final String typed;
  final String words;
  final int times;
  final int leads;
  final DateTime? lastAt;
  final String? lastBy;
}

/// The pages a quote's PDF can show, by its kind, in their usual order (notes 111 and 114): the short quote is the
/// simple quote of 1 Dec (the parts and the price; the steps and how to pay), the full quote its five pages.
const quotePageOrder = <String, List<String>>{
  'short': ['front', 'steps'],
  'full': ['offer', 'system', 'savings', 'price', 'next'],
};

/// The pages of a list that a quote of [kind] can show, each once, in the list's order; none, all of them.
List<String> cleanPages(String kind, Object? pages) {
  final known = quotePageOrder[kind] ?? quotePageOrder['short']!;
  final out = <String>[];
  if (pages is List) {
    for (final p in pages) {
      if (p is String && known.contains(p) && !out.contains(p)) out.add(p);
    }
  }
  return out.isEmpty ? List.of(known) : out;
}

/// Settings, Quote Maker (the settings key `quote`), with the defaults of the migration.
class QuoteSettings {
  const QuoteSettings(this.raw);

  factory QuoteSettings.fromMap(Map<String, dynamic>? m) => QuoteSettings(m ?? const {});

  final Map<String, dynamic> raw;

  Map<String, dynamic> _obj(String key) => raw[key] is Map ? Map<String, dynamic>.from(raw[key] as Map) : const {};

  String get prefix => readText(_obj('numbers')['prefix']) ?? 'STG/Q';
  int get digits => readInt(_obj('numbers')['digits']) ?? 4;
  String? get nextFy => readText(_obj('numbers')['next_fy']);
  int? get next => readInt(_obj('numbers')['next']);
  String get pdf => readText(raw['pdf']) ?? 'short';

  /// The front page of a short quote (note 126): a, the warranty and the price side by side under the table; c, the
  /// price as the table's last line.
  String get front => readText(raw['front']) == 'c' ? 'c' : 'a';

  /// The pages a quote of [kind] shows, in their order (notes 111 and 114).
  List<String> pages(String kind) => cleanPages(kind, _obj('pages')[kind]);
  String get earthRod => readText(_obj('earthing')['rod']) ?? 'copper';
  double get earthLength => readNum(_obj('earthing')['length_m']) ?? 2;
  int get earthPits => readInt(_obj('earthing')['pits']) ?? 3;
  List<int> get payments {
    final p = _obj('payments');
    return [readInt(p['booking']) ?? 35, readInt(p['dispatch']) ?? 50, readInt(p['after']) ?? 15];
  }

  List<int> get loan {
    final p = _obj('loan');
    return [readInt(p['bank']) ?? 70, readInt(p['own']) ?? 30];
  }

  int subsidy(String key, int fallback) => readInt(_obj('subsidy')[key]) ?? fallback;
  int get perKwpYear => readInt(_obj('generation')['per_kwp_year']) ?? 1533;
  double get officeAboveKw => readNum(raw['office_above_kw']) ?? 10;
  Map<String, String> get words => {for (final e in _obj('words').entries) if (e.value is String) e.key: e.value as String};
  String message(String kind) => readText(_obj('messages')[kind]) ?? defaultMessages[kind] ?? '';

  static const defaultMessages = {
    'new': '*Namaste {name} ji* 🌞\n\n🚨 *Exciting Update: Your Quotation is Ready* 🙌🏻\n\nYour solar future is taking shape!\n\n'
        'Our expert, {staff}, will walk you through the plan, answer your questions, and tailor the details to your home and savings.\n\n'
        'Yay! The next step towards energy freedom is just a call away. 🚀',
    'revised': '*Namaste {name} ji* 🌞\n\nYour revised quotation {quote_no} is ready. What changed: {changes}.\n\n'
        '{staff} will walk you through it. Call or WhatsApp {staff_phone} anytime.',
    'again': '*Namaste {name} ji* 🌞\n\nHere is your quotation {quote_no} again, now valid until {valid_until}.\n\n{staff} is a call away: {staff_phone}.',
    'option': '*Namaste {name} ji* 🌞\n\nHere is one more option for you: {size} {type}, quotation {quote_no}. You pay {pay}, and after the subsidy your net cost is {net}.\n\n'
        'Compare it with the quote you have, and {staff} will help you choose: {staff_phone}.',
  };
}

/// The due times of the quote (Settings, Sales: crm.quote_due; request R53).
class QuoteDue {
  const QuoteDue({this.ownToday = '19:00', this.ownSwitch = '17:00', this.ownTomorrow = '12:00', this.officeHours = 24, this.urgentHours = const [2, 6]});

  factory QuoteDue.fromCrm(Map<String, dynamic>? crm) {
    final d = crm?['quote_due'];
    if (d is! Map) return const QuoteDue();
    return QuoteDue(
      ownToday: readText(d['own_today']) ?? '19:00',
      ownSwitch: readText(d['own_switch']) ?? '17:00',
      ownTomorrow: readText(d['own_tomorrow']) ?? '12:00',
      officeHours: readInt(d['office_hours']) ?? 24,
      urgentHours: d['urgent_hours'] is List ? [for (final x in d['urgent_hours'] as List) if (x is num) x.toInt()] : const [2, 6],
    );
  }

  final String ownToday;
  final String ownSwitch;
  final String ownTomorrow;
  final int officeHours;
  final List<int> urgentHours;
}

/// One option of the customer's quote file while it is being made: both halves of the quote, as the screen
/// edits them. It is saved as a requirement line (requirement_save).
class QuoteDraft {
  QuoteDraft({
    this.lineId,
    this.letter,
    this.systemType = 'on_grid',
    this.systemKw,
    this.kitId,
    Map<String, dynamic>? parts,
    this.price,
    this.discount,
    Map<String, dynamic>? terms,
    this.pdfKind,
    this.asked,
    this.notes,
    this.roofType,
    this.roofDesignWanted,
    this.payWay,
    this.name,
    this.version = 0,
  })  : parts = parts ?? <String, dynamic>{},
        terms = terms ?? <String, dynamic>{};

  factory QuoteDraft.fromLine(Map<String, dynamic> raw) => QuoteDraft(
        lineId: readText(raw['id']),
        letter: readText(raw['letter']),
        systemType: readText(raw['system_type']) ?? 'on_grid',
        systemKw: readNum(raw['system_kw']),
        kitId: readText(raw['kit_id']),
        parts: raw['parts'] is Map ? _deepCopy(raw['parts'] as Map) : null,
        price: readNum(raw['price']),
        discount: readNum(raw['discount']),
        terms: raw['terms'] is Map ? _deepCopy(raw['terms'] as Map) : null,
        pdfKind: readText(raw['pdf_kind']),
        asked: readText(raw['asked']),
        notes: readText(raw['notes']),
        roofType: readText(raw['roof_type']),
        roofDesignWanted: readBool(raw['roof_design_wanted']),
        payWay: readText(raw['pay_way']),
        name: readText(raw['name']),
        version: readInt(raw['version']) ?? 1,
      );

  String? lineId;
  String? letter;
  String systemType;
  double? systemKw;
  String? kitId;
  Map<String, dynamic> parts;
  double? price;
  double? discount;
  Map<String, dynamic> terms;
  String? pdfKind;
  String? asked;
  String? notes;
  String? roofType;
  bool? roofDesignWanted;
  String? payWay;
  String? name;
  int version;

  bool get isHybrid => systemType == 'hybrid';

  /// Residential or commercial (note 117): a commercial site takes no subsidy.
  String get segment => terms['segment'] == 'commercial' ? 'commercial' : 'residential';

  Map<String, dynamic>? part(String key) => parts[key] is Map ? Map<String, dynamic>.from(parts[key] as Map) : null;
  List<Map<String, dynamic>> get extras =>
      parts['extras'] is List ? [for (final e in parts['extras'] as List) if (e is Map) Map<String, dynamic>.from(e)] : [];
  List<String> get leftOut => parts['left_out'] is List ? [for (final e in parts['left_out'] as List) if (e is String) e] : [];

  /// What requirement_save takes: both halves.
  Map<String, dynamic> toSave() => {
        'system_type': systemType,
        'system_kw': systemKw,
        'kit_id': kitId,
        'parts': parts,
        'price': price,
        'discount': discount ?? 0,
        'terms': terms,
        'pdf_kind': pdfKind,
        'asked': asked,
        'notes': notes,
        if (roofType != null) 'roof_type': roofType,
        if (roofDesignWanted != null) 'roof_design_wanted': roofDesignWanted,
        if (payWay != null) 'pay_way': payWay,
      };

  QuoteDraft copy() => QuoteDraft.fromLine({
        ...toSave(),
        'id': lineId,
        'letter': letter,
        'name': name,
        'version': version,
      });

  static Map<String, dynamic> _deepCopy(Map m) => {
        for (final e in m.entries)
          e.key.toString(): e.value is Map
              ? _deepCopy(e.value as Map)
              : e.value is List
                  ? [for (final x in e.value as List) x is Map ? _deepCopy(x) : x]
                  : e.value
      };
}
