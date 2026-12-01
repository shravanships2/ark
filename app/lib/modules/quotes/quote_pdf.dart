import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../leads/leads_time.dart' show OfficeTime;
import 'quote_engine.dart';
import 'quote_models.dart';
import 'quote_rules.dart';
import 'quote_words.dart';

/// The quote PDF, drawn by Arka in the approved Sunlit design (design/new-look/quote; requests R44 to R49, and R73 for
/// the cover): Short, four pages (the cover; the price with what it buys, the savings and how he pays; every part with
/// the warranty band; the six steps), the default; Full, five pages (the cover; the system and why each part; the
/// savings; the price and payment; the next steps and the terms). The same on the phone and the PC, with no network. The design's sizes are pixels of an A4 page 794 wide;
/// [_u] turns them into the PDF's points.

/// Everything a quote's PDF prints, gathered from the option, the lead and Settings.
class QuoteDoc {
  const QuoteDoc({
    required this.quoteNo,
    required this.date,
    required this.validUntil,
    required this.customer,
    required this.place,
    required this.draft,
    required this.figures,
    required this.execName,
    this.execPhone,
    this.discom,
    this.connection,
    this.monthlyBill,
    this.companyName = 'ST Green Energy',
    this.companyAddress = '',
    this.companyPhones = const [],
    this.gstin = '',
    this.words = const {},
    this.kind = 'short',
  });

  final String quoteNo;
  final DateTime date;
  final DateTime validUntil;
  final String customer;
  final String place;
  final QuoteDraft draft;
  final QuoteFigures figures;
  final String execName;
  final String? execPhone;
  final String? discom;
  final String? connection;
  final double? monthlyBill;
  final String companyName;
  final String companyAddress;
  final List<String> companyPhones;
  final String gstin;
  final Map<String, String> words;
  final String kind;

  String word(String key, [Map<String, String> fill = const {}]) {
    var w = words[key] ?? pdfWordDefaults[key]?.$2 ?? '';
    fill.forEach((k, v) => w = w.replaceAll('{$k}', v));
    return w;
  }

  String get phone => (execPhone != null && execPhone!.trim().isNotEmpty) ? execPhone! : (companyPhones.isEmpty ? '' : companyPhones.first);
}

/// The fonts and pictures, read once from the app's assets.
class QuotePdfAssets {
  QuotePdfAssets._(this.regular, this.medium, this.bold, this.images);

  final pw.Font regular;
  final pw.Font medium;
  final pw.Font bold;
  final Map<String, pw.MemoryImage> images;

  static QuotePdfAssets? _cache;

  static const _pictures = [
    'logo', 'part-panel', 'part-inverter', 'part-structure', 'part-cable', 'part-dbbox', 'part-earth', 'part-battery', 'part-executive',
    'icon-coin', 'icon-calendar', 'icon-sun', 'icon-shield', 'icon-search', 'icon-clipboard', 'icon-bolt', 'icon-helmet', 'icon-swap',
    'icon-bank', 'icon-house', 'icon-phone',
  ];

  static Future<QuotePdfAssets> load() async {
    if (_cache != null) return _cache!;
    Future<pw.Font> font(String f) async => pw.Font.ttf(await rootBundle.load('assets/fonts/quote/$f'));
    final images = <String, pw.MemoryImage>{};
    for (final name in _pictures) {
      final b = await rootBundle.load('assets/quote/$name.png');
      images[name] = pw.MemoryImage(b.buffer.asUint8List());
    }
    final wa = await rootBundle.load('assets/brand/whatsapp.png');
    images['whatsapp'] = pw.MemoryImage(wa.buffer.asUint8List());
    return _cache = QuotePdfAssets._(await font('Poppins-Regular.ttf'), await font('Poppins-Medium.ttf'), await font('Poppins-Bold.ttf'), images);
  }
}

double _u(num px) => px * 0.75;

final _deep = PdfColor.fromHex('#1B5E20');
final _forest = PdfColor.fromHex('#2E7D32');
final _gold = PdfColor.fromHex('#F9B233');
final _cream = PdfColor.fromHex('#FFFBED');
final _ink = PdfColor.fromHex('#17231B');
final _ink2 = PdfColor.fromHex('#44524A');
final _ink3 = PdfColor.fromHex('#5F6B64');
final _line = PdfColor.fromHex('#DDE5DD');
final _soft = PdfColor.fromHex('#F1F7F1');
final _creamLine = PdfColor.fromHex('#F0E2B6');
final _paleGold = PdfColor.fromHex('#FFF3D6');
final _brown = PdfColor.fromHex('#6B4700');
final _heroLine = PdfColor.fromHex('#CFE8D0');
final _goldWord = PdfColor.fromHex('#FFD98A');
final _white = PdfColors.white;

const _tickSvg = '<svg viewBox="0 0 24 24"><path d="M20 6 9 17l-5-5" fill="none" stroke="#2E7D32" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/></svg>';
const _arrowSvg = '<svg viewBox="0 0 24 24"><path d="M5 12h14M13 6l6 6-6 6" fill="none" stroke="#2E7D32" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/></svg>';
String _phoneSvg(String color) => '<svg viewBox="0 0 24 24"><path d="M22 16.92v3a2 2 0 0 1-2.18 2 19.79 19.79 0 0 1-8.63-3.07 19.5 19.5 0 0 1-6-6 '
    '19.79 19.79 0 0 1-3.07-8.67A2 2 0 0 1 4.11 2h3a2 2 0 0 1 2 1.72 12.84 12.84 0 0 0 .7 2.81 2 2 0 0 1-.45 2.11L8.09 9.91a16 16 0 0 0 6 6l1.27-1.27'
    'a2 2 0 0 1 2.11-.45 12.84 12.84 0 0 0 2.81.7A2 2 0 0 1 22 16.92z" fill="none" stroke="$color" stroke-width="2" stroke-linecap="round" '
    'stroke-linejoin="round"/></svg>';

/// How wide the bold figures of Poppins are, in ems, so a long amount keeps inside its box (from the design).
const _boldEm = {'0': 0.652, '1': 0.376, '2': 0.571, '3': 0.605, '4': 0.677, '5': 0.65, '6': 0.637, '7': 0.535, '8': 0.648, '9': 0.615, ',': 0.287, '.': 0.282, ' ': 0.212, '%': 0.87, '₹': 0.635};

/// [s] on two lines of about one length, broken between words: "Shri Ramesh Chandra" over "Saxena Agarwal Ji",
/// not one word left alone on the second line.
String _twoLines(String s) {
  final words = s.trim().split(RegExp(r'\s+'));
  if (words.length < 2) return s;
  var best = 1, shortest = s.length;
  for (var i = 1; i < words.length; i++) {
    final longer = math.max(words.sublist(0, i).join(' ').length, words.sublist(i).join(' ').length);
    if (longer < shortest) {
      best = i;
      shortest = longer;
    }
  }
  return '${words.sublist(0, best).join(' ')}\n${words.sublist(best).join(' ')}';
}

/// How wide [t] is in bold figures, in ems.
double _em(String t) => t.split('').fold(0.0, (w, ch) => w + (_boldEm[ch] ?? 0.66));

double _fit(List<String> texts, double room, double biggest) {
  var widest = 0.0;
  for (final t in texts) {
    final w = _em(t);
    if (w > widest) widest = w;
  }
  final size = widest == 0 ? biggest : (room / widest).floorToDouble();
  return size < biggest ? size : biggest;
}

/// Builds the PDF of [doc]: Short or Full as [QuoteDoc.kind] says.
Future<Uint8List> buildQuotePdf(QuoteDoc doc) async {
  final a = await QuotePdfAssets.load();
  final b = _Builder(doc, a);
  final pdf = pw.Document(title: 'ST Green quote ${quoteNoShort(doc.quoteNo)}', author: doc.companyName, creator: 'Arka');
  final pages = doc.kind == 'full' ? [b.cover(), b.system(), b.savings(), b.price(), b.next(full: true)] : [b.cover(), b.yourPrice(), b.parts(), b.next()];
  for (var i = 0; i < pages.length; i++) {
    final n = i + 1, body = pages[i];
    pdf.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: pw.EdgeInsets.zero,
      theme: pw.ThemeData.withFont(base: a.regular, bold: a.bold),
      build: (ctx) => pw.Container(
        color: _white,
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
          body,
          pw.Spacer(),
          if (n == 1) b.coverStrip(),
          b.foot(n, pages.length, gst: n == pages.length),
        ]),
      ),
    ));
  }
  return pdf.save();
}

class _Builder {
  _Builder(this.doc, this.a);

  final QuoteDoc doc;
  final QuotePdfAssets a;

  QuoteDraft get d => doc.draft;
  QuoteFigures get f => doc.figures;
  bool get hybrid => d.isHybrid;
  bool get subsidy => f.subsidy > 0;
  String get firstName => doc.execName.split(' ').first;

  pw.TextStyle t(double px, {int w = 400, PdfColor? color, double? spacing}) => pw.TextStyle(
        font: w >= 600 ? a.bold : (w == 500 ? a.medium : a.regular),
        fontSize: _u(px),
        color: color ?? _ink,
        letterSpacing: spacing == null ? null : _u(px) * spacing,
      );

  pw.Widget text(String s, double px, {int w = 400, PdfColor? color, pw.TextAlign? align, double? spacing}) =>
      pw.Text(s, style: t(px, w: w, color: color, spacing: spacing), textAlign: align);

  pw.Widget cap(String s, {PdfColor? color, double px = 12.5}) => text(s.toUpperCase(), px, w: 600, color: color ?? _forest, spacing: 0.11);

  pw.Widget img(String name, double px) => pw.Image(a.images[name]!, width: _u(px), height: _u(px), fit: pw.BoxFit.contain);

  // A pill's radius is half its height, exactly: the pdf package draws a radius larger than that as crossing
  // curves across the page.
  // (centred with a width factor of 1, so a pill in a Wrap stays as wide as its words)
  pw.Widget pill(String s) => pw.Container(
        height: _u(22),
        padding: pw.EdgeInsets.symmetric(horizontal: _u(11)),
        decoration: pw.BoxDecoration(border: pw.Border.all(color: _line, width: 0.75), borderRadius: pw.BorderRadius.circular(_u(11))),
        child: pw.Align(widthFactor: 1, child: text(s, 12, w: 500, color: _ink2)),
      );

  pw.Widget gap(double px) => pw.SizedBox(height: _u(px));

  pw.EdgeInsets get side => pw.EdgeInsets.symmetric(horizontal: _u(48));

  // ------------------------------------------------------------------ the frame
  pw.Widget head() => pw.Column(children: [
        pw.Padding(
          padding: pw.EdgeInsets.fromLTRB(_u(48), _u(26), _u(48), _u(16)),
          child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
            pw.Image(a.images['logo']!, height: _u(36)),
            pw.RichText(
              text: pw.TextSpan(children: [
                pw.TextSpan(text: quoteNoShort(doc.quoteNo), style: t(13.5, w: 600)),
                pw.TextSpan(text: ' · ${doc.customer}', style: t(13.5, color: _ink2)),
              ]),
            ),
          ]),
        ),
        pw.Padding(padding: side, child: pw.Container(height: 0.75, color: _line)),
      ]);

  pw.Widget foot(int n, int total, {bool gst = false}) {
    final bits = [doc.companyAddress, ...doc.companyPhones, if (gst && doc.gstin.isNotEmpty) 'GSTIN ${doc.gstin}'].where((s) => s.trim().isNotEmpty).join(' · ');
    return pw.Padding(
      padding: pw.EdgeInsets.fromLTRB(_u(48), 0, _u(48), _u(24)),
      child: pw.Column(children: [
        pw.Container(height: 0.75, color: _line),
        gap(11),
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Expanded(
            child: pw.RichText(
              text: pw.TextSpan(children: [
                pw.TextSpan(text: doc.companyName, style: t(12.5, w: 600, color: _forest)),
                if (bits.isNotEmpty) pw.TextSpan(text: ' · $bits', style: t(12.5, color: _ink3)),
              ]),
            ),
          ),
          pw.SizedBox(width: _u(16)),
          text('Page $n of $total', 12.5, color: _ink3),
        ]),
      ]),
    );
  }

  pw.Widget title(String label, String big, {String? lead, pw.Widget? right}) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [cap(label), if (right != null) right]),
        gap(6),
        text(big, 30, w: 600),
        if (lead != null) ...[gap(8), text(lead, 16, color: _ink2)],
      ]);

  pw.Widget body(List<pw.Widget> blocks, {double gapPx = 18, double top = 26}) => pw.Padding(
        padding: pw.EdgeInsets.fromLTRB(_u(48), _u(top), _u(48), 0),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < blocks.length; i++) ...[if (i > 0) gap(gapPx), blocks[i]],
        ]),
      );

  pw.Widget callButton({bool dark = true}) {
    final c = dark ? '#FFFFFF' : '#2E7D32';
    final phone = doc.phone;
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    final box = pw.Container(
      padding: pw.EdgeInsets.symmetric(horizontal: _u(16), vertical: _u(11)),
      decoration: pw.BoxDecoration(color: dark ? _forest : _white, borderRadius: pw.BorderRadius.circular(_u(12))),
      child: pw.Row(mainAxisSize: pw.MainAxisSize.min, children: [
        pw.SvgImage(svg: _phoneSvg(c), width: _u(17), height: _u(17)),
        pw.SizedBox(width: _u(8)),
        text(phone.isEmpty ? 'Call us' : 'Call $phone', 15, w: 600, color: dark ? _white : _deep),
      ]),
    );
    return digits.isEmpty ? box : pw.UrlLink(destination: 'tel:+91$digits', child: box);
  }

  pw.Widget waButton({PdfColor? border}) {
    final digits = doc.phone.replaceAll(RegExp(r'\D'), '');
    final box = pw.Container(
      padding: pw.EdgeInsets.fromLTRB(_u(8), _u(7), _u(14), _u(7)),
      decoration: pw.BoxDecoration(color: _white, borderRadius: pw.BorderRadius.circular(_u(12)), border: pw.Border.all(color: border ?? _line, width: 0.75)),
      child: pw.Row(mainAxisSize: pw.MainAxisSize.min, children: [
        img('whatsapp', 28),
        pw.SizedBox(width: _u(8)),
        text('WhatsApp', 15, w: 600),
      ]),
    );
    return digits.isEmpty ? box : pw.UrlLink(destination: 'https://wa.me/91$digits', child: box);
  }

  // ------------------------------------------------------------------ page 1: the cover (request R73, note 108)
  // Who the quote is for, the system, and what it does to the bill: no price on the face ("a lot to digest"). The price
  // has a page of its own: page 2 of the short quote, page 4 of the full one. The executive's strip sits at the foot of
  // the page ([coverStrip], placed by buildQuotePdf). The board: design/new-look/quote/cover/Cover1Sunlit.png.

  /// The sky behind the house: one radial gradient from the sun's glow to cream and a pale white (the pdf package
  /// draws no see-through gradients). The board draws the same (design/new-look/quote/gen/qcover.py, SKY_STOPS).
  static const _sky = <(String, double)>[
    ('#FCD283', 0.0), ('#FDE2A6', 0.15), ('#FEEDC6', 0.26), ('#FFF4DA', 0.38), ('#FFF9EA', 0.60), ('#FFFBF1', 0.82), ('#F9FAF2', 1.0),
  ];

  pw.Widget cover() {
    const w = 698.0;
    final nameSize = doc.customer.length * 0.62 * 40 <= w ? 40.0 : 34.0;
    // a name on two lines takes its room from the picture, so the page keeps its foot
    final twoLines = doc.customer.length * 0.62 * 34 > w;
    final heroH = twoLines ? 432.0 : 470.0, house = twoLines ? 360.0 : 390.0;
    final houseLeft = (w - house) / 2 + house * 0.04, houseTop = heroH - 34 - house;
    // the glow sits behind the house's own sun
    final glowX = houseLeft + house * 0.811 + 12, glowY = houseTop + house * 0.169 + 38;
    final dates = '${DateFormat('d MMM yyyy').format(doc.date)} · Valid until ${DateFormat('d MMM yyyy').format(doc.validUntil)}';
    final top = pw.Padding(
      padding: pw.EdgeInsets.fromLTRB(_u(48), _u(28), _u(48), _u(18)),
      child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Image(a.images['logo']!, height: _u(46)),
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
          text('Quotation ${doc.quoteNo}', 13, w: 600, color: _ink2),
          gap(2),
          text(dates, 12.5, color: _ink3),
        ]),
      ]),
    );
    final chip = pw.Container(
      height: _u(38),
      padding: pw.EdgeInsets.fromLTRB(_u(8), 0, _u(15), 0),
      decoration: pw.BoxDecoration(color: _white, borderRadius: pw.BorderRadius.circular(_u(19)), border: pw.Border.all(color: _line, width: 0.75)),
      child: pw.Row(mainAxisSize: pw.MainAxisSize.min, children: [
        img('icon-shield', 26),
        pw.SizedBox(width: _u(8)),
        text('PM Surya Ghar, with the subsidy', 13, w: 600, color: _deep),
      ]),
    );
    final hero = pw.Padding(
      padding: pw.EdgeInsets.fromLTRB(_u(48), _u(2), _u(48), 0),
      child: pw.Container(
        height: _u(heroH),
        decoration: pw.BoxDecoration(
          borderRadius: pw.BorderRadius.circular(_u(28)),
          gradient: pw.RadialGradient(
            center: pw.Alignment(glowX / (w / 2) - 1, 1 - glowY / (heroH / 2)),
            radius: 560 / math.min(w, heroH),
            colors: [for (final s in _sky) PdfColor.fromHex(s.$1)],
            stops: [for (final s in _sky) s.$2],
          ),
        ),
        child: pw.ClipRRect(
          horizontalRadius: _u(28),
          verticalRadius: _u(28),
          child: pw.Stack(overflow: pw.Overflow.clip, children: [
            pw.Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: pw.Container(
                height: _u(124),
                decoration: pw.BoxDecoration(
                  gradient: pw.LinearGradient(begin: pw.Alignment.topCenter, end: pw.Alignment.bottomCenter, colors: [PdfColor.fromHex('#E4F1E2'), PdfColor.fromHex('#D2E8D2')]),
                ),
              ),
            ),
            pw.Positioned(left: _u(houseLeft), top: _u(houseTop), child: img('icon-house', house)),
            if (subsidy) pw.Positioned(left: _u(26), bottom: _u(26), child: chip),
          ]),
        ),
      ),
    );
    final name = pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      cap(doc.word('cover_label')),
      gap(7),
      text(twoLines ? _twoLines(doc.customer) : doc.customer, nameSize, w: 600),
      gap(5),
      text(doc.place, 16.5, color: _ink2),
    ]);
    final system = pw.Container(
      padding: pw.EdgeInsets.fromLTRB(_u(20), _u(18), _u(20), _u(16)),
      decoration: pw.BoxDecoration(borderRadius: pw.BorderRadius.circular(_u(20)), border: pw.Border.all(color: _line, width: 0.75)),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        cap('Your system', color: _ink3, px: 12),
        gap(6),
        pw.RichText(
          text: pw.TextSpan(children: [
            pw.TextSpan(text: kwText(f.kwp > 0 ? f.kwp : (d.systemKw ?? 0)), style: t(54, w: 700, color: _deep)),
            pw.TextSpan(text: ' kW', style: t(25, w: 600, color: _deep)),
          ]),
        ),
        gap(2),
        text('rooftop solar, ${systemTypeLower(d.systemType)}', 14.5, color: _ink2),
      ]),
    );
    final bill = pw.Container(
      padding: pw.EdgeInsets.fromLTRB(_u(20), _u(18), _u(20), _u(16)),
      decoration: pw.BoxDecoration(color: _soft, borderRadius: pw.BorderRadius.circular(_u(20))),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: _billFigure()),
    );
    // the two cards keep one height
    final band = pw.SizedBox(
      height: _u(160),
      child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Expanded(flex: 10, child: system),
        pw.SizedBox(width: _u(14)),
        pw.Expanded(flex: 13, child: bill),
      ]),
    );
    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [top, hero, body([name, band], gapPx: 26, top: 32)]);
  }

  /// The cover's promise: the monthly bill before and after solar, or the saving when the quote has no bill.
  List<pw.Widget> _billFigure() {
    final before = doc.monthlyBill ?? f.billBefore;
    if (!f.billOn || before <= 0 || f.billAfter >= before) {
      final save = inr(f.saveMonth);
      return [
        cap('Saves about', color: _ink3, px: 12),
        gap(6),
        pw.RichText(
          text: pw.TextSpan(children: [
            pw.TextSpan(text: save, style: t(_fit([save], 250, 46), w: 700, color: _deep)),
            pw.TextSpan(text: ' a month', style: t(18, w: 500, color: _ink2)),
          ]),
        ),
        gap(4),
        text('on your bill. An estimate', 14.5, color: _ink2),
      ];
    }
    // the two figures share the card's 346 px with the arrow (54 px): both a little smaller when the bill is big
    final was = inr(before), now = inr(f.billAfter);
    final wide = _em(was) * 26 + _em(now) * 46;
    final k = wide + 54 > 346 ? (346 - 54) / wide : 1.0;
    return [
      cap('Your monthly bill', color: _ink3, px: 12),
      gap(8),
      pw.Row(children: [
        pw.Text(was, style: t(26 * k, w: 600, color: _ink3).copyWith(decoration: pw.TextDecoration.lineThrough, decorationColor: _ink3, decorationThickness: 1.6)),
        pw.SizedBox(width: _u(12)),
        pw.SvgImage(svg: _arrowSvg, width: _u(30), height: _u(30)),
        pw.SizedBox(width: _u(12)),
        text(now, 46 * k, w: 700, color: _deep),
      ]),
      gap(4),
      text('about, after solar. An estimate', 14.5, color: _ink2),
    ];
  }

  /// The executive, with Call and WhatsApp, at the foot of the cover.
  pw.Widget coverStrip() => pw.Padding(
        padding: pw.EdgeInsets.fromLTRB(_u(48), 0, _u(48), _u(26)),
        child: pw.Container(
          padding: pw.EdgeInsets.fromLTRB(_u(16), _u(14), _u(14), _u(14)),
          decoration: pw.BoxDecoration(color: _cream, borderRadius: pw.BorderRadius.circular(_u(18)), border: pw.Border.all(color: _creamLine, width: 0.75)),
          child: pw.Row(children: [
            pw.Container(
              width: _u(52),
              height: _u(52),
              alignment: pw.Alignment.center,
              decoration: pw.BoxDecoration(color: _white, shape: pw.BoxShape.circle, border: pw.Border.all(color: _creamLine, width: 0.75)),
              child: img('part-executive', 42),
            ),
            pw.SizedBox(width: _u(12)),
            pw.Expanded(
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                text(doc.execName, 18, w: 600),
                text('Your sales executive', 13.5, color: _ink2),
              ]),
            ),
            callButton(),
            pw.SizedBox(width: _u(10)),
            waButton(border: _creamLine),
          ]),
        ),
      );

  // ------------------------------------------------------------------ short page 2: your price (note 108)
  // The sum, what the price buys, what it does for him and how he pays us: the money in one place.
  pw.Widget yourPrice() => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        head(),
        body([
          title(doc.word('price_label'), subsidy ? 'You pay ${inr(f.pay)}.\nThe government sends you ${inr(f.subsidy)}.' : 'You pay ${inr(f.pay)}, with GST and fitting.'),
          _sum(),
          _inThisQuote('What the price buys'),
          _estimates(),
          _payBand(),
        ], gapPx: 34, top: 26),
      ]);

  /// The sum: what he pays us, the subsidy to his bank, his net cost.
  pw.Widget _sum() {
    final amounts = [inr(f.pay), if (subsidy) inr(f.subsidy), inr(subsidy ? f.net : f.pay)];
    final money = _fit(amounts, 168, 34);
    pw.Widget cell(String label, String amount, String note, {bool goldBox = false}) => pw.Expanded(
          child: pw.Container(
            padding: goldBox ? pw.EdgeInsets.fromLTRB(_u(14), _u(12), _u(14), _u(12)) : pw.EdgeInsets.fromLTRB(_u(6), _u(12), _u(2), _u(12)),
            decoration: goldBox ? pw.BoxDecoration(color: _gold, borderRadius: pw.BorderRadius.circular(_u(14))) : null,
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              text(label.toUpperCase(), 12, w: 600, color: goldBox ? _ink : _ink3, spacing: 0.06),
              gap(3),
              text(amount, money, w: 700),
              gap(3),
              text(note, 13, color: goldBox ? _ink : _ink2),
            ]),
          ),
        );
    pw.Widget op(String kind) => pw.Container(
          width: _u(30),
          height: _u(30),
          alignment: pw.Alignment.center,
          margin: pw.EdgeInsets.symmetric(horizontal: _u(5)),
          decoration: pw.BoxDecoration(color: _soft, shape: pw.BoxShape.circle),
          child: text(kind == 'minus' ? '-' : '=', 18, w: 700, color: _forest),
        );
    final off = f.discount > 0 ? 'With GST,\nafter ${inr(f.discount)} off' : 'With GST\nand fitting';
    return pw.Container(
      padding: pw.EdgeInsets.fromLTRB(_u(20), _u(18), _u(20), _u(14)),
      decoration: pw.BoxDecoration(color: _white, borderRadius: pw.BorderRadius.circular(_u(20)), border: pw.Border.all(color: _line, width: 0.75)),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: subsidy
            ? [
                cell('You pay ST Green', inr(f.pay), off),
                op('minus'),
                cell('Subsidy to your bank', inr(f.subsidy), '${inr(f.central)} central\n${inr(f.state)} UP state'),
                op('equals'),
                cell('Your net cost', inr(f.net), 'After both subsidies\nreach your bank', goldBox: true),
              ]
            : [
                cell('You pay ST Green', inr(f.pay), off),
                pw.SizedBox(width: _u(12)),
                cell('Your net cost', inr(f.pay), 'No subsidy on this quote', goldBox: true),
              ]),
        if (subsidy) ...[
          gap(14),
          pw.Container(height: 0.75, color: _line),
          gap(11),
          pw.Row(children: [img('icon-shield', 28), pw.SizedBox(width: _u(10)), pw.Expanded(child: text(doc.word('subsidy_note'), 13.5, color: _ink2))]),
        ],
      ]),
    );
  }

  /// What it does for him: the saving, the payback and the units, as estimates.
  pw.Widget _estimates() {
    pw.Widget est(String icon, String label, String big, String unit, String sub) {
      final size = _fit([big], 186 - (unit.isEmpty ? 0 : unit.length * 15 * 0.56 + 7), 32);
      return pw.Expanded(
        child: pw.Container(
          padding: pw.EdgeInsets.fromLTRB(_u(18), _u(18), _u(18), _u(16)),
          decoration: pw.BoxDecoration(color: _soft, borderRadius: pw.BorderRadius.circular(_u(16))),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Row(children: [img(icon, 44), pw.SizedBox(width: _u(10)), pw.Expanded(child: text(label, 14.5, color: _ink2))]),
            gap(10),
            pw.RichText(
              text: pw.TextSpan(children: [
                pw.TextSpan(text: big, style: t(size, w: 700)),
                if (unit.isNotEmpty) pw.TextSpan(text: ' $unit', style: t(15, w: 500, color: _ink2)),
              ]),
            ),
            gap(1),
            text(sub, 13.5, color: _ink3),
          ]),
        ),
      );
    }

    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [cap('What it does for you'), pill('Estimates, not guarantees')]),
      gap(12),
      // the three cards keep one height
      pw.SizedBox(
        height: _u(158),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
          est('icon-coin', 'Saves about', inr(f.saveMonth), 'a month', doc.monthlyBill == null ? 'on your bill' : 'on your ${inr(doc.monthlyBill!)} bill'),
          pw.SizedBox(width: _u(12)),
          est('icon-calendar', 'Pays for itself in about', f.payback > 0 ? f.paybackShort : '-', '', 'then the savings are yours'),
          pw.SizedBox(width: _u(12)),
          est('icon-sun', 'Makes about', indian((f.yearUnits / 10).round() * 10), 'units', 'a year, about ${f.dayUnits.toStringAsFixed(1)} a day'),
        ]),
      ),
    ]);
  }

  pw.Widget _inThisQuote(String label) {
    final (pl, pd) = partLines(d, 'panel');
    final (il, idt) = partLines(d, 'inverter');
    final st = d.part('structure');
    pw.Widget c(String label, String big, String small, {bool last = false}) => pw.Expanded(
          child: pw.Container(
            padding: pw.EdgeInsets.symmetric(horizontal: _u(14), vertical: _u(12)),
            decoration: last ? null : pw.BoxDecoration(border: pw.Border(right: pw.BorderSide(color: _line, width: 0.75))),
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              cap(label, color: _ink3, px: 12),
              gap(3),
              // a long line ("10 × Waaree 540 W") a size smaller, so it keeps to one line
              text(big, big.length > 15 ? 13.5 : 15, w: 600),
              text(small, 12.5, color: _ink2),
            ]),
          ),
        );
    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      cap(label),
      gap(10),
      pw.Container(
        decoration: pw.BoxDecoration(borderRadius: pw.BorderRadius.circular(_u(16)), border: pw.Border.all(color: _line, width: 0.75)),
        child: pw.Row(children: [
          c('Panels', pl, pd),
          c('Inverter', il, idt),
          c('Structure', '${materialShort(st?['material'] as String?)}${st?['width_mm'] != null ? ', ${st!['width_mm']} mm' : ''}', st == null ? '' : 'legs ${legsWord(st['height'] as String?)}'),
          c('Paperwork', subsidy ? 'Net meter, subsidy' : 'Net meter', 'done by us', last: true),
        ]),
      ),
    ]);
  }

  // ------------------------------------------------------------------ short page 2: the parts
  List<String> get _partKeys => [for (final k in quotePartOrder) if (k != 'battery' || hybrid) k];

  pw.Widget parts() {
    final keys = _partKeys;
    final tight = keys.length > 6;
    final art = tight ? 48.0 : 52.0, pad = tight ? 10.0 : 13.0;
    pw.Widget cols(pw.Widget a1, pw.Widget b1, pw.Widget c1) => pw.Row(children: [
          pw.SizedBox(width: _u(60), child: pw.Center(child: a1)),
          pw.SizedBox(width: _u(18)),
          pw.SizedBox(width: _u(190), child: b1),
          pw.SizedBox(width: _u(18)),
          pw.Expanded(child: c1),
        ]);
    final rows = <pw.Widget>[
      pw.Container(
        padding: pw.EdgeInsets.symmetric(horizontal: _u(20), vertical: _u(11)),
        // the pdf package draws a radius only with a border on every side: the line under the head is its own
        decoration: pw.BoxDecoration(
          color: _soft,
          borderRadius: pw.BorderRadius.only(topLeft: pw.Radius.circular(_u(18)), topRight: pw.Radius.circular(_u(18))),
        ),
        child: cols(pw.SizedBox(), cap('The part', color: _ink3, px: 12), cap('What we fit', color: _ink3, px: 12)),
      ),
      pw.Container(height: 0.75, color: _line),
    ];
    for (var i = 0; i < keys.length; i++) {
      final (line, detail) = partLines(d, keys[i]);
      rows.add(pw.Container(
        padding: pw.EdgeInsets.symmetric(horizontal: _u(20), vertical: _u(pad)),
        decoration: pw.BoxDecoration(border: i == keys.length - 1 ? null : pw.Border(bottom: pw.BorderSide(color: _line, width: 0.75))),
        child: cols(
          img('part-${partPicture(keys[i])}', art),
          text(partName(keys[i]), 16, w: 600, color: _forest),
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            text(line, 18, w: 600),
            if (detail.isNotEmpty) text(detail, 14, color: _ink2),
          ]),
        ),
      ));
    }
    final table = pw.Container(
      decoration: pw.BoxDecoration(borderRadius: pw.BorderRadius.circular(_u(18)), border: pw.Border.all(color: _line, width: 0.75)),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: rows),
    );
    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      head(),
      body([
        title(doc.word('parts_label'), doc.word('parts_title')),
        table,
        _warrantyBand(),
        _strip(),
        _compare(keys.length),
      ], gapPx: 22, top: 24),
    ]);
  }

  pw.Widget _warrantyBand() {
    final cells = <(String, String?, String)>[
      ('Solar panels', _years(warrantyYears(d, 'panel', power: true)), [
        if (warrantyYears(d, 'panel', power: true) != null) 'on power',
        if (warrantyYears(d, 'panel') != null) '${kwText(warrantyYears(d, 'panel')!)} on the product',
      ].join(', ')),
      ('Inverter', _years(warrantyYears(d, 'inverter')), '${d.part('inverter')?['brand'] ?? 'The maker'}\'s own warranty'),
      ('Structure', _years(warrantyYears(d, 'structure')), 'on the ${materialShort(d.part('structure')?['material'] as String?)} structure'),
      if (hybrid) ('Battery', _years(warrantyYears(d, 'battery')), 'on the ${d.part('battery')?['brand'] ?? ''} battery'),
    ].where((c) => c.$2 != null).toList();
    if (cells.isEmpty) return pw.SizedBox();
    final narrow = cells.length > 3;
    final edge = PdfColor.fromHex('#EBD9A5');
    return pw.Container(
      padding: pw.EdgeInsets.fromLTRB(_u(16), _u(14), _u(6), _u(14)),
      decoration: pw.BoxDecoration(color: _paleGold, borderRadius: pw.BorderRadius.circular(_u(18)), border: pw.Border.all(color: PdfColor.fromHex('#F3D48A'), width: 0.75)),
      child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
        pw.SizedBox(
          width: _u(narrow ? 104 : 122),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [img('icon-shield', 34), gap(4), cap('Warranty', color: _brown)]),
        ),
        for (final c in cells)
          pw.Expanded(
            child: pw.Container(
              padding: pw.EdgeInsets.fromLTRB(_u(narrow ? 12 : 16), _u(1), _u(narrow ? 12 : 16), 0),
              decoration: pw.BoxDecoration(border: pw.Border(left: pw.BorderSide(color: edge, width: 0.75))),
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                text(c.$1, 13.5, w: 600, color: _brown),
                text(c.$2!, 23, w: 700),
                text(c.$3, 12.5, color: _ink2),
              ]),
            ),
          ),
      ]),
    );
  }

  String? _years(double? y) => y == null || y <= 0 ? null : '${kwText(y)} years';

  pw.Widget _strip() => pw.Container(
        padding: pw.EdgeInsets.symmetric(horizontal: _u(18), vertical: _u(14)),
        decoration: pw.BoxDecoration(color: _deep, borderRadius: pw.BorderRadius.circular(_u(18))),
        child: pw.Row(children: [
          pw.Container(width: _u(52), height: _u(52), alignment: pw.Alignment.center, decoration: pw.BoxDecoration(color: _white, shape: pw.BoxShape.circle), child: img('icon-helmet', 36)),
          pw.SizedBox(width: _u(14)),
          pw.Expanded(
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              text(doc.word('strip_title'), 17.5, w: 600, color: _white),
              gap(1),
              text(doc.word('strip_sub'), 13.5, color: _heroLine),
            ]),
          ),
          pw.SizedBox(width: _u(14)),
          text(doc.word('tagline'), 14, w: 600, color: _goldWord),
        ]),
      );

  pw.Widget _compare(int count) => pw.Container(
        padding: pw.EdgeInsets.symmetric(horizontal: _u(18), vertical: _u(12)),
        decoration: pw.BoxDecoration(color: _cream, borderRadius: pw.BorderRadius.circular(_u(16)), border: pw.Border.all(color: _creamLine, width: 0.75)),
        child: pw.Row(children: [
          img('icon-search', 40),
          pw.SizedBox(width: _u(14)),
          pw.Expanded(
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              text(doc.word('compare_title'), 16, w: 600),
              text(doc.word('compare_text', {'count': _countWord(count)}), 13.5, color: _ink2),
            ]),
          ),
        ]),
      );

  String _countWord(int n) => const {5: 'five', 6: 'six', 7: 'seven', 8: 'eight'}[n] ?? '$n';

  // ------------------------------------------------------------------ the six steps and how he pays
  pw.Widget _steps({bool roomy = true}) {
    final discom = (doc.discom == null || doc.discom!.isEmpty) ? 'DISCOM' : doc.discom!;
    final blueInk = PdfColor.fromHex('#1D4A86'), blueBg = PdfColor.fromHex('#E3ECF8');
    final steps = [
      (1, 'You', 'you', 'icon-coin', 'You book', 'Pay the token. It counts in your first payment.'),
      // with no subsidy (non-DCR panels, or switched off) the job does not go through the PM Surya Ghar portal (note 87)
      subsidy
          ? (2, 'ST Green', 'us', 'icon-clipboard', 'Registration', 'We register your home on the PM Surya Ghar portal.')
          : (2, 'ST Green', 'us', 'icon-clipboard', 'Paperwork', 'We prepare your net meter application and its papers.'),
      (3, discom, 'out', 'icon-bolt', 'Approval', 'We apply for you. Load or name changes happen here.'),
      (4, 'ST Green', 'us', 'icon-helmet', 'Installation', 'The material reaches your home and our team fits it.'),
      (5, discom, 'out', 'icon-swap', 'Net meter', 'The net meter is fitted and your system is switched on.'),
      subsidy
          ? (6, 'Government', 'out', 'icon-bank', 'Subsidy', 'We file the claim. The money comes to your bank account.')
          : (6, 'ST Green', 'us', 'icon-shield', 'Handover', 'You get the warranty cards, and our service starts.'),
    ];
    final pad = roomy ? pw.EdgeInsets.fromLTRB(_u(14), _u(17), _u(14), _u(18)) : pw.EdgeInsets.fromLTRB(_u(14), _u(12), _u(14), _u(13));
    final disc = roomy ? 28.0 : 26.0, art = roomy ? 42.0 : 36.0, nameSize = roomy ? 16.5 : 15.5, nameTop = roomy ? 8.0 : 5.0, textTop = roomy ? 3.0 : 2.0;
    pw.Widget card((int, String, String, String, String, String) s) {
      final (bg, fg) = switch (s.$3) { 'you' => (_paleGold, _brown), 'us' => (PdfColor.fromHex('#DDEFDE'), _deep), _ => (blueBg, blueInk) };
      return pw.Expanded(
        child: pw.Container(
          padding: pad,
          decoration: pw.BoxDecoration(color: _white, borderRadius: pw.BorderRadius.circular(_u(16)), border: pw.Border.all(color: _line, width: 0.75)),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Row(children: [
              pw.Container(width: _u(disc), height: _u(disc), alignment: pw.Alignment.center, decoration: pw.BoxDecoration(color: _forest, shape: pw.BoxShape.circle), child: text('${s.$1}', 14, w: 600, color: _white)),
              pw.SizedBox(width: _u(8)),
              pw.Container(
                height: _u(20),
                padding: pw.EdgeInsets.symmetric(horizontal: _u(9)),
                decoration: pw.BoxDecoration(color: bg, borderRadius: pw.BorderRadius.circular(_u(10))),
                child: pw.Align(widthFactor: 1, child: text(s.$2, 12, w: 600, color: fg)),
              ),
              pw.Spacer(),
              img(s.$4, art),
            ]),
            gap(nameTop),
            text(s.$5, nameSize, w: 600),
            gap(textTop),
            text(s.$6, 13, color: _ink2),
          ]),
        ),
      );
    }

    return pw.Column(children: [
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [card(steps[0]), pw.SizedBox(width: _u(12)), card(steps[1]), pw.SizedBox(width: _u(12)), card(steps[2])]),
      gap(12),
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [card(steps[3]), pw.SizedBox(width: _u(12)), card(steps[4]), pw.SizedBox(width: _u(12)), card(steps[5])]),
    ]);
  }

  String _stepWord(String key) => switch (key) {
        'booking' => 'at booking',
        'dispatch' => 'before dispatch',
        'after' => 'after installation',
        'bank' => 'from the bank loan',
        'own' => 'your own share',
        _ => '',
      };

  pw.Widget _payBand() {
    final steps = f.steps;
    final size = _fit([for (final s in steps) inr(s.amount)], 184, 30);
    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        cap(doc.word('pay_label')),
        text('${inr(f.pay)} in ${steps.length == 2 ? 'two' : 'three'} payments', 13.5, color: _ink2),
      ]),
      gap(12),
      pw.Container(
        padding: pw.EdgeInsets.symmetric(vertical: _u(21)),
        decoration: pw.BoxDecoration(color: _soft, borderRadius: pw.BorderRadius.circular(_u(18))),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          for (var i = 0; i < steps.length; i++)
            pw.Expanded(
              child: pw.Container(
                padding: pw.EdgeInsets.fromLTRB(_u(i == 0 ? 15 : 20.5), _u(1), _u(15), _u(2)),
                decoration: i == 0 ? null : pw.BoxDecoration(border: pw.Border(left: pw.BorderSide(color: PdfColor.fromHex('#D5E5D6'), width: 0.75))),
                child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  pw.RichText(text: pw.TextSpan(children: [
                    pw.TextSpan(text: '${steps[i].pct}%', style: t(14.5, w: 600)),
                    pw.TextSpan(text: ' ${_stepWord(steps[i].key)}', style: t(14.5, color: _ink2)),
                  ])),
                  gap(3),
                  text(inr(steps[i].amount), size, w: 700),
                ]),
              ),
            ),
        ]),
      ),
    ]);
  }

  pw.Widget _bookBar({String? sub}) => pw.Container(
        decoration: pw.BoxDecoration(color: _deep, borderRadius: pw.BorderRadius.circular(_u(18))),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
          pw.Padding(
            padding: pw.EdgeInsets.fromLTRB(_u(15), _u(16), _u(16), _u(16)),
            child: pw.Row(children: [
              pw.Expanded(
                child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  text(doc.word('book_title'), 20, w: 600, color: _white),
                  text(sub ?? doc.word('book_sub', {'name': firstName}), 13.5, color: _heroLine),
                ]),
              ),
              pw.SizedBox(width: _u(14)),
              callButton(dark: false),
              pw.SizedBox(width: _u(14)),
              waButton(border: _white),
            ]),
          ),
          if (sub == null)
            pw.Container(
              padding: pw.EdgeInsets.fromLTRB(_u(15), _u(10), _u(15), _u(11)),
              decoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#174F1B'),
                borderRadius: pw.BorderRadius.only(bottomLeft: pw.Radius.circular(_u(18)), bottomRight: pw.Radius.circular(_u(18))),
              ),
              child: pw.RichText(text: pw.TextSpan(children: [
                pw.TextSpan(text: '${doc.word('papers_label')}   ', style: t(13.5, w: 600, color: _goldWord)),
                pw.TextSpan(text: doc.word('papers_line'), style: t(13.5, color: PdfColor.fromHex('#EAF6EA'))),
              ])),
            ),
        ]),
      );

  String get _terms {
    final discom = (doc.discom == null || doc.discom!.isEmpty) ? 'the DISCOM' : doc.discom!;
    return 'This quote is valid until ${DateFormat('d MMM yyyy').format(doc.validUntil)}, for the system and the site described in it. '
        'Savings, units and payback are estimates, not guarantees. '
        '${subsidy ? 'The subsidy is decided and paid by the government. We file the claim for you. ' : ''}'
        '$discom\'s own fees for a higher load or a name change are extra, as charged. '
        'Pay by UPI, bank transfer or cheque. You get a receipt for every payment.';
  }

  pw.Widget next({bool full = false}) {
    if (full) return _nextFull();
    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      head(),
      body([
        title(doc.word('next_label'), doc.word('next_title'), lead: doc.word('next_lead')),
        _steps(),
        _bookBar(),
        pw.RichText(text: pw.TextSpan(children: [
          pw.TextSpan(text: 'Terms. ', style: t(12.5, w: 600, color: _ink2)),
          pw.TextSpan(text: _terms, style: t(12.5, color: _ink3)),
        ])),
      ], gapPx: 60, top: 24),
    ]);
  }

  // ------------------------------------------------------------------ full page 2: the system
  pw.Widget system() {
    final keys = _partKeys;
    final count = (d.part('panel')?['count'] as num?)?.toInt() ?? 0;
    pw.Widget how() {
      final items = hybrid
          ? [('part-panel', 'Sunlight falls on your $count panels'), ('part-inverter', 'The inverter feeds your home and the battery'), ('part-battery', 'The battery keeps power for a power cut'), ('icon-swap', 'Extra units go to the grid and come off your bill')]
          : [('part-panel', 'Sunlight falls on your $count panels'), ('part-inverter', 'The inverter turns it into power for your home'), ('icon-house', 'Your home uses this power first'), ('icon-swap', 'Extra units go to the grid and come off your bill')];
      return pw.Container(
        padding: pw.EdgeInsets.fromLTRB(_u(16), _u(16), _u(16), _u(14)),
        decoration: pw.BoxDecoration(color: _soft, borderRadius: pw.BorderRadius.circular(_u(16))),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          cap(hybrid ? 'How hybrid solar works' : 'How on-grid solar works', px: 11.5),
          gap(10),
          pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) pw.Padding(padding: pw.EdgeInsets.only(top: _u(16)), child: pw.SvgImage(svg: _arrowSvg, width: _u(18), height: _u(18))),
              pw.Expanded(child: pw.Column(children: [img(items[i].$1, 44), gap(6), text(items[i].$2, 12.5, color: _ink2, align: pw.TextAlign.center)])),
            ],
          ]),
          gap(10),
          pw.Container(height: 0.75, color: _line),
          gap(8),
          text(hybrid ? 'In a power cut the battery runs what you picked, and the panels charge it again in the day.' : 'On-grid has no battery. In a power cut the system switches off for safety, and starts again by itself when the power is back.', 12.5, color: _ink2),
        ]),
      );
    }

    final rows = <pw.Widget>[];
    for (var i = 0; i < keys.length; i++) {
      final k = keys[i];
      final (line, detail) = partLines(d, k);
      final years = switch (k) {
        'panel' => [if (warrantyYears(d, 'panel') != null) '${kwText(warrantyYears(d, 'panel')!)} yr product', if (warrantyYears(d, 'panel', power: true) != null) '${kwText(warrantyYears(d, 'panel', power: true)!)} yr power'],
        'inverter' || 'structure' || 'battery' => [if (warrantyYears(d, k) != null && warrantyYears(d, k)! > 0) '${kwText(warrantyYears(d, k)!)} yr'],
        _ => <String>[],
      };
      rows.add(pw.Container(
        padding: pw.EdgeInsets.symmetric(horizontal: _u(12), vertical: _u(9)),
        decoration: pw.BoxDecoration(border: i == 0 ? null : pw.Border(top: pw.BorderSide(color: _line, width: 0.75))),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
          img('part-${partPicture(k)}', 40),
          pw.SizedBox(width: _u(10)),
          pw.SizedBox(
            width: _u(220),
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              text(partName(k).toUpperCase(), 10.5, w: 600, color: _forest, spacing: 0.08),
              text(line, 13.5, w: 600),
              text(detail, 11.5, color: _ink2),
            ]),
          ),
          pw.SizedBox(width: _u(10)),
          pw.Expanded(child: text(_why(k), 12, color: _ink2)),
          pw.SizedBox(width: _u(10)),
          pw.SizedBox(
            width: _u(78),
            child: years.isEmpty
                ? pw.SizedBox()
                : pw.Container(
                    padding: pw.EdgeInsets.symmetric(horizontal: _u(6), vertical: _u(4)),
                    decoration: pw.BoxDecoration(color: _paleGold, borderRadius: pw.BorderRadius.circular(_u(8))),
                    child: pw.Column(children: [for (final y in years) text(y, 11, w: 600, color: _brown, align: pw.TextAlign.center)]),
                  ),
          ),
        ]),
      ));
    }
    final table = pw.Container(
      decoration: pw.BoxDecoration(borderRadius: pw.BorderRadius.circular(_u(14)), border: pw.Border.all(color: _line, width: 0.75)),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Container(
          padding: pw.EdgeInsets.symmetric(horizontal: _u(12), vertical: _u(8)),
          decoration: pw.BoxDecoration(color: _soft, borderRadius: pw.BorderRadius.only(topLeft: pw.Radius.circular(_u(14)), topRight: pw.Radius.circular(_u(14)))),
          child: pw.Row(children: [
            pw.SizedBox(width: _u(50)),
            pw.SizedBox(width: _u(220), child: text('THE PART', 10.5, w: 600, color: _ink2, spacing: 0.1)),
            pw.SizedBox(width: _u(10)),
            pw.Expanded(child: text('WHY THIS ONE', 10.5, w: 600, color: _ink2, spacing: 0.1)),
            pw.SizedBox(width: _u(88), child: text('WARRANTY', 10.5, w: 600, color: _ink2, spacing: 0.1, align: pw.TextAlign.center)),
          ]),
        ),
        ...rows,
      ]),
    );
    pw.Widget tick(String s) => pw.Row(children: [pw.SvgImage(svg: _tickSvg, width: _u(14), height: _u(14)), pw.SizedBox(width: _u(6)), pw.Expanded(child: text(s, 13, color: _ink2))]);
    final discom = (doc.discom == null || doc.discom!.isEmpty) ? 'DISCOM' : doc.discom!;
    final paper = pw.Container(
      padding: pw.EdgeInsets.fromLTRB(_u(18), _u(14), _u(18), _u(14)),
      decoration: pw.BoxDecoration(color: _cream, borderRadius: pw.BorderRadius.circular(_u(16)), border: pw.Border.all(color: _creamLine, width: 0.75)),
      child: pw.Row(children: [
        img('icon-clipboard', 40),
        pw.SizedBox(width: _u(14)),
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            text('The paperwork is ours', 16, w: 600),
            gap(4),
            pw.Row(children: [pw.Expanded(child: tick(subsidy ? 'PM Surya Ghar registration' : 'Net meter application')), pw.Expanded(child: tick('$discom approval, net meter'))]),
            gap(2),
            pw.Row(children: [pw.Expanded(child: tick(subsidy ? 'Subsidy claim, central and UP' : 'The load change, if needed')), pw.Expanded(child: tick('Warranty cards at handover'))]),
          ]),
        ),
      ]),
    );
    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      head(),
      body([
        title(doc.word('system_label'), 'Your ${kwText(f.kwp)} kW solar system', lead: '$count panels on your roof, one inverter${hybrid ? ', a battery' : ''}, and every form filled by us.'),
        how(),
        table,
        paper,
      ], gapPx: 14, top: 22),
    ]);
  }

  String _why(String k) {
    final p = d.part(k);
    switch (k) {
      case 'panel':
        final cell = cellWord(p?['cell'] as String?);
        return '${p?['brand'] == 'Waaree' ? "India's largest panel maker. " : ''}${cell.isEmpty ? '' : '$cell cells give more power in heat and weak light. '}${p?['dcr'] == true ? 'DCR, so the subsidy applies.' : ''}';
      case 'structure':
        return materialWhy(p?['material'] as String?);
      case 'cable':
        return 'Pure copper, not copper-coated wire: less loss and less heat. ${(p?['makes'] as List?)?.join(' and ') ?? 'Havells and Polycab'} only.';
      case 'inverter':
        final y = warrantyYears(d, 'inverter');
        return hybrid
            ? 'Our first choice in inverters: one box runs the panels, the battery and the grid, and it works with most lithium batteries.'
            : 'Our first choice in inverters${y != null ? ': a ${kwText(y)} year warranty' : ''}, and your units show live on your phone.';
      case 'battery':
        return p?['chem'] == 'lead_acid' ? 'Tubular, deep-cycle: made for daily charging and long backup.' : 'Lithium, not tubular: many more charge cycles, no water to top up, and a fraction of the space.';
      case 'box':
        return '${(p?['makes'] as List?)?.join(' or ') ?? 'Havells or Waaree'} only. Two boxes, not one: the panel side and the house side each get their own.';
      case 'earthing':
        final len = kwText((p?['length_m'] as num?) ?? 2);
        return 'Separate pits with $len m ${rodWord(p?['rod'] as String?)} rods, done by the Boghi process: one each for the panels, the inverter and the lightning arrester.';
    }
    return '';
  }

  // ------------------------------------------------------------------ full page 3: the savings
  pw.Widget savings() {
    final bill = doc.monthlyBill ?? f.billBefore;
    final after = f.billAfter;
    final back = f.payback;
    final use = f.useMonth.round();
    pw.Widget stat(String icon, String label, String big, String unit, String sub) => pw.Expanded(
          child: pw.Container(
            padding: pw.EdgeInsets.fromLTRB(_u(16), _u(14), _u(16), _u(14)),
            decoration: pw.BoxDecoration(color: _soft, borderRadius: pw.BorderRadius.circular(_u(16))),
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Row(children: [img(icon, 34), pw.SizedBox(width: _u(8)), pw.Expanded(child: text(label, 13, color: _ink2))]),
              gap(8),
              pw.RichText(text: pw.TextSpan(children: [pw.TextSpan(text: big, style: t(27, w: 700)), if (unit.isNotEmpty) pw.TextSpan(text: ' $unit', style: t(13.5, w: 500, color: _ink2))])),
              text(sub, 12.5, color: _ink3),
            ]),
          ),
        );
    final frac = (back / 25).clamp(0.0, 1.0);
    final barW = 794 - 96 - 40.0;
    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      head(),
      body([
        title(doc.word('savings_label'), f.billOn ? 'Your ${inr(bill)} bill becomes about ${inr(after)}' : 'About ${inr(f.saveMonth)} saved every month',
            right: pill('Estimates, not guarantees')),
        pw.Container(
          padding: pw.EdgeInsets.all(_u(18)),
          decoration: pw.BoxDecoration(borderRadius: pw.BorderRadius.circular(_u(18)), border: pw.Border.all(color: _line, width: 0.75)),
          child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.center, children: [
            pw.Expanded(
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                text('Your bill today', 13.5, color: _ink2),
                gap(6),
                pw.Container(
                  padding: pw.EdgeInsets.symmetric(horizontal: _u(14), vertical: _u(8)),
                  decoration: pw.BoxDecoration(color: PdfColor.fromHex('#DDE7DE'), borderRadius: pw.BorderRadius.circular(_u(8))),
                  child: pw.RichText(text: pw.TextSpan(children: [pw.TextSpan(text: inr(bill), style: t(22, w: 700)), pw.TextSpan(text: ' a month', style: t(13, color: _ink2))])),
                ),
                gap(14),
                text('With solar', 13.5, color: _ink2),
                gap(6),
                pw.Row(children: [
                  pw.Container(width: _u(bill > 0 ? (after / bill * 250).clamp(30, 250) : 30), height: _u(40), decoration: pw.BoxDecoration(color: _gold, borderRadius: pw.BorderRadius.circular(_u(8)))),
                  pw.SizedBox(width: _u(12)),
                  pw.RichText(text: pw.TextSpan(children: [pw.TextSpan(text: 'about ${inr(after)}', style: t(22, w: 700)), pw.TextSpan(text: ' a month', style: t(13, color: _ink2))])),
                ]),
              ]),
            ),
            pw.SizedBox(width: _u(16)),
            pw.Container(
              width: _u(210),
              padding: pw.EdgeInsets.fromLTRB(_u(18), _u(18), _u(18), _u(16)),
              decoration: pw.BoxDecoration(color: _deep, borderRadius: pw.BorderRadius.circular(_u(16))),
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                text('You save about', 14, color: _heroLine),
                text(inr(f.saveMonth), 36, w: 700, color: _white),
                text('every month', 14, color: _heroLine),
                gap(10),
                pw.Container(height: 0.75, color: PdfColor(1, 1, 1, 0.25)),
                gap(8),
                text('about ${inr(f.saveYear / 100 * 100)} a year', 14, w: 600, color: _gold),
              ]),
            ),
          ]),
        ),
        pw.Row(children: [
          stat('icon-sun', 'Your roof makes', indian((f.yearUnits / 10).round() * 10), 'units', 'a year, about ${f.dayUnits.toStringAsFixed(1)} a day'),
          pw.SizedBox(width: _u(12)),
          stat('icon-house', 'Your home uses', use > 0 ? indian(use * 12) : '-', use > 0 ? 'units' : '', use > 0 ? 'a year, about ${indian(use)} a month' : 'tell us your units'),
          pw.SizedBox(width: _u(12)),
          stat('icon-coin', 'So your bill falls by', '${f.billLessPct}%', '', 'the fixed charge stays'),
        ]),
        pw.Container(
          padding: pw.EdgeInsets.fromLTRB(_u(20), _u(16), _u(20), _u(16)),
          decoration: pw.BoxDecoration(color: _soft, borderRadius: pw.BorderRadius.circular(_u(16))),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            cap('When it pays for itself', px: 11.5),
            gap(8),
            text(back > 0 ? '${f.paybackShort}: your ${inr(subsidy ? f.net : f.pay)} is back' : 'Add the price to see it', 14.5, w: 600),
            gap(8),
            pw.Stack(children: [
              pw.Container(width: _u(barW), height: _u(14), decoration: pw.BoxDecoration(color: _forest, borderRadius: pw.BorderRadius.circular(_u(7)))),
              pw.Container(width: _u(barW * frac), height: _u(14), decoration: pw.BoxDecoration(color: _gold, borderRadius: pw.BorderRadius.circular(_u(7)))),
            ]),
            gap(4),
            pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [for (final s in ['Today', '5 yr', '10 yr', '15 yr', '20 yr', '25 yr']) text(s, 11, color: _ink3)]),
            gap(10),
            text(back > 0
                ? 'After about ${f.paybackShort.replaceAll('yr', 'years').replaceAll('mo', 'months')} the system has paid for itself. From then on it keeps saving about ${inr(f.saveYear)} a year. The panels carry a ${kwText(warrantyYears(d, 'panel', power: true) ?? 25)} year power warranty.'
                : '', 13, color: _ink2),
          ]),
        ),
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          text('HOW WE WORKED THIS OUT', 11, w: 600, color: _ink3, spacing: 0.1),
          gap(6),
          for (final s in [
            if (f.billOn) 'Your ${inr(bill)} bill is about ${indian(f.useMonth.round())} units a month at today\'s UPERC home tariff.',
            'A roof in Agra makes about ${(1533 / 365).toStringAsFixed(1)} units a day for each kW, taken over a year.',
            'The fixed charge and the duty stay on your bill, so it does not fall to zero.',
            'Shade, dust, weather and the way you use power change the result.',
          ])
            pw.Padding(padding: pw.EdgeInsets.only(bottom: _u(3)), child: text('·  $s', 12, color: _ink2)),
        ]),
      ], gapPx: 16, top: 22),
    ]);
  }

  // ------------------------------------------------------------------ full page 4: price and payment
  pw.Widget price() {
    pw.Widget row(String l, String v, {bool bold = false, bool goldRow = false, bool last = false}) => pw.Container(
          padding: pw.EdgeInsets.symmetric(horizontal: _u(16), vertical: _u(11)),
          decoration: pw.BoxDecoration(
            color: goldRow ? _gold : null,
            border: goldRow ? null : pw.Border(bottom: pw.BorderSide(color: _line, width: 0.75)),
            borderRadius: goldRow ? pw.BorderRadius.circular(_u(12)) : null,
          ),
          child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [text(l, bold || goldRow ? 16 : 14.5, w: bold || goldRow ? 600 : 400), text(v, bold || goldRow ? 16 : 14.5, w: 600)]),
        );
    final steps = f.steps;
    pw.Widget step(int i) {
      final s = steps[i];
      final note = switch (s.key) { 'booking' => 'Your token counts in this', 'dispatch' => 'Then we send the material', 'after' => 'When the system is fitted', 'bank' => 'Paid by your bank', _ => 'Your own share' };
      return pw.Expanded(
        child: pw.Container(
          padding: pw.EdgeInsets.all(_u(14)),
          decoration: pw.BoxDecoration(color: _soft, borderRadius: pw.BorderRadius.circular(_u(14))),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Row(children: [
              pw.Container(width: _u(24), height: _u(24), alignment: pw.Alignment.center, decoration: pw.BoxDecoration(color: _forest, shape: pw.BoxShape.circle), child: text('${i + 1}', 12, w: 700, color: _white)),
              pw.SizedBox(width: _u(8)),
              text(_stepWord(s.key).replaceFirst(RegExp('^.'), _stepWord(s.key).substring(0, 1).toUpperCase()), 14, w: 600),
            ]),
            gap(8),
            pw.Row(children: [
              text(inr(s.amount), 22, w: 700),
              pw.SizedBox(width: _u(6)),
              pw.Container(padding: pw.EdgeInsets.symmetric(horizontal: _u(6), vertical: _u(2)), decoration: pw.BoxDecoration(color: _white, borderRadius: pw.BorderRadius.circular(_u(6))), child: text('${s.pct}%', 11, w: 600, color: _ink2)),
            ]),
            text(note, 12, color: _ink3),
          ]),
        ),
      );
    }

    final flow = subsidy
        ? pw.Container(
            padding: pw.EdgeInsets.fromLTRB(_u(18), _u(14), _u(18), _u(14)),
            decoration: pw.BoxDecoration(color: _cream, borderRadius: pw.BorderRadius.circular(_u(16)), border: pw.Border.all(color: _creamLine, width: 0.75)),
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              cap('How the ${inr(f.subsidy)} reaches you', px: 11.5, color: _brown),
              gap(10),
              pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                for (final (i, s) in [
                  ('icon-shield', 'Net meter fitted', 'Your system is on and making power.'),
                  ('icon-clipboard', 'We file the claim', 'On the PM Surya Ghar portal, from your account.'),
                  ('icon-bank', 'Money in your bank', '${inr(f.central)} from the centre first, then ${inr(f.state)} from UP.'),
                ].indexed) ...[
                  if (i > 0) pw.Padding(padding: pw.EdgeInsets.only(top: _u(10)), child: pw.SvgImage(svg: _arrowSvg, width: _u(16), height: _u(16))),
                  pw.Expanded(
                    child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                      img(s.$1, 34),
                      pw.SizedBox(width: _u(8)),
                      pw.Expanded(child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [text(s.$2, 13.5, w: 600), text(s.$3, 12, color: _ink2)])),
                    ]),
                  ),
                ],
              ]),
              gap(10),
              pw.Container(height: 0.75, color: _creamLine),
              gap(8),
              text('The subsidy is not taken off what you pay us. It is the government\'s money, sent straight to you, and it follows the government\'s rules and timing.', 12, color: _ink2),
            ]),
          )
        : pw.SizedBox();
    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      head(),
      body([
        title('Price and payment', subsidy ? 'You pay ${inr(f.pay)}.\nThe government sends you ${inr(f.subsidy)}.' : 'You pay ${inr(f.pay)}.',
            right: pill('Valid until ${DateFormat('d MMM yyyy').format(doc.validUntil)}')),
        pw.Container(
          padding: pw.EdgeInsets.all(_u(4)),
          decoration: pw.BoxDecoration(borderRadius: pw.BorderRadius.circular(_u(16)), border: pw.Border.all(color: _line, width: 0.75)),
          child: pw.Column(children: [
            row('System price, with GST', inr(f.price)),
            if (f.discount > 0) row('Discount', '- ${inr(f.discount)}'),
            row('You pay ST Green', inr(f.pay), bold: true),
            if (subsidy) row('Central subsidy, PM Surya Ghar', '- ${inr(f.central)}'),
            if (subsidy) row('UP state subsidy', '- ${inr(f.state)}'),
            row('Your net cost', inr(subsidy ? f.net : f.pay), goldRow: true),
          ]),
        ),
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
          pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [cap('How you pay us, in ${steps.length == 2 ? 'two' : 'three'} steps', px: 11.5), text('Total ${inr(f.pay)}', 12.5, color: _ink2)]),
          gap(8),
          pw.Row(children: [for (var i = 0; i < steps.length; i++) ...[if (i > 0) pw.SizedBox(width: _u(10)), step(i)]]),
          gap(6),
          text('Pay by UPI, bank transfer or cheque. You get a receipt for every payment.', 12, color: _ink2),
        ]),
        flow,
        _bookBar(sub: 'The token counts in your first payment.'),
      ], gapPx: 14, top: 22),
    ]);
  }

  pw.Widget _nextFull() {
    pw.Widget tick(String s) => pw.Row(children: [pw.SvgImage(svg: _tickSvg, width: _u(13), height: _u(13)), pw.SizedBox(width: _u(5)), pw.Expanded(child: text(s, 12.5, color: _ink2))]);
    pw.Widget proof(String icon, String big, String small) => pw.Expanded(
          child: pw.Container(
            padding: pw.EdgeInsets.all(_u(12)),
            decoration: pw.BoxDecoration(color: _soft, borderRadius: pw.BorderRadius.circular(_u(14))),
            child: pw.Row(children: [img(icon, 34), pw.SizedBox(width: _u(8)), pw.Expanded(child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [text(big, 13.5, w: 600), text(small, 11.5, color: _ink2)]))]),
          ),
        );
    final terms = [
      'This quote is valid until ${DateFormat('d MMM yyyy').format(doc.validUntil)}.',
      'The price is for the system and the site described here. A change in size, brand or structure changes the price.',
      if (subsidy) 'The subsidy is decided and paid by the government. We file the claim for you.',
      'Savings, units and payback are estimates, not guarantees.',
      'Warranties are given by the makers. We help you claim them.',
      '${(doc.discom == null || doc.discom!.isEmpty) ? 'The DISCOM' : doc.discom!}\'s fees for a higher load, a name change or a new connection are extra, as charged.',
    ];
    final half = (terms.length / 2).ceil();
    pw.Widget sign(String a1, String b1) => pw.Expanded(
          child: pw.Container(
            height: _u(84),
            padding: pw.EdgeInsets.all(_u(12)),
            decoration: pw.BoxDecoration(borderRadius: pw.BorderRadius.circular(_u(12)), border: pw.Border.all(color: _line, width: 0.75)),
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              text(a1, 12, w: 600, color: _ink2),
              pw.Spacer(),
              pw.Container(height: 0.75, color: _ink3),
              gap(4),
              text(b1, 11, color: _ink3),
            ]),
          ),
        );
    return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      head(),
      body([
        title(doc.word('next_label'), doc.word('next_title'), lead: doc.word('next_lead')),
        _steps(roomy: false),
        pw.Container(
          padding: pw.EdgeInsets.fromLTRB(_u(16), _u(12), _u(16), _u(12)),
          decoration: pw.BoxDecoration(color: _cream, borderRadius: pw.BorderRadius.circular(_u(14)), border: pw.Border.all(color: _creamLine, width: 0.75)),
          child: pw.Row(children: [
            img('icon-clipboard', 36),
            pw.SizedBox(width: _u(12)),
            pw.Expanded(
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                text('Keep these four ready', 14.5, w: 600),
                gap(3),
                pw.Row(children: [pw.Expanded(child: tick('Aadhaar card')), pw.Expanded(child: tick('Latest electricity bill'))]),
                pw.Row(children: [pw.Expanded(child: tick('PAN card')), pw.Expanded(child: tick('Bank passbook or a cancelled cheque'))]),
              ]),
            ),
          ]),
        ),
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
          pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [cap('Why ST Green', px: 11.5), text(doc.word('tagline'), 12.5, w: 600, color: _forest)]),
          gap(8),
          pw.Row(children: [
            proof('icon-sun', '100+ families', 'in Agra have gone solar with us'),
            pw.SizedBox(width: _u(10)),
            proof('icon-house', 'A local office', doc.companyAddress.isEmpty ? 'in Agra' : 'at ${doc.companyAddress.split(',').first}'),
            pw.SizedBox(width: _u(10)),
            proof('icon-shield', 'One team', 'from this quote to service'),
          ]),
        ]),
        pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
          text('TERMS', 11, w: 600, color: _ink3, spacing: 0.1),
          gap(6),
          pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            for (final part in [terms.sublist(0, half), terms.sublist(half)])
              pw.Expanded(
                child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                  for (final s in part)
                    pw.Padding(
                      padding: pw.EdgeInsets.only(bottom: _u(4), right: _u(10)),
                      child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                        pw.SizedBox(width: _u(16), child: text('${terms.indexOf(s) + 1}', 11.5, w: 600, color: _ink3)),
                        pw.Expanded(child: text(s, 11.5, color: _ink2)),
                      ]),
                    ),
                ]),
              ),
          ]),
        ]),
        pw.Row(children: [sign('For ${doc.companyName}', 'Authorised signatory'), pw.SizedBox(width: _u(12)), sign('Accepted by the customer', '${doc.customer} · Date')]),
      ], gapPx: 12, top: 22),
    ]);
  }

}

/// The day a quote is good until, from the day it was made (Settings, Sales: 15 days).
DateTime validUntilOf(DateTime made, int days) => OfficeTime.todayOf(made).add(Duration(days: days));
