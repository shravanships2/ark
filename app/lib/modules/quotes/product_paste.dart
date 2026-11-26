import 'quote_engine.dart' show kwText;

/// Paste a list (Settings, Quote Maker, Products; solution section 20, "Feeding the product list"): lines such as
/// "Waaree 580 W TOPCon DCR", "Deye 5 kW hybrid single phase" or "Deye 5.12 kWh lithium" read into a make and a
/// model with its specs, shown as a table to check before they are added (products_add).
class PastedRow {
  const PastedRow({required this.line, required this.category, this.brand, this.specs = const {}, this.problem});

  final String line;
  final String category;
  final String? brand;
  final Map<String, dynamic> specs;

  /// Why the line cannot be added as it is, in plain words; null when it can.
  final String? problem;

  bool get ok => problem == null && brand != null;

  /// What products_add takes.
  Map<String, dynamic> toAdd() => {'category': category, 'brand': brand, 'specs': specs};

  /// The model as the table shows it.
  String get model => switch (category) {
        'panel' => '${specs['watt']} W${specs['cell'] != null ? ' ${_cellWord(specs['cell'] as String)}' : ''}'
            '${specs['bifacial'] == true ? ' bifacial' : ''}${specs['dcr'] == true ? ', DCR' : specs['dcr'] == false ? ', non-DCR' : ''}',
        'inverter' => '${kwText(specs['kw'] as num? ?? 0)} kW ${specs['type'] == 'hybrid' ? 'hybrid' : 'on-grid'}, ${specs['phase'] ?? 'single'} phase',
        'battery' => '${kwText(specs['kwh'] as num? ?? 0)} kWh ${specs['chem'] == 'lead_acid' ? 'tubular lead-acid' : 'lithium (LFP)'}',
        _ => line,
      };
}

String _cellWord(String c) => switch (c) { 'topcon' => 'TOPCon', 'mono_perc' => 'Mono PERC', 'hjt' => 'HJT', _ => c };

/// Reads the pasted lines. [category] is the page's category when the line does not say ("Waaree 580" on the
/// panels page); [knownBrands] are the makes already in the list, matched whatever the case.
List<PastedRow> readPastedList(String text, {String? category, List<String> knownBrands = const []}) {
  final rows = <PastedRow>[];
  for (final raw in text.split(RegExp(r'[\r\n]+'))) {
    // a list's bullet or number ("1.", "2)", "-", "•") goes; a size at the start ("580 W") stays
    final line = raw.replaceAll(RegExp(r'^\s*(?:[-*•]+|\d+[.)])\s+'), '').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (line.isEmpty) continue;
    rows.add(readPastedLine(line, category: category, knownBrands: knownBrands));
  }
  return rows;
}

PastedRow readPastedLine(String line, {String? category, List<String> knownBrands = const []}) {
  final low = line.toLowerCase();
  final kwh = RegExp(r'(\d+(?:\.\d+)?)\s*kwh').firstMatch(low);
  final ah = RegExp(r'(\d+)\s*ah\b').firstMatch(low);
  final volt = RegExp(r'(\d+)\s*v\b').firstMatch(low);
  final kw = RegExp(r'(\d+(?:\.\d+)?)\s*kw(?!h)').firstMatch(low);
  final watt = RegExp(r'(\d{3,4})\s*(?:w|wp)\b').firstMatch(low);
  final cat = category ??
      (kwh != null || ah != null
          ? 'battery'
          : kw != null
              ? 'inverter'
              : watt != null
                  ? 'panel'
                  : null);
  if (cat == null) return PastedRow(line: line, category: 'extra', problem: 'Say the watt, the kW or the kWh');

  // the make: a known one at the start, else the words before the first figure
  String? brand;
  for (final b in [...knownBrands]..sort((a, b) => b.length.compareTo(a.length))) {
    if (low.startsWith(b.toLowerCase())) {
      brand = b;
      break;
    }
  }
  brand ??= RegExp(r'^([A-Za-z][A-Za-z&.\- ]*?)\s+\d').firstMatch(line)?.group(1)?.trim();
  if (brand == null || brand.isEmpty) return PastedRow(line: line, category: cat, problem: 'Start the line with the make');

  switch (cat) {
    case 'panel':
      if (watt == null) return PastedRow(line: line, category: cat, brand: brand, problem: 'Say the watt, such as 580 W');
      final w = int.parse(watt.group(1)!);
      final cell = low.contains('topcon') || low.contains('n-type')
          ? 'topcon'
          : low.contains('hjt')
              ? 'hjt'
              : low.contains('perc')
                  ? 'mono_perc'
                  : low.contains('poly')
                      ? 'poly'
                      : null;
      final dcr = RegExp(r'non[\s-]?dcr').hasMatch(low) ? false : (RegExp(r'\bdcr\b').hasMatch(low) ? true : null);
      return PastedRow(line: line, category: cat, brand: brand, specs: {
        'watt': w,
        if (cell != null) 'cell': cell,
        if (low.contains('bifacial')) 'bifacial': true,
        if (dcr != null) 'dcr': dcr,
      });
    case 'inverter':
      if (kw == null) return PastedRow(line: line, category: cat, brand: brand, problem: 'Say the size, such as 5 kW');
      final type = low.contains('hybrid') ? 'hybrid' : 'on_grid';
      final three = RegExp(r'three|3\s*(?:ph|phase)').hasMatch(low);
      return PastedRow(line: line, category: cat, brand: brand, specs: {
        'kw': double.parse(kw.group(1)!),
        'type': type,
        'phase': three ? 'three' : 'single',
      });
    case 'battery':
      final chem = low.contains('tubular') || low.contains('lead') ? 'lead_acid' : 'lithium';
      double? size = kwh == null ? null : double.parse(kwh.group(1)!);
      if (size == null && ah != null && volt != null) size = int.parse(volt.group(1)!) * int.parse(ah.group(1)!) / 1000;
      if (size == null) return PastedRow(line: line, category: cat, brand: brand, problem: 'Say the kWh, or the volts and Ah');
      return PastedRow(line: line, category: cat, brand: brand, specs: {
        'kwh': double.parse(size.toStringAsFixed(2)),
        'chem': chem,
        if (volt != null) 'volt': int.parse(volt.group(1)!),
        if (ah != null) 'ah': int.parse(ah.group(1)!),
      });
  }
  return PastedRow(line: line, category: cat, brand: brand, problem: 'Add this one with Add a model');
}
