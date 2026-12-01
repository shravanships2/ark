/// The quote maker's words (Build 17, docs/build-17.md): every database value the quote screens show goes
/// through here, so the app never shows a raw value. Words follow the glossary (docs/build-14.md, section 1).
library;

/// The parts of a quote, in the order the power travels, as the PDF's table names them.
const quotePartOrder = ['panel', 'structure', 'cable', 'inverter', 'battery', 'box', 'earthing'];

String partName(String part) => switch (part) {
      'panel' => 'Solar panels',
      'inverter' => 'Inverter',
      'battery' => 'Battery',
      'structure' => 'Structure',
      'cable' => 'Cables',
      // written with the & sign (note 127)
      'box' => 'ACDB & DCDB',
      'earthing' => 'Earthing',
      'extra' || 'extras' => 'Extras',
      _ => 'Part',
    };

/// A category of the product list, as Settings names it.
String categoryName(String category) => switch (category) {
      'panel' => 'Solar panels',
      'inverter' => 'Inverters',
      'battery' => 'Batteries',
      'structure' => 'Structures',
      'cable' => 'Cables',
      'box' => 'ACDB & DCDB',
      'earthing' => 'Earthing',
      'extra' => 'Extras',
      _ => 'Products',
    };

/// The picture of a part in the PDF and on the quote screen (assets/quote/part-*.png).
String partPicture(String part) => switch (part) {
      'panel' => 'panel',
      'inverter' => 'inverter',
      'battery' => 'battery',
      'structure' => 'structure',
      'cable' => 'cable',
      'box' => 'dbbox',
      'earthing' => 'earth',
      _ => 'dbbox',
    };

const productCategories = ['panel', 'inverter', 'battery', 'structure', 'cable', 'box', 'earthing', 'extra'];

String systemTypeWord(String? type) => switch (type) {
      'on_grid' => 'On-grid',
      'hybrid' => 'Hybrid',
      'off_grid' => 'Off-grid',
      _ => 'System',
    };

/// The type inside a sentence: "5 kW on-grid".
String systemTypeLower(String? type) => switch (type) {
      'on_grid' => 'on-grid',
      'hybrid' => 'hybrid',
      'off_grid' => 'off-grid',
      _ => 'system',
    };

/// The line under the size on page 1 of the PDF.
String systemKindLine(String? type) => switch (type) {
      'hybrid' => 'hybrid, with battery and net meter',
      'off_grid' => 'off-grid, with battery',
      _ => 'on-grid, with a net meter',
    };

String phaseWord(String? phase) => switch (phase) {
      'single' => 'single phase',
      'three' => 'three phase',
      _ => 'phase not known',
    };

String cellWord(String? cell) => switch (cell) {
      'mono_perc' => 'Mono PERC',
      'topcon' => 'TOPCon',
      'hjt' => 'HJT',
      'poly' => 'Poly',
      'other' => 'Other cells',
      _ => '',
    };

String inverterTypeWord(String? type) => switch (type) {
      'on_grid' => 'On-grid',
      'hybrid' => 'Hybrid',
      'off_grid' => 'Off-grid',
      'micro' => 'Micro',
      _ => '',
    };

String chemWord(String? chem) => switch (chem) {
      'lithium' => 'Lithium (LFP)',
      'lead_acid' => 'Tubular lead-acid',
      _ => '',
    };

/// A structure's material: the short word, and the long one the PDF prints.
String materialShort(String? m) => switch (m) {
      'zam' => 'ZAM',
      'hdg' => 'HDG',
      'pregi' => 'Pre-GI',
      'alu' => 'Aluminium',
      _ => 'Structure',
    };

String materialLong(String? m) => switch (m) {
      'zam' => 'ZAM coated steel',
      'hdg' => 'Hot-dip galvanised steel',
      'pregi' => 'Pre-galvanised steel',
      'alu' => 'Aluminium rails',
      _ => 'Structure',
    };

/// Why this material (the full PDF's part list), as the design has it.
String materialWhy(String? m) => switch (m) {
      'zam' => 'Zinc, aluminium and magnesium coat: seals cut edges and resists rust several times longer than galvanised steel.',
      'hdg' => 'Dipped whole in molten zinc after it is cut and welded, so every edge and joint carries a thick coat.',
      'pregi' => 'Galvanised steel sheet, formed to shape.',
      'alu' => 'Light rails that do not rust, for a tin shed or a metal roof.',
      _ => '',
    };

String heightWord(String? h) => switch (h) {
      '4x6' => 'Legs 4 ft and 6 ft',
      '6x8' => 'Legs 6 ft and 8 ft',
      '8x10' => 'Legs 8 ft and 10 ft',
      'custom' => 'Legs as measured',
      _ => '',
    };

/// The legs inside a line: "legs 6 ft and 8 ft".
String legsWord(String? h) => switch (h) {
      '4x6' => '4 ft and 6 ft',
      '6x8' => '6 ft and 8 ft',
      '8x10' => '8 ft and 10 ft',
      _ => '',
    };

String rodWord(String? rod) => switch (rod) {
      'copper' => 'copper bonded',
      'gi' => 'GI',
      _ => '',
    };

String rodWordCap(String? rod) => switch (rod) {
      'copper' => 'Copper bonded',
      'gi' => 'GI',
      _ => '',
    };

String boxWord(String? box) => switch (box) {
      'acdb' => 'ACDB',
      'dcdb' => 'DCDB',
      'both' => 'ACDB & DCDB',
      _ => '',
    };

String unitWord(String? unit) => switch (unit) {
      'nos' => 'each',
      'm' => 'a metre',
      'set' => 'a set',
      _ => '',
    };

String scopeWord(String? scope) => switch (scope) {
      'ac' => 'AC only',
      'dc' => 'DC only',
      'none' => 'By the customer',
      _ => 'AC and DC',
    };

/// Where a quote stands, in the words of the quote file.
String quoteStateWord({required String status, required String? state, int revision = 1}) {
  if (state == 'replaced') return 'Replaced';
  return switch (status) {
    'not_sent' => 'Ready to send',
    'sent' => revision > 1 ? 'Sent, Rev $revision' : 'Sent',
    'booked' => 'Booked',
    'lost' => 'Not chosen',
    _ => 'Draft',
  };
}

/// The words of the check line, for what quote_issue says is missing.
String missingWord(String key) => switch (key) {
      'size' => 'Size',
      'type' => 'Type',
      'panels' => 'Panels',
      'inverter' => 'Inverter',
      'battery' => 'Battery',
      'price' => 'Price',
      _ => key,
    };

/// What is left of a quote in a sentence: "the price", "the inverter and the price".
String leftWords(List<String> keys) {
  final w = [for (final k in keys) 'the ${missingWord(k).toLowerCase()}'];
  if (w.length < 2) return w.join();
  return '${w.sublist(0, w.length - 1).join(', ')} and ${w.last}';
}

const offGridBeingBuilt = 'Being built';
const offGridLine = 'Off-grid is being built. Quote on-grid or hybrid for now.';

/// Who makes the quote, and by when (request R53).
const finishMe = 'I finish it later';
const finishOffice = 'The office makes it';
const makeNow = 'Make it now';

/// The blanks a WhatsApp message takes, with their chip words in Settings.
const messageBlanks = {
  'name': 'Customer',
  'size': 'Size',
  'type': 'Type',
  'quote_no': 'Quote number',
  'pay': 'You pay',
  'subsidy': 'Subsidy',
  'net': 'Net cost',
  'saves': 'Saves a month',
  'valid_until': 'Valid until',
  'staff': 'Executive',
  'staff_phone': 'Executive phone',
  'company': 'Company',
  'changes': 'What changed',
};

/// The words of the PDF that Settings can change (Settings, Quote Maker, PDF words): key, label, default. A
/// word in braces is filled from the quote.
const pdfWordDefaults = <String, (String, String)>{
  'next_label': ('Next steps page, label', 'What happens next'),
  'next_title': ('Next steps page, headline', 'You book. We do the rest.'),
  'next_lead': ('Full quote, next steps line', 'Six steps, from your yes to the subsidy in your bank account.'),
  'pay_label': ('How you pay us', 'How you pay us'),
  'book_title': ('The closing bar', 'Ready to book?'),
  'subsidy_note': ('Full quote, the subsidy note', 'The government pays the subsidy into your bank account after the net meter is fitted. We do the paperwork for you.'),
  'savings_label': ('Savings page, label', 'Your savings'),
  'system_label': ('System page, label', 'What you get'),
  'tagline': ('The tagline', 'Solar Done Right'),
};

/// A page of the quote's PDF, as the page list names it (notes 111 and 114).
String pageName(String page) => switch (page) {
      'front' => 'The parts and the price',
      'steps' => 'The steps and how to pay',
      'offer' => 'The offer',
      'system' => 'The system',
      'savings' => 'The savings',
      'price' => 'Price and payment',
      'next' => 'Next steps and terms',
      _ => 'Page',
    };

/// The two front pages of the short quote (note 126).
String frontWord(String front) => front == 'c' ? 'Price in the table' : 'Side by side';

/// Residential or commercial (note 117).
String segmentWord(String segment) => segment == 'commercial' ? 'Commercial' : 'Residential';

String pdfKindWord(String kind) => kind == 'full' ? 'Full' : 'Short';

/// "2 pages", "1 page".
String pagesWord(int n) => '$n ${n == 1 ? 'page' : 'pages'}';

/// Why a sent option is withdrawn (quote_option_remove): picks, never typed (section 25, On the screens).
const withdrawReasons = ['Wrong details on it', 'The customer asked', 'A better option was sent', 'The price changed'];
