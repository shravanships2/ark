import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/ui/arka_ui.dart';
import '../people/people_repository.dart' show myRightsProvider;
import 'product_paste.dart';
import 'quote_engine.dart' show kwText;
import 'quote_models.dart';
import 'quote_picker.dart' show QuotePagesEditor, SheetHead, showQuoteSheet;
import 'quote_repository.dart';
import 'quote_words.dart';

/// Settings, Quote Maker (solution sections 19 and 20): what every quote is made from, the same on every phone and
/// PC. Products (the makes and their models, Paste a list, Add a make, Add a model, the default, retire, Typed in
/// quotes), Kits, the PDF (Short or Full, its words), the WhatsApp messages, the quote numbers, the calculations
/// and the payment terms. Everyone sees it; the CEO, and whoever holds "Edit the product list" or "Settings", change
/// it.
enum QuoteSettingsTab { products, kits, pdf, message, numbers, calculations, payments }

String _tabName(QuoteSettingsTab t) => switch (t) {
      QuoteSettingsTab.products => 'Products',
      QuoteSettingsTab.kits => 'Kits',
      QuoteSettingsTab.pdf => 'PDF',
      QuoteSettingsTab.message => 'WhatsApp message',
      QuoteSettingsTab.numbers => 'Quote numbers',
      QuoteSettingsTab.calculations => 'Calculations',
      QuoteSettingsTab.payments => 'Payment terms',
    };

/// Each page's picture of the 3D set: a box of products, the kits' grid, the PDF, WhatsApp, the number's scan, the
/// sums' chart, the money.
IconData _tabIcon(QuoteSettingsTab t) => switch (t) {
      QuoteSettingsTab.products => ArkaIcons.truck,
      QuoteSettingsTab.kits => ArkaIcons.more,
      QuoteSettingsTab.pdf => ArkaIcons.quotes,
      QuoteSettingsTab.message => ArkaIcons.whatsapp,
      QuoteSettingsTab.numbers => ArkaIcons.serials,
      QuoteSettingsTab.calculations => ArkaIcons.salesTeam,
      QuoteSettingsTab.payments => ArkaIcons.money,
    };

/// The page's name in the phone's bar, short enough to sit beside "Quote Maker".
String _tabShort(QuoteSettingsTab t) => switch (t) {
      QuoteSettingsTab.message => 'Messages',
      QuoteSettingsTab.numbers => 'Numbers',
      QuoteSettingsTab.payments => 'Payments',
      _ => _tabName(t),
    };

String _tabLine(QuoteSettingsTab t) => switch (t) {
      QuoteSettingsTab.products => 'Makes and models in every dropdown',
      QuoteSettingsTab.kits => 'One tap fills every part',
      QuoteSettingsTab.pdf => 'Short or Full, its pages and words',
      QuoteSettingsTab.message => 'The four texts sent with the PDF',
      QuoteSettingsTab.numbers => 'STG/Q/26-27/0124, and where it starts',
      QuoteSettingsTab.calculations => 'The subsidy, the units, the earthing',
      QuoteSettingsTab.payments => 'Own funds and a bank loan',
    };

class QuoteMakerSettingsScreen extends ConsumerStatefulWidget {
  const QuoteMakerSettingsScreen({super.key, this.tab, this.base = '/settings'});

  /// On the phone, the page of one tab.
  final QuoteSettingsTab? tab;

  /// Where Settings sits: /settings, or /more/settings on the phone.
  final String base;

  /// The tab a path names (/settings/quote-maker/kits), or none.
  static QuoteSettingsTab? tabOf(String? name) {
    for (final t in QuoteSettingsTab.values) {
      if (t.name == name) return t;
    }
    return null;
  }

  @override
  ConsumerState<QuoteMakerSettingsScreen> createState() => _QuoteMakerSettingsScreenState();
}

class _QuoteMakerSettingsScreenState extends ConsumerState<QuoteMakerSettingsScreen> {
  late QuoteSettingsTab _tab = widget.tab ?? QuoteSettingsTab.products;

  Widget _pane(QuoteSettingsTab t, {required bool wide}) => switch (t) {
        QuoteSettingsTab.products => ProductsPane(wide: wide),
        QuoteSettingsTab.kits => const _KitsPane(),
        QuoteSettingsTab.pdf => const _PdfPane(),
        QuoteSettingsTab.message => const _MessagePane(),
        QuoteSettingsTab.numbers => const _NumbersPane(),
        QuoteSettingsTab.calculations => const _CalcPane(),
        QuoteSettingsTab.payments => const _PaymentsPane(),
      };

  @override
  Widget build(BuildContext context) {
    if (ArkaFrame.isWide(context)) {
      return ArkaWinPage(children: [
        ArkaCrumb(first: 'Roles and Settings', firstPath: widget.base, name: 'Quote Maker'),
        const ArkaTop(title: 'Quote Maker', sub: 'What every quote is made from. A change here shows on every phone and PC.'),
        Align(
          alignment: Alignment.centerLeft,
          child: ArkaSegmented<QuoteSettingsTab>(
            compact: true,
            items: [for (final t in QuoteSettingsTab.values) ArkaSegment(t, _tabName(t))],
            selected: _tab,
            onSelect: (t) => setState(() => _tab = t),
          ),
        ),
        _pane(_tab, wide: true),
      ]);
    }
    if (widget.tab != null) {
      return ArkaPage(navBar: ArkaNavBar(back: 'Quote Maker', title: _tabShort(widget.tab!)), children: [_pane(widget.tab!, wide: false), const ArkaGap(24)]);
    }
    return ArkaPage(
      navBar: const ArkaNavBar(back: 'Settings', title: 'Quote Maker'),
      children: [
        const ArkaCaption('What every quote is made from. A change here shows on every phone and PC.'),
        ArkaGroup(children: [
          for (final t in QuoteSettingsTab.values)
            ArkaCell(
              leading: ArkaTile(icon: _tabIcon(t)),
              title: _tabName(t),
              subtitle: _tabLine(t),
              chevron: true,
              onTap: () => context.push('${widget.base}/quote-maker/${t.name}'),
            ),
        ]),
      ],
    );
  }
}

bool _canEditProducts(WidgetRef ref) => (ref.watch(myRightsProvider).valueOrNull ?? const <String>{}).contains('products.edit');
bool _canEditSettings(WidgetRef ref) => (ref.watch(myRightsProvider).valueOrNull ?? const <String>{}).contains('settings.edit');

Future<void> _run(BuildContext context, Future<void> Function() job, {String? done}) async {
  try {
    await job();
    if (done != null && context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(QuoteRepository.explain(e))));
  }
}

// ------------------------------------------------------------------ Products
/// The product list: the categories, the makes with their models, Paste a list, Add a make, Typed in quotes.
class ProductsPane extends ConsumerStatefulWidget {
  const ProductsPane({super.key, this.wide = false});

  final bool wide;

  @override
  ConsumerState<ProductsPane> createState() => _ProductsPaneState();
}

class _ProductsPaneState extends ConsumerState<ProductsPane> {
  String _cat = 'panel';
  final _open = <String>{};

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(productListProvider).valueOrNull;
    final canEdit = _canEditProducts(ref);
    if (list == null) return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
    final brands = list.brandsOf(_cat, retired: true);
    final models = list.productsOf(_cat, retired: true);
    final offered = list.productsOf(_cat).length;
    final title = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(categoryName(_cat), style: ArkaType.sectionTitle),
      Text('${brands.length} makes · ${models.length} models · $offered offered', style: ArkaType.sub),
    ]);
    final buttons = [
      if (canEdit && _cat != 'extra') ...[
        ArkaButton('Paste a list', kind: ArkaButtonKind.white, small: true, onPressed: () => _paste(context, list)),
        const SizedBox(width: 8),
      ],
      if (canEdit) ArkaButton('Add a make', small: true, onPressed: () => _brand(context, null)),
    ];
    // the PC: the buttons beside the title; the phone: under it, where they have the room
    final head = Padding(
      padding: EdgeInsets.fromLTRB(widget.wide ? 0 : 16, 4, widget.wide ? 0 : 16, 10),
      child: widget.wide
          ? Row(children: [Expanded(child: title), ...buttons])
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              title,
              if (buttons.isNotEmpty) ...[const SizedBox(height: 10), Row(children: buttons)],
            ]),
    );
    final makes = <Widget>[
      for (final b in brands) _brandCard(context, list, b, canEdit),
      if (brands.isEmpty) const ArkaCaption('No make in this category yet.'),
    ];
    final cats = [for (final c in productCategories) (c, list.productsOf(c).length)];
    if (widget.wide) {
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 220,
          child: ArkaWinCard(padding: const EdgeInsets.symmetric(vertical: 6), children: [
            for (final (c, n) in cats)
              ArkaCell(
                dense: true,
                color: c == _cat ? ArkaColors.okBg : ArkaColors.card,
                leading: Image.asset('assets/quote/part-${partPicture(c == 'extra' ? 'box' : c)}.png', width: 28, height: 28),
                title: categoryName(c),
                value: '$n',
                onTap: () => setState(() => _cat = c),
              ),
          ]),
        ),
        const SizedBox(width: 16),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [head, ...makes])),
        const SizedBox(width: 16),
        SizedBox(width: 300, child: canEdit ? const TypedInQuotes() : const SizedBox()),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const ArkaGap(8),
      ArkaChips(scroll: true, children: [
        for (final (c, n) in cats) ArkaChip('${categoryName(c)} $n', state: c == _cat ? ArkaChipState.on : ArkaChipState.plain, onTap: () => setState(() => _cat = c)),
      ]),
      const ArkaGap(10),
      head,
      ...makes,
      if (canEdit) ...[const ArkaLabel('Typed in quotes'), const TypedInQuotes(phone: true)],
    ]);
  }

  Widget _brandCard(BuildContext context, ProductList list, ProductBrand b, bool canEdit) {
    final models = list.productsOf(_cat, brandId: b.id, retired: true);
    final open = _open.contains(b.id) || b.isDefault || models.length <= 4;
    final years = [if (b.warrantyYears != null) '${kwText(b.warrantyYears!)} years product', if (b.powerYears != null) '${kwText(b.powerYears!)} years power'].join(', ');
    return Container(
      margin: EdgeInsets.fromLTRB(widget.wide ? 0 : 16, 0, widget.wide ? 0 : 16, 12),
      decoration: BoxDecoration(color: ArkaColors.card, borderRadius: BorderRadius.circular(ArkaRadius.card), border: Border.all(color: ArkaColors.sep)),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          onTap: () => setState(() => open ? _open.remove(b.id) : _open.add(b.id)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 10),
            child: Row(children: [
              // the name and its tags, with the years beside them on the PC and under them on the phone
              Expanded(
                child: Wrap(spacing: 8, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(b.name, style: ArkaType.title.copyWith(fontWeight: FontWeight.w600, color: b.retired ? ArkaColors.ink3 : ArkaColors.ink)),
                  if (b.isDefault) const ArkaTag('Default make', status: ArkaStatus.ok, small: true),
                  if (b.retired) const ArkaTag('Retired', small: true),
                  if (widget.wide) Text(years.isEmpty ? '${models.length} models' : years, style: ArkaType.caption),
                  if (!widget.wide) SizedBox(width: double.infinity, child: Text(years.isEmpty ? '${models.length} models' : years, style: ArkaType.caption)),
                ]),
              ),
              if (canEdit) ArkaButton('Add a model', kind: ArkaButtonKind.plain, small: true, onPressed: () => _model(context, list, b, null)),
              if (canEdit) ArkaIconButton(icon: ArkaIcons.menu, onPressed: () => _brandMenu(context, b)),
            ]),
          ),
        ),
        if (open)
          for (final p in models)
            Container(
              decoration: const BoxDecoration(border: Border(top: BorderSide(color: ArkaColors.sep))),
              child: ArkaCell(
                dense: true,
                title: p.label,
                titleStyle: ArkaType.body.copyWith(fontWeight: FontWeight.w600, color: p.retired ? ArkaColors.ink3 : ArkaColors.ink),
                subtitle: _modelLine(list, p),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (p.isDefault) const Padding(padding: EdgeInsets.only(right: 8), child: ArkaTag('Default', status: ArkaStatus.ok, small: true)),
                  ArkaSwitch(value: !p.retired, onChanged: canEdit ? (v) => _run(context, () => ref.read(quoteRepositoryProvider).retire('product', p.id, retired: !v)) : null),
                ]),
                onTap: canEdit ? () => _modelMenu(context, list, b, p) : null,
              ),
            ),
      ]),
    );
  }

  String _modelLine(ProductList list, Product p) {
    final y = list.warrantyOf(p), pw = list.powerYearsOf(p);
    final years = [if (y != null) kwText(y), if (pw != null) kwText(pw)].join(' and ');
    final bits = switch (p.category) {
      'panel' => [cellWord(p.text('cell')), if (p.flag('bifacial') == true) 'bifacial', p.flag('dcr') == false ? 'non-DCR' : 'DCR'],
      'inverter' => [inverterTypeWord(p.type), phaseWord(p.phase), if (p.number('max_kw') != null) 'up to ${kwText(p.number('max_kw')!)} kW'],
      'battery' => [chemWord(p.chem)],
      'structure' => [if (p.widthMm != null) 'width ${p.widthMm} mm', if (p.flag('psg_ok') == false) 'not on the PM Surya Ghar list'],
      _ => <String>[],
    };
    // what the model's own words already say is not said again ("580 W TOPCon bifacial, DCR")
    final label = p.label.toLowerCase();
    return [...bits.where((s) => s.isNotEmpty && !label.contains(s.toLowerCase())), if (years.isNotEmpty) '$years years'].join(' · ');
  }

  Future<void> _brandMenu(BuildContext context, ProductBrand b) async {
    final r = await showQuoteSheet<String>(
      context,
      builder: (ctx) => ArkaSheet(children: [
        SheetHead(b.name, line: categoryName(b.category)),
        ArkaGroup(children: [
          if (!b.isDefault && !b.retired) ArkaCell(title: 'Make it the default make', onTap: () => Navigator.pop(ctx, 'default')),
          ArkaCell(title: 'Change the name, the line or the years', onTap: () => Navigator.pop(ctx, 'edit')),
          ArkaCell(title: b.retired ? 'Bring it back' : 'Retire it', subtitle: b.retired ? null : 'Not offered; old quotes keep it', onTap: () => Navigator.pop(ctx, 'retire')),
        ]),
      ]),
    );
    if (r == null || !context.mounted) return;
    final repo = ref.read(quoteRepositoryProvider);
    switch (r) {
      case 'default':
        await _run(context, () => repo.makeDefault('brand', b.id), done: '${b.name} is the default make');
      case 'retire':
        await _run(context, () => repo.retire('brand', b.id, retired: !b.retired));
      case 'edit':
        await _brand(context, b);
    }
  }

  Future<void> _modelMenu(BuildContext context, ProductList list, ProductBrand b, Product p) async {
    final r = await showQuoteSheet<String>(
      context,
      builder: (ctx) => ArkaSheet(children: [
        SheetHead('${b.name} ${p.label}', line: _modelLine(list, p)),
        ArkaGroup(children: [
          if (!p.isDefault && !p.retired) ArkaCell(title: 'Make it the default ${partName(p.category).toLowerCase()}', onTap: () => Navigator.pop(ctx, 'default')),
          ArkaCell(title: 'Change it', subtitle: 'Its words, its details, its warranty', onTap: () => Navigator.pop(ctx, 'edit')),
          ArkaCell(title: p.retired ? 'Offer it again' : 'Retire it', subtitle: p.retired ? null : 'Not offered; old quotes keep it', onTap: () => Navigator.pop(ctx, 'retire')),
        ]),
      ]),
    );
    if (r == null || !context.mounted) return;
    final repo = ref.read(quoteRepositoryProvider);
    switch (r) {
      case 'default':
        await _run(context, () => repo.makeDefault('product', p.id));
      case 'retire':
        await _run(context, () => repo.retire('product', p.id, retired: !p.retired));
      case 'edit':
        await _model(context, list, b, p);
    }
  }

  Future<void> _brand(BuildContext context, ProductBrand? b) async {
    final name = TextEditingController(text: b?.name ?? '');
    final why = TextEditingController(text: b?.why ?? '');
    final years = TextEditingController(text: b?.warrantyYears == null ? '' : kwText(b!.warrantyYears!));
    final power = TextEditingController(text: b?.powerYears == null ? '' : kwText(b!.powerYears!));
    final cat = b?.category ?? _cat;
    final ok = await showQuoteSheet<bool>(
      context,
      builder: (ctx) => ArkaSheet(children: [
        SheetHead(b == null ? 'Add a make' : 'Change ${b.name}', line: categoryName(cat)),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ArkaInput(hint: 'The name, such as Waaree', controller: name, autofocus: b == null)),
        const ArkaGap(8),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ArkaInput(hint: 'Why this make, for the full PDF (optional)', controller: why)),
        const ArkaGap(8),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ArkaInput(hint: 'Warranty years, the product', controller: years, keyboardType: TextInputType.number)),
        if (cat == 'panel') ...[
          const ArkaGap(8),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ArkaInput(hint: 'Warranty years, on power', controller: power, keyboardType: TextInputType.number)),
        ],
        const ArkaCaption('Its models take these years unless a model says otherwise.'),
        Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), child: ArkaButton(b == null ? 'Add the make' : 'Save', block: true, onPressed: () => Navigator.pop(ctx, true))),
      ]),
    );
    if (ok == true && context.mounted) {
      await _run(context, () async {
        await ref.read(quoteRepositoryProvider).brandSave(b?.id, {
          if (b == null) 'category': cat,
          'name': name.text.trim(),
          'why': why.text.trim(),
          'warranty_years': double.tryParse(years.text.trim()),
          if (cat == 'panel') 'power_years': double.tryParse(power.text.trim()),
        });
      }, done: b == null ? '${name.text.trim()} added' : 'Saved');
    }
    for (final c in [name, why, years, power]) {
      c.dispose();
    }
  }

  Future<void> _model(BuildContext context, ProductList list, ProductBrand b, Product? p) async {
    final r = await showQuoteSheet<Map<String, dynamic>>(context, builder: (ctx) => _ModelSheet(brand: b, product: p));
    if (r == null || !context.mounted) return;
    await _run(context, () async {
      await ref.read(quoteRepositoryProvider).productSave(p?.id, {if (p == null) 'brand_id': b.id, ...r});
    }, done: p == null ? 'Model added' : 'Saved');
  }

  Future<void> _paste(BuildContext context, ProductList list) async {
    final rows = await showQuoteSheet<List<PastedRow>>(context, builder: (ctx) => _PasteSheet(category: _cat, brands: [for (final b in list.brandsOf(_cat, retired: true)) b.name]));
    if (rows == null || rows.isEmpty || !context.mounted) return;
    await _run(context, () async {
      final r = await ref.read(quoteRepositoryProvider).productsAdd([for (final x in rows) x.toAdd()]);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${r['added'] ?? 0} added, ${r['brands'] ?? 0} new makes, ${r['skipped'] ?? 0} already in the list')));
      }
    });
  }
}

/// Add a model, or change one: the category's fields as one-tap picks.
class _ModelSheet extends StatefulWidget {
  const _ModelSheet({required this.brand, this.product});

  final ProductBrand brand;
  final Product? product;

  @override
  State<_ModelSheet> createState() => _ModelSheetState();
}

class _ModelSheetState extends State<_ModelSheet> {
  late final Map<String, dynamic> _s = Map<String, dynamic>.from(widget.product?.specs ?? const {});
  late final _label = TextEditingController(text: widget.product?.label ?? '');
  late final _num = TextEditingController(text: _firstNumber());
  late final _years = TextEditingController(text: widget.product?.warrantyYears == null ? '' : kwText(widget.product!.warrantyYears!));

  String get _cat => widget.brand.category;

  String _firstNumber() {
    final key = switch (_cat) { 'panel' => 'watt', 'inverter' => 'kw', 'battery' => 'kwh', 'structure' => 'width_mm', 'earthing' => 'length_m', _ => '' };
    final v = widget.product?.specs[key];
    return v == null ? '' : kwText(v as num);
  }

  @override
  void dispose() {
    for (final c in [_label, _num, _years]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _chips(String key, List<(String, String)> options) => ArkaChips(children: [
        for (final o in options) ArkaChip(o.$2, state: _s[key] == o.$1 ? ArkaChipState.on : ArkaChipState.plain, onTap: () => setState(() => _s[key] = o.$1)),
      ]);

  Widget _flag(String key, String title) => ArkaGroup(inset: ArkaInset.none, children: [
        ArkaCell(dense: true, title: title, trailing: ArkaSwitch(value: _s[key] == true, onChanged: (v) => setState(() => _s[key] = v))),
      ]);

  Map<String, dynamic> _out() {
    final n = double.tryParse(_num.text.trim());
    final specs = Map<String, dynamic>.from(_s)..removeWhere((k, v) => v == null);
    switch (_cat) {
      case 'panel':
        if (n != null) specs['watt'] = n.round();
      case 'inverter':
        if (n != null) specs['kw'] = n;
      case 'battery':
        if (n != null) specs['kwh'] = n;
      case 'structure':
        if (n != null) specs['width_mm'] = n.round();
      case 'earthing':
        if (n != null) specs['length_m'] = n;
    }
    return {
      'label': _label.text.trim(),
      'specs': specs,
      'warranty_years': double.tryParse(_years.text.trim()),
    };
  }

  @override
  Widget build(BuildContext context) {
    final numHint = switch (_cat) {
      'panel' => 'Watt, such as 580',
      'inverter' => 'kW, such as 5',
      'battery' => 'kWh, such as 5.12',
      'structure' => 'Width in mm, such as 150',
      'earthing' => 'Rod length in m, such as 2',
      _ => null,
    };
    return ArkaSheet(children: [
      SheetHead(widget.product == null ? 'Add a model' : 'Change the model', line: '${widget.brand.name} · ${categoryName(_cat)}'),
      if (numHint != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ArkaInput(hint: numHint, controller: _num, keyboardType: const TextInputType.numberWithOptions(decimal: true), autofocus: widget.product == null)),
      if (_cat == 'panel') ...[
        const ArkaLabel('Cells'),
        _chips('cell', const [('topcon', 'TOPCon'), ('mono_perc', 'Mono PERC'), ('hjt', 'HJT')]),
        const ArkaGap(8),
        _flag('bifacial', 'Bifacial'),
        const ArkaGap(8),
        _flag('dcr', 'DCR, made in India (for the subsidy)'),
      ],
      if (_cat == 'inverter') ...[
        const ArkaLabel('Type'),
        _chips('type', const [('on_grid', 'On-grid'), ('hybrid', 'Hybrid')]),
        const ArkaLabel('Phase'),
        _chips('phase', const [('single', 'Single phase'), ('three', 'Three phase')]),
      ],
      if (_cat == 'battery') ...[
        const ArkaLabel('Chemistry'),
        _chips('chem', const [('lithium', 'Lithium (LFP)'), ('lead_acid', 'Tubular lead-acid')]),
      ],
      if (_cat == 'structure') ...[
        const ArkaLabel('Material'),
        _chips('material', const [('zam', 'ZAM'), ('hdg', 'HDG'), ('pregi', 'Pre-GI'), ('alu', 'Aluminium')]),
        const ArkaGap(8),
        _flag('psg_ok', 'On the PM Surya Ghar list'),
      ],
      if (_cat == 'cable') ...[const ArkaLabel('Kind'), _chips('kind', const [('ac', 'AC'), ('dc', 'DC')])],
      if (_cat == 'box') ...[const ArkaLabel('Box'), _chips('box', const [('both', 'ACDB and DCDB'), ('acdb', 'ACDB'), ('dcdb', 'DCDB')])],
      if (_cat == 'earthing') ...[const ArkaLabel('Rod'), _chips('rod', const [('copper', 'Copper bonded'), ('gi', 'GI')])],
      if (_cat == 'extra') ...[const ArkaLabel('Counted'), _chips('unit', const [('nos', 'Each'), ('m', 'By the metre'), ('set', 'As a set')])],
      const ArkaLabel('Its words in the dropdown'),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ArkaInput(hint: _cat == 'extra' ? 'Such as Wi-Fi monitoring stick' : 'Empty: Arka writes them', controller: _label)),
      const ArkaGap(8),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ArkaInput(hint: 'Warranty years (empty: the make\'s)', controller: _years, keyboardType: TextInputType.number)),
      Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 0), child: ArkaButton(widget.product == null ? 'Add the model' : 'Save', block: true, onPressed: () => Navigator.pop(context, _out()))),
    ]);
  }
}

/// Paste a list: lines read into makes and models, shown to check, then added in one tap.
class _PasteSheet extends StatefulWidget {
  const _PasteSheet({required this.category, required this.brands});

  final String category;
  final List<String> brands;

  @override
  State<_PasteSheet> createState() => _PasteSheetState();
}

class _PasteSheetState extends State<_PasteSheet> {
  final _text = TextEditingController();
  List<PastedRow> _rows = const [];

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final good = _rows.where((r) => r.ok).toList();
    return ArkaSheet(children: [
      SheetHead('Paste a list', line: '${categoryName(widget.category)}: one line each, such as "Waaree 580 W TOPCon DCR"'),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: ArkaTextArea(hint: 'Paste the lines here', controller: _text, lines: 6, onChanged: (v) => setState(() => _rows = readPastedList(v, category: widget.category, knownBrands: widget.brands))),
      ),
      if (_rows.isNotEmpty) ...[
        ArkaLabel('Check them', trailing: Text('${good.length} of ${_rows.length} ready', style: ArkaType.caption)),
        ArkaGroup(inset: ArkaInset.none, children: [
          for (final r in _rows)
            ArkaCell(
              dense: true,
              title: r.ok ? '${r.brand} ${r.model}' : r.line,
              subtitle: r.ok ? (widget.brands.any((b) => b.toLowerCase() == r.brand!.toLowerCase()) ? 'A new model' : 'A new make and model') : r.problem,
              subtitleStyle: r.ok ? null : ArkaType.subRed,
              trailing: Icon(r.ok ? ArkaIcons.check : ArkaIcons.warning, size: 18, color: r.ok ? ArkaColors.ok : ArkaColors.late),
            ),
        ]),
      ],
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: ArkaButton(good.isEmpty ? 'Add them' : 'Add ${good.length}', block: true, onPressed: good.isEmpty ? null : () => Navigator.pop(context, good)),
      ),
    ]);
  }
}

/// Typed in quotes: what the team typed because the list did not have it, with Add to our list, Same as a model,
/// or Leave.
class TypedInQuotes extends ConsumerWidget {
  const TypedInQuotes({super.key, this.phone = false});

  final bool phone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final typed = ref.watch(typedPartsProvider).valueOrNull ?? const <TypedPart>[];
    final list = ref.watch(productListProvider).valueOrNull;
    final repo = ref.read(quoteRepositoryProvider);
    Future<void> add(TypedPart t) async {
      final row = readPastedLine(t.words, category: t.category == 'extra' ? null : t.category, knownBrands: [for (final b in list?.brandsOf(t.category) ?? const <ProductBrand>[]) b.name]);
      if (!row.ok) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${row.problem}. Add it with Add a model.')));
        return;
      }
      await _run(context, () async => repo.productsAdd([{...row.toAdd(), 'typed': t.words}]), done: '${row.brand} ${row.model} added');
    }

    Future<void> same(TypedPart t) async {
      final p = await showQuoteSheet<Product>(
        context,
        builder: (ctx) => ArkaSheet(children: [
          SheetHead('Same as', line: '"${t.words}" is one of these'),
          ArkaGroup(inset: ArkaInset.none, children: [
            for (final p in list?.productsOf(t.category) ?? const <Product>[]) ArkaCell(dense: true, title: '${list!.brandName(p)} ${p.label}', onTap: () => Navigator.pop(ctx, p)),
          ]),
        ]),
      );
      if (p != null && context.mounted) await _run(context, () => repo.aliasSet(t.category, t.words, 'same_as', product: p.id), done: 'Merged');
    }

    final body = <Widget>[
      if (typed.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('Nothing typed this week: the list had every part.', style: TextStyle(fontSize: 14)))
      else
        for (final t in typed)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('"${t.words}"', style: ArkaType.title.copyWith(fontWeight: FontWeight.w600)),
              Text('${partName(t.category)} · ${t.times} ${t.times == 1 ? 'quote' : 'quotes'}${t.lastBy == null ? '' : ' · ${t.lastBy}'}', style: ArkaType.sub),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                ArkaButton('Add to our list', kind: ArkaButtonKind.tint, small: true, onPressed: () => add(t)),
                ArkaButton('Same as', kind: ArkaButtonKind.gray, small: true, onPressed: () => same(t)),
                ArkaButton('Leave', kind: ArkaButtonKind.gray, small: true, onPressed: () => _run(context, () => repo.aliasSet(t.category, t.words, 'left'))),
              ]),
            ]),
          ),
    ];
    if (phone) return ArkaGroup(inset: ArkaInset.none, children: body);
    return ArkaWinCard(
      title: 'Typed in quotes',
      trailing: typed.isEmpty ? null : ArkaTag('${typed.length} this week', status: ArkaStatus.gold, small: true),
      children: body,
    );
  }
}

// ------------------------------------------------------------------ Kits
class _KitsPane extends ConsumerWidget {
  const _KitsPane();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(productListProvider).valueOrNull;
    final canEdit = _canEditProducts(ref);
    if (list == null) return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
    final kits = [...list.kits]..sort((a, b) => a.systemType != b.systemType ? a.systemType.compareTo(b.systemType) : a.systemKw.compareTo(b.systemKw));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const ArkaCaption('A kit fills every part of a quote of its size and type in one tap. Make one from a quote: its menu, Save as kit.'),
      for (final type in const ['on_grid', 'hybrid']) ...[
        ArkaLabel(systemTypeWord(type)),
        ArkaGroup(inset: ArkaInset.none, children: [
          for (final k in kits.where((k) => k.systemType == type))
            ArkaCell(
              dense: true,
              title: k.name,
              titleStyle: ArkaType.body.copyWith(fontWeight: FontWeight.w600, color: k.retired ? ArkaColors.ink3 : ArkaColors.ink),
              subtitle: [if (k.phase != null) phaseWord(k.phase), if (k.retired) 'retired'].join(' · '),
              trailing: ArkaSwitch(value: !k.retired, onChanged: canEdit ? (v) => _run(context, () => ref.read(quoteRepositoryProvider).retire('kit', k.id, retired: !v)) : null),
            ),
        ]),
      ],
    ]);
  }
}

// ------------------------------------------------------------------ the settings key quote
/// A pane that edits part of Settings, Quote Maker and saves with settings_update.
abstract class _SettingsPaneState<T extends ConsumerStatefulWidget> extends ConsumerState<T> {
  bool _busy = false;

  Future<void> save(Map<String, dynamic> patch, {String key = 'quote'}) async {
    setState(() => _busy = true);
    await _run(context, () async => ref.read(quoteRepositoryProvider).settingsUpdate(key, patch), done: 'Saved. Every phone and PC has it now.');
    if (mounted) setState(() => _busy = false);
  }

  Widget saveButton(VoidCallback? onPressed) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
        child: ArkaButton(_busy ? 'Saving' : 'Save', block: true, onPressed: _busy || !_canEditSettings(ref) ? null : onPressed),
      );
}

class _PdfPane extends ConsumerStatefulWidget {
  const _PdfPane();

  @override
  ConsumerState<_PdfPane> createState() => _PdfPaneState();
}

class _PdfPaneState extends _SettingsPaneState<_PdfPane> {
  String? _kind;
  String? _front;
  Map<String, List<String>>? _pages;
  final _words = <String, TextEditingController>{};

  @override
  void dispose() {
    for (final c in _words.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(quoteSettingsProvider).valueOrNull;
    if (s == null) return const SizedBox();
    final kind = _kind ?? s.pdf;
    final front = _front ?? s.front;
    final pages = _pages ??= {for (final k in quotePageOrder.keys) k: s.pages(k)};
    for (final e in pdfWordDefaults.entries) {
      _words.putIfAbsent(e.key, () => TextEditingController(text: s.words[e.key] ?? e.value.$2));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const ArkaLabel('Every quote makes'),
      ArkaSegmented<String>(
        items: [for (final k in quotePageOrder.keys) ArkaSegment(k, '${pdfKindWord(k)}, ${pagesWord(pages[k]!.length)}')],
        selected: kind,
        margin: const EdgeInsets.symmetric(horizontal: 16),
        onSelect: (k) => setState(() => _kind = k),
      ),
      const ArkaCaption('One quote can still be switched, such as the full one for a bank loan file.'),
      // the short quote's front page (note 126): one quote can still change it, at the end of the quote form
      const ArkaLabel('The short quote\'s front page'),
      ArkaSegmented<String>(
        items: [for (final f in const ['a', 'c']) ArkaSegment(f, frontWord(f))],
        selected: front,
        margin: const EdgeInsets.symmetric(horizontal: 16),
        onSelect: (f) => setState(() => _front = f),
      ),
      // the pages of each and their order (notes 111 and 114)
      for (final k in quotePageOrder.keys) ...[
        ArkaLabel('${pdfKindWord(k)} quote, its pages'),
        QuotePagesEditor(kind: k, pages: pages[k]!, enabled: _canEditSettings(ref), onChanged: (p) => setState(() => pages[k] = p)),
      ],
      const ArkaLabel('The words on the PDF'),
      for (final e in pdfWordDefaults.entries)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(e.value.$1, style: ArkaType.caption)),
              if (_words[e.key]!.text != e.value.$2)
                ArkaTap(onTap: () => setState(() => _words[e.key]!.text = e.value.$2), child: Text('Reset to default', style: ArkaType.caption.copyWith(color: ArkaColors.tint))),
            ]),
            const SizedBox(height: 4),
            ArkaInput(hint: e.value.$2, controller: _words[e.key], onChanged: (_) => setState(() {})),
          ]),
        ),
      saveButton(() => save({
            'pdf': kind,
            'front': front,
            'pages': {for (final k in quotePageOrder.keys) k: pages[k]},
            'words': {for (final e in pdfWordDefaults.entries) if (_words[e.key]!.text.trim() != e.value.$2 && _words[e.key]!.text.trim().isNotEmpty) e.key: _words[e.key]!.text.trim()},
          })),
    ]);
  }
}

class _MessagePane extends ConsumerStatefulWidget {
  const _MessagePane();

  @override
  ConsumerState<_MessagePane> createState() => _MessagePaneState();
}

class _MessagePaneState extends _SettingsPaneState<_MessagePane> {
  final _texts = <String, TextEditingController>{};
  String _focus = 'new';

  static const _kinds = {
    'new': ('The first quote to a customer', 'Quote Maker\'s message'),
    'revised': ('A changed quote, Rev 2', 'Says what changed'),
    'option': ('Another option, after one went', 'Says it is one more'),
    'again': ('The same quote again', 'Lost it, or a new last day'),
  };

  @override
  void dispose() {
    for (final c in _texts.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(quoteSettingsProvider).valueOrNull;
    if (s == null) return const SizedBox();
    for (final k in _kinds.keys) {
      _texts.putIfAbsent(k, () => TextEditingController(text: s.message(k)));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const ArkaCaption('Arka picks the text by itself from what went to that customer before. A word in braces is filled in, such as {name}.'),
      for (final e in _kinds.entries) ...[
        ArkaLabel(e.value.$1, trailing: Text(e.value.$2, style: ArkaType.caption)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Focus(
            onFocusChange: (f) => f ? setState(() => _focus = e.key) : null,
            child: ArkaTextArea(hint: 'The message', controller: _texts[e.key], lines: 5),
          ),
        ),
      ],
      const ArkaLabel('Put in a blank'),
      ArkaChips(children: [
        for (final b in messageBlanks.entries)
          ArkaChip(b.value, onTap: () {
            final c = _texts[_focus]!;
            final at = c.selection.isValid ? c.selection.baseOffset : c.text.length;
            c.text = '${c.text.substring(0, at)}{${b.key}}${c.text.substring(at)}';
            setState(() {});
          }),
      ]),
      saveButton(() => save({'messages': {for (final k in _kinds.keys) k: _texts[k]!.text.trim()}})),
    ]);
  }
}

class _NumbersPane extends ConsumerStatefulWidget {
  const _NumbersPane();

  @override
  ConsumerState<_NumbersPane> createState() => _NumbersPaneState();
}

class _NumbersPaneState extends _SettingsPaneState<_NumbersPane> {
  TextEditingController? _prefix, _digits, _next, _fy;

  @override
  void dispose() {
    for (final c in [_prefix, _digits, _next, _fy]) {
      c?.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(quoteSettingsProvider).valueOrNull;
    if (s == null) return const SizedBox();
    _prefix ??= TextEditingController(text: s.prefix);
    _digits ??= TextEditingController(text: '${s.digits}');
    _fy ??= TextEditingController(text: s.nextFy ?? '');
    _next ??= TextEditingController(text: s.next == null ? '' : '${s.next}');
    final sample = '${_prefix!.text}/${_fy!.text.isEmpty ? '26-27' : _fy!.text}/${(int.tryParse(_next!.text) ?? 1).toString().padLeft(int.tryParse(_digits!.text) ?? 4, '0')}';
    Widget field(String label, TextEditingController c, {bool number = false}) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: ArkaType.caption),
            const SizedBox(height: 4),
            ArkaInput(hint: label, controller: c, keyboardType: number ? TextInputType.number : null, onChanged: (_) => setState(() {})),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaNote(icon: ArkaIcons.quotes, kind: ArkaNoteKind.mint, strong: sample, text: 'is where that year\'s files start (or the one after the last given, if that is higher). Then -B for a second option, and Rev 2 for a sent quote that changed.'),
      field('The prefix', _prefix!),
      field('Digits in the number', _digits!, number: true),
      field('The year these numbers are for (April to March), such as 26-27', _fy!),
      field('The next number in that year', _next!, number: true),
      const ArkaCaption('Start above Quote Maker\'s last number of the year, so an old and a new quote never look alike. Each April the count starts again at 1. A number is never used twice.'),
      saveButton(() => save({
            'numbers': {
              'prefix': _prefix!.text.trim(),
              'digits': int.tryParse(_digits!.text.trim()) ?? 4,
              if (_fy!.text.trim().isNotEmpty) 'next_fy': _fy!.text.trim(),
              if (int.tryParse(_next!.text.trim()) != null) 'next': int.parse(_next!.text.trim()),
            },
          })),
    ]);
  }
}

class _CalcPane extends ConsumerStatefulWidget {
  const _CalcPane();

  @override
  ConsumerState<_CalcPane> createState() => _CalcPaneState();
}

class _CalcPaneState extends _SettingsPaneState<_CalcPane> {
  final _c = <String, TextEditingController>{};
  String? _rod;
  double? _len;

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(quoteSettingsProvider).valueOrNull;
    if (s == null) return const SizedBox();
    const subs = {'central_1kw': ('Central, 1 kW', 30000), 'central_2kw': ('Central, 2 kW', 60000), 'central_3kw': ('Central, 3 kW and above', 78000), 'state_1kw': ('UP state, 1 kW', 15000), 'state_2kw': ('UP state, 2 kW and above', 30000)};
    for (final e in subs.entries) {
      _c.putIfAbsent(e.key, () => TextEditingController(text: '${s.subsidy(e.key, e.value.$2)}'));
    }
    _c.putIfAbsent('gen', () => TextEditingController(text: '${s.perKwpYear}'));
    _c.putIfAbsent('pits', () => TextEditingController(text: '${s.earthPits}'));
    _c.putIfAbsent('office', () => TextEditingController(text: kwText(s.officeAboveKw)));
    final rod = _rod ?? s.earthRod;
    final len = _len ?? s.earthLength;
    Widget field(String label, String key) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Row(children: [
            Expanded(child: Text(label, style: ArkaType.body)),
            SizedBox(width: 140, child: ArkaInput(hint: label, controller: _c[key], keyboardType: TextInputType.number)),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const ArkaLabel('The subsidy, in rupees'),
      for (final e in subs.entries) field(e.value.$1, e.key),
      const ArkaLabel('The units'),
      field('Units a kW makes in a year, Agra', 'gen'),
      const ArkaCaption('Quote Maker\'s figure is 1,533: about 4.2 units a kW a day, on the Agra pattern month by month.'),
      const ArkaLabel('Earthing on a new quote'),
      ArkaSegmented<String>(items: const [ArkaSegment('copper', 'Copper bonded'), ArkaSegment('gi', 'GI')], selected: rod, margin: const EdgeInsets.symmetric(horizontal: 16), onSelect: (v) => setState(() => _rod = v)),
      const ArkaGap(8),
      ArkaSegmented<double>(items: const [ArkaSegment(2.0, '2 m rods'), ArkaSegment(3.0, '3 m rods')], selected: len, margin: const EdgeInsets.symmetric(horizontal: 16), onSelect: (v) => setState(() => _len = v)),
      const ArkaGap(8),
      field('Pits', 'pits'),
      const ArkaLabel('Who makes it'),
      field('Arka suggests the office above (kW)', 'office'),
      saveButton(() => save({
            'subsidy': {for (final k in subs.keys) k: int.tryParse(_c[k]!.text.replaceAll(',', '').trim()) ?? subs[k]!.$2},
            'generation': {'per_kwp_year': int.tryParse(_c['gen']!.text.replaceAll(',', '').trim()) ?? 1533},
            'earthing': {'rod': rod, 'length_m': len, 'pits': int.tryParse(_c['pits']!.text.trim()) ?? 3},
            'office_above_kw': double.tryParse(_c['office']!.text.trim()) ?? 10,
          })),
    ]);
  }
}

class _PaymentsPane extends ConsumerStatefulWidget {
  const _PaymentsPane();

  @override
  ConsumerState<_PaymentsPane> createState() => _PaymentsPaneState();
}

class _PaymentsPaneState extends _SettingsPaneState<_PaymentsPane> {
  List<int>? _own;
  List<int>? _loan;

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(quoteSettingsProvider).valueOrNull;
    if (s == null) return const SizedBox();
    final own = _own ??= [...s.payments];
    final loan = _loan ??= [...s.loan];
    Widget stepRow(String label, List<int> list, int i) => ArkaCell(
          title: label,
          subtitle: '${list[i]}%',
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            ArkaIconButton(icon: Icons.remove, onPressed: list[i] >= 5 ? () => setState(() => list[i] -= 5) : null),
            ArkaIconButton(icon: Icons.add, onPressed: list[i] <= 95 ? () => setState(() => list[i] += 5) : null),
          ]),
        );
    final ownSum = own.fold<int>(0, (a, b) => a + b), loanSum = loan.fold<int>(0, (a, b) => a + b);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const ArkaLabel('Own funds, in three payments'),
      ArkaGroup(inset: ArkaInset.none, children: [stepRow('At booking', own, 0), stepRow('Before dispatch', own, 1), stepRow('After installation', own, 2)]),
      if (ownSum != 100) ArkaCaption('They come to $ownSum%: make them 100%.'),
      const ArkaLabel('A bank loan, in two'),
      ArkaGroup(inset: ArkaInset.none, children: [stepRow('From the bank loan', loan, 0), stepRow('His own share', loan, 1)]),
      if (loanSum != 100) ArkaCaption('They come to $loanSum%: make them 100%.'),
      saveButton(ownSum != 100 || loanSum != 100
          ? null
          : () => save({
                'payments': {'booking': own[0], 'dispatch': own[1], 'after': own[2]},
                'loan': {'bank': loan[0], 'own': loan[1]},
              })),
    ]);
  }
}
