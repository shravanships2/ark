@Tags(['screenshots'])
library;

// Build 17, the quote maker (solution section 20; the boards in design/new-look/quotemaker): the customer's quote
// file, the quote screen, the part picker, Finish later, preview and send, the PC's workspace with the live PDF, and
// Settings, Quote Maker. The PDFs themselves are written next to the pictures (goldens/quote_*.pdf), for checking
// against design/new-look/quote.
import 'dart:io';

import 'package:arka/core/ui/arka_ui.dart' show ArkaButton;
import 'package:arka/modules/leads/leads_models.dart';
import 'package:arka/modules/quotes/quote_file_screen.dart';
import 'package:arka/modules/quotes/quote_finish_sheet.dart';
import 'package:arka/modules/quotes/quote_models.dart';
import 'package:arka/modules/quotes/quote_pdf.dart';
import 'package:arka/modules/quotes/quote_picker.dart';
import 'package:arka/modules/quotes/quote_screen.dart';
import 'package:arka/modules/quotes/quote_send.dart';
import 'package:arka/modules/quotes/quote_settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_leads_fakes.dart' show shootApp;
import 'fakes.dart' hide demoAnjali;
import 'leads_page_fakes.dart' show rituStaff;
import 'quotes_fakes.dart';
import 'shots.dart';

/// A page with one button that opens a sheet, for the sheets' pictures.
class _Opener extends StatelessWidget {
  const _Opener(this.open);

  final Future<void> Function(BuildContext context) open;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(child: Builder(builder: (context) => ArkaButton('Open', onPressed: () => open(context)))),
      );
}

Future<void> _tapOpen(WidgetTester tester) async {
  await tester.tap(find.text('Open'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

/// The PDF's fonts and pictures, read for real once, so the PDF draws inside the fake clock of a test.
Future<void> _loadPdfAssets(WidgetTester tester) async {
  await tester.runAsync(QuotePdfAssets.load);
}

void main() {
  final owner = {...demoOwnerRights, 'products.edit', 'settings.edit', 'quotes.make', 'quotes.desk'};

  // ---------------------------------------------------------------- the PDFs, as files
  testWidgets('the quote PDF: the simple quote (versions A and C, home and commercial) and the full one, written as files (design/new-look/quote)', (tester) async {
    await _loadPdfAssets(tester);
    final lead = manojPage().lead;
    Future<void> write(String name, QuoteDraft draft, String kind, {bool office = false}) async {
      final doc = quoteDocOf(
        lead: lead,
        draft: draft,
        settings: demoQuoteSettings,
        company: demoCompany,
        validDays: 15,
        now: manojNow,
        quoteNo: 'STG/Q/26-27/0124${draft.letter == null ? '' : '-${draft.letter}'}',
        execName: 'Aryan Sharma',
        execPhone: '93190 11122',
        kind: kind,
        contactOffice: office,
        contactRole: 'sales executive',
      );
      final bytes = await tester.runAsync(() => buildQuotePdf(doc));
      expect(bytes, isNotNull);
      final dir = Directory('test/screenshots/goldens')..createSync(recursive: true);
      File('${dir.path}/$name.pdf').writeAsBytesSync(bytes!);
    }

    // a commercial site (note 129): no subsidy, no picture of a home, one box make, the cable lengths typed
    QuoteDraft commercial(String front) => QuoteDraft.fromLine(manojA.raw)
      ..terms.addAll({'segment': 'commercial', 'front': front})
      ..parts['box'] = {'make': 'Waaree'}
      ..parts['cable'] = {'makes': ['Havells', 'Polycab'], 'sqmm': 4, 'scope': 'acdc', 'ac_m': 25, 'dc_m': 60}
      ..discount = 5000;
    await write('quote_short_ongrid', QuoteDraft.fromLine(manojA.raw)..discount = 5000, 'short');
    await write('quote_short_hybrid', QuoteDraft.fromLine(manojB.raw)..terms['front'] = 'c', 'short');
    await write('quote_short_commercial', commercial('a'), 'short', office: true);
    await write('quote_short_commercial_c', commercial('c'), 'short');
    await write('quote_full_ongrid', QuoteDraft.fromLine(manojA.raw), 'full');
  });

  // ---------------------------------------------------------------- the PDF of one quote, the contact
  testWidgets('the PDF of one quote, phone (Aryan): Short or Full, the front page, the pages (notes 111, 114 and 126)', (tester) async {
    await shootApp(
      tester,
      'b20_quote_pdf_sheet_phone',
      _Opener((context) => pickPdf(context, draft: QuoteDraft.fromLine(manojA.raw), settings: demoQuoteSettings)),
      height: 900,
      now: manojNow,
      overrides: [...demoOverrides(), ...quoteOverrides()],
      act: _tapOpen,
    );
  });

  testWidgets('contact on the quote, phone (Aryan): the office number or a person with his phone (note 118)', (tester) async {
    await shootApp(
      tester,
      'b20_quote_contact_phone',
      _Opener((context) => pickContact(context, currentId: 'aryan', people: rituStaff.leadWorkers, phones: demoStaffPhones, officePhone: '93190 12345')),
      height: 900,
      now: manojNow,
      overrides: [...demoOverrides(), ...quoteOverrides()],
      act: _tapOpen,
    );
  });

  testWidgets('ACDB & DCDB, phone (Aryan): one make on the quote (note 127)', (tester) async {
    await shootApp(
      tester,
      'b20_quote_box_phone',
      _Opener((context) => pickMakes(context, part: 'box', draft: QuoteDraft.fromLine(manojA.raw), list: demoProducts)),
      height: 700,
      now: manojNow,
      overrides: [...demoOverrides(), ...quoteOverrides()],
      act: _tapOpen,
    );
  });

  testWidgets('cables, phone (Aryan): the makes, what the quote has, the metres (note 128)', (tester) async {
    await shootApp(
      tester,
      'b20_quote_cable_phone',
      _Opener((context) => pickMakes(context, part: 'cable', draft: QuoteDraft.fromLine(manojA.raw), list: demoProducts)),
      height: 900,
      now: manojNow,
      overrides: [...demoOverrides(), ...quoteOverrides()],
      act: _tapOpen,
    );
  });

  // ---------------------------------------------------------------- the quote file
  testWidgets('quote file, phone (Aryan): options A and B, Add an option (design/new-look/quotemaker/QuoteFile.png)', (tester) async {
    await shootApp(tester, 'b17_quote_file_phone', const QuoteFileScreen(leadId: manojId), height: 1500, now: manojNow,
        overrides: [...demoOverrides(), ...quoteOverrides()]);
  });

  testWidgets('quote file, phone (Aryan): no quote yet', (tester) async {
    await shootApp(tester, 'b17_quote_file_empty_phone', const QuoteFileScreen(leadId: manojId), height: 900, now: manojNow,
        overrides: [...demoOverrides(), ...quoteOverrides(page: manojPage(lines: const [], quotes: const [], fileNo: null))]);
  });

  // ---------------------------------------------------------------- the quote screen
  testWidgets('quote screen, phone (Aryan): option A, both halves (design/new-look/quotemaker/QuoteBuild.png)', (tester) async {
    await _loadPdfAssets(tester);
    await shootApp(tester, 'b17_quote_build_phone', const QuoteScreen(leadId: manojId, lineId: 'rl-a', how: 'visit'), height: 3000, now: manojNow,
        overrides: [...demoOverrides(), ...quoteOverrides()]);
  });

  testWidgets('quote screen, phone (Aryan): option B, hybrid with its battery', (tester) async {
    await _loadPdfAssets(tester);
    await shootApp(tester, 'b17_quote_build_hybrid_phone', const QuoteScreen(leadId: manojId, lineId: 'rl-b'), height: 3000, now: manojNow,
        overrides: [...demoOverrides(), ...quoteOverrides()]);
  });

  testWidgets('quote screen, phone (Aryan): a new option from the kits', (tester) async {
    await shootApp(tester, 'b17_quote_build_new_phone', const QuoteScreen(leadId: manojId, start: 'kit', how: 'visit'), height: 2400, now: manojNow,
        overrides: [...demoOverrides(), ...quoteOverrides(page: manojPage(lines: const [], quotes: const []))]);
  });

  testWidgets('part picker, phone (Aryan): the panels, makes then models (design/new-look/quotemaker/QuotePick.png)', (tester) async {
    await shootApp(
      tester,
      'b17_quote_pick_phone',
      _Opener((context) => pickPart(context, part: 'panel', draft: QuoteDraft.fromLine(manojA.raw), list: demoProducts, phase: 'single', customer: 'Manoj', canAdd: true)),
      height: 1720 / 2,
      now: manojNow,
      overrides: [...demoOverrides(), ...quoteOverrides()],
      act: _tapOpen,
    );
  });

  testWidgets('finish later, phone (Aryan): his own by a time, or the office (design/new-look/quotemaker/QuoteWhen.png)', (tester) async {
    await shootApp(
      tester,
      'b17_quote_finish_later_phone',
      _Opener((context) => showFinishLater(context, lead: manojPage().lead, lineId: 'rl-b', left: const ['price'])),
      height: 1100,
      now: manojNow,
      overrides: [...demoOverrides(), ...quoteOverrides()],
      act: _tapOpen,
    );
  });

  testWidgets('preview and send, phone (Aryan): the PDF, its name and the message (design/new-look/quotemaker/QuoteSend.png)', (tester) async {
    await _loadPdfAssets(tester);
    await shootApp(tester, 'b17_quote_send_phone', const QuoteSendPage(leadId: manojId, lineId: 'rl-a'), height: 2282 / 2, now: manojNow,
        overrides: [...demoOverrides(), ...quoteOverrides()],
        act: (tester) async {
          for (var i = 0; i < 4; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
            await tester.pump(const Duration(milliseconds: 300));
          }
        });
  });

  // ---------------------------------------------------------------- the PC
  testWidgets('quote workspace, Windows (Aryan): the options as tabs, the builder, the live PDF (QuoteBuildWindows.png)', (tester) async {
    await _loadPdfAssets(tester);
    await shootApp(tester, 'b17_quote_workspace_windows', const QuoteFileScreen(leadId: manojId, lineId: 'rl-a'), size: windows, height: 1177, now: manojNow,
        overrides: [...demoOverrides(), ...quoteOverrides()],
        act: (tester) async {
          await tester.pump(const Duration(milliseconds: 800));
          for (var i = 0; i < 4; i++) {
            await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
            await tester.pump(const Duration(milliseconds: 300));
          }
        });
  });

  // ---------------------------------------------------------------- Settings, Quote Maker
  testWidgets('settings, Quote Maker, PDF, phone (Shravan): Short or Full, the front page, the pages of each (notes 111, 114 and 126)', (tester) async {
    await shootApp(tester, 'b20_quote_settings_pdf_phone', const QuoteMakerSettingsScreen(tab: QuoteSettingsTab.pdf, base: '/more/settings'), height: 2600,
        now: manojNow, overrides: [...demoOverrides(me: demoShravan, rights: owner), ...quoteOverrides()]);
  });

  testWidgets('settings, Quote Maker, phone (Shravan): the seven pages', (tester) async {
    await shootApp(tester, 'b17_quote_settings_phone', const QuoteMakerSettingsScreen(base: '/more/settings'), height: 900, now: manojNow,
        overrides: [...demoOverrides(me: demoShravan, rights: owner), ...quoteOverrides()]);
  });

  testWidgets('settings, Quote Maker, Products, phone (Shravan): Waaree with its models, Typed in quotes', (tester) async {
    await shootApp(tester, 'b17_quote_products_phone', const QuoteMakerSettingsScreen(tab: QuoteSettingsTab.products, base: '/more/settings'), height: 2200,
        now: manojNow, overrides: [...demoOverrides(me: demoShravan, rights: owner), ...quoteOverrides()]);
  });

  testWidgets('settings, Quote Maker, WhatsApp messages, phone (Shravan): the four texts (request R55)', (tester) async {
    await shootApp(tester, 'b17_quote_messages_phone', const QuoteMakerSettingsScreen(tab: QuoteSettingsTab.message, base: '/more/settings'), height: 1900,
        now: manojNow, overrides: [...demoOverrides(me: demoShravan, rights: owner), ...quoteOverrides()]);
  });

  testWidgets('settings, Quote Maker, Quote numbers, phone (Shravan)', (tester) async {
    await shootApp(tester, 'b17_quote_numbers_phone', const QuoteMakerSettingsScreen(tab: QuoteSettingsTab.numbers, base: '/more/settings'), height: 1000,
        now: manojNow, overrides: [...demoOverrides(me: demoShravan, rights: owner), ...quoteOverrides()]);
  });

  testWidgets('settings, Quote Maker, Windows (Shravan): Products (design/new-look/quotemaker/QuoteProductsWindows.png)', (tester) async {
    await shootApp(tester, 'b17_quote_products_windows', const QuoteMakerSettingsScreen(), size: windows, height: 1013, now: manojNow,
        overrides: [...demoOverrides(me: demoShravan, rights: owner), ...quoteOverrides()]);
  });

  testWidgets('settings, Quote Maker, Products, phone (Aryan, read only): no buttons to change', (tester) async {
    await shootApp(tester, 'b17_quote_products_readonly_phone', const QuoteMakerSettingsScreen(tab: QuoteSettingsTab.products, base: '/more/settings'), height: 1500,
        now: manojNow, overrides: [...demoOverrides(), ...quoteOverrides()]);
  });

  // keeps the lead model import honest: the story's quote is the sent one of option A
  test('the story: option A was sent, option B is a draft', () {
    expect(manojQuoteA.status, 'sent');
    expect(manojPage().lines.map((RequirementLine l) => l.id), ['rl-a', 'rl-b']);
  });
}
