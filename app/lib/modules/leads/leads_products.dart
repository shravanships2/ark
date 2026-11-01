import 'leads_words.dart';

// The products the requirement form offers to pick. The database has no product list yet (SCHEMA.md,
// Things to know 16: "the product lists for the requirement form" come later, from the inventory). Until
// then these are the items on the approved designs, standing in for the item list Pankaj keeps for
// dispatch; change them here, or move them to Settings when the inventory arrives. Anything else is typed
// in the same field and saved as Not in our list, so the quote's price for it comes from Shravan.

class PanelItem {
  const PanelItem(this.brand, this.watt, this.cell, this.module, {this.dcr = true});

  final String brand;

  /// Watts as figures only, as requirement_lines.panel_watt takes them (the kWp is worked out from it).
  final String watt;
  final String cell;
  final String module;
  final bool dcr;

  String get label => '$watt W ${LeadWords.of(LeadWords.panelCells, cell)}';
}

class InverterItem {
  const InverterItem(this.brand, this.model, this.kw, this.type);

  final String brand;
  final String model;
  final double kw;
  final String type;
}

class BatteryItem {
  const BatteryItem(this.brand, this.model, this.type, this.kwh);

  final String brand;
  final String model;
  final String type;
  final double kwh;
}

class ProductList {
  static const panels = [
    PanelItem('Waaree', '540', 'mono_perc', 'glass_backsheet'),
    PanelItem('Waaree', '545', 'topcon', 'glass_glass_bifacial'),
    PanelItem('Waaree', '550', 'topcon', 'glass_glass_bifacial'),
    PanelItem('Waaree', '580', 'topcon', 'glass_glass_bifacial'),
  ];

  static const inverters = [
    InverterItem('Growatt', '2 kW on-grid, single phase', 2, 'on_grid_string'),
    InverterItem('Growatt', '3 kW on-grid, single phase', 3, 'on_grid_string'),
  ];

  static const batteries = [
    BatteryItem('Luminous', 'LFP lithium, 5 kWh', 'lfp', 5),
  ];

  static List<String> panelBrands() => _unique([for (final p in panels) p.brand]);
  static List<String> inverterBrands() => _unique([for (final p in inverters) p.brand]);
  static List<String> batteryBrands() => _unique([for (final p in batteries) p.brand]);

  static bool _same(String a, String b) => a.trim().toLowerCase() == b.trim().toLowerCase();

  static List<PanelItem> panelsOf(String brand) => [for (final p in panels) if (_same(p.brand, brand)) p];
  static List<InverterItem> invertersOf(String brand) => [for (final p in inverters) if (_same(p.brand, brand)) p];
  static List<BatteryItem> batteriesOf(String brand) => [for (final p in batteries) if (_same(p.brand, brand)) p];

  /// The listed panel for what is in the two fields: the label picked, or the watts typed.
  static PanelItem? panel(String brand, String watt) {
    final w = wattFigures(watt);
    for (final p in panelsOf(brand)) {
      if (_same(p.label, watt) || (w != null && p.watt == w)) return p;
    }
    return null;
  }

  static InverterItem? inverter(String brand, String model) {
    for (final p in invertersOf(brand)) {
      if (_same(p.model, model)) return p;
    }
    return null;
  }

  static BatteryItem? battery(String brand, String model) {
    for (final p in batteriesOf(brand)) {
      if (_same(p.model, model)) return p;
    }
    return null;
  }

  /// "545", "545 W", "545Wp" are 545 watts; anything with more words is not just a wattage.
  static String? wattFigures(String typed) {
    final m = RegExp(r'^\s*([0-9]{2,4}(?:\.[0-9]+)?)\s*(?:w|wp|watt|watts)?\s*$', caseSensitive: false).firstMatch(typed);
    return m?.group(1);
  }

  static List<String> _unique(List<String> items) {
    final seen = <String>{};
    return [for (final i in items) if (seen.add(i)) i];
  }
}
