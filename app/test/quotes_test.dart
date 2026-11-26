// The quote maker's rules (Build 17, solution section 20): the money in Indian words, the subsidy, the panels for a
// size, the quote numbers, the four WhatsApp texts (request R55), the figures of a quote and Paste a list.
import 'package:arka/modules/leads/leads_models.dart';
import 'package:arka/modules/quotes/product_paste.dart';
import 'package:arka/modules/quotes/quote_engine.dart';
import 'package:arka/modules/quotes/quote_models.dart';
import 'package:arka/modules/quotes/quote_rules.dart';
import 'package:flutter_test/flutter_test.dart';

QuoteRow _q(String id, {String status = 'not_sent', int revision = 1, DateTime? sentAt, String? state}) => QuoteRow(
      id: id,
      version: 1,
      status: status,
      isEstimate: false,
      discount: 0,
      requirementChanged: false,
      revision: revision,
      sentAt: sentAt,
      state: state,
    );

QuoteDraft _draft({String type = 'on_grid', double kw = 3, int panels = 6, bool dcr = true, double price = 191000, String? subsidy}) => QuoteDraft(
      systemType: type,
      systemKw: kw,
      parts: {
        'panel': {'product_id': 'p-w580', 'brand': 'Waaree', 'watt': 580, 'cell': 'topcon', 'dcr': dcr, 'count': panels},
        'inverter': {'product_id': 'p-d3', 'brand': 'Deye', 'kw': kw, 'type': type, 'phase': 'single'},
        'structure': {'product_id': 'p-hdg', 'material': 'hdg'},
      },
      price: price,
      terms: {if (subsidy != null) 'subsidy': subsidy},
    );

void main() {
  group('money and sizes', () {
    test('rupees the Indian way', () {
      expect(inr(191000), '₹1,91,000');
      expect(inr(83000), '₹83,000');
      expect(inr(12345678), '₹1,23,45,678');
      expect(inr(950), '₹950');
      expect(indian(4970), '4,970');
    });

    test('a size without trailing zeros', () {
      expect(kwText(3), '3');
      expect(kwText(3.6), '3.6');
      expect(kwText(5.12), '5.12');
    });

    test('the subsidy by the size: 78,000 and 30,000 from 3 kW', () {
      expect(QuoteEngine.subsidy(5), (central: 78000, state: 30000));
      expect(QuoteEngine.subsidy(3), (central: 78000, state: 30000));
      expect(QuoteEngine.subsidy(2), (central: 60000, state: 30000));
      expect(QuoteEngine.subsidy(1.5), (central: 30000, state: 15000));
      expect(QuoteEngine.subsidy(0.5), (central: 0, state: 0));
      expect(QuoteEngine.subsidy(3, amounts: {'central_3kw': 80000}), (central: 80000, state: 30000));
    });

    test('panels for a size: enough to reach it', () {
      expect(panelCount(3, 580), 6);
      expect(panelCount(5, 580), 9);
      expect(panelCount(3.48, 580), 6);
      expect(panelCount(4, 545), 8);
    });
  });

  group('quote numbers', () {
    test('the short number in the app, with the option and the revision', () {
      expect(fileShort('STG/Q/26-27/0124'), '0124');
      expect(quoteShort('STG/Q/26-27/0124', null), '0124');
      expect(quoteShort('STG/Q/26-27/0124', 'B', revision: 2), '0124-B Rev 2');
      expect(quoteShort(null, 'B'), 'Draft');
      expect(quoteNoShort('STG/Q/26-27/0124-B Rev 2'), '0124-B Rev 2');
    });

    test('the PDF file name holds no slash', () {
      expect(pdfFileName('STG/Q/26-27/0124-B', 'Manoj Tiwari', '5 kW hybrid'), 'ST Green Quote 0124-B, Manoj Tiwari, 5 kW hybrid.pdf');
      expect(pdfFileName(null, 'R/K Traders', '3 kW on-grid'), 'ST Green Quote Draft, R K Traders, 3 kW on-grid.pdf');
    });
  });

  group('the four WhatsApp texts (request R55)', () {
    final sentA = _q('a1', status: 'sent', sentAt: DateTime(2026, 11, 24));

    test('the first quote to a customer is the new text', () {
      final a = _q('a1');
      expect(messageKind(a, [a]), 'new');
    });

    test('the same quote sent again is the again text', () {
      expect(messageKind(sentA, [sentA]), 'again');
    });

    test('a changed quote, Rev 2, is the revised text', () {
      final rev = _q('a2', revision: 2);
      expect(messageKind(rev, [_q('a1', status: 'sent', sentAt: DateTime(2026, 11, 24), state: 'replaced'), rev]), 'revised');
    });

    test('another option after one went is the option text', () {
      final b = _q('b1');
      expect(messageKind(b, [sentA, b]), 'option');
    });

    test('Settings has all four, and each fills its blanks', () {
      const s = QuoteSettings({});
      for (final k in ['new', 'revised', 'option', 'again']) {
        expect(s.message(k), startsWith('*Namaste {name} ji*'));
      }
      expect(fillMessage(s.message('revised'), {'name': 'Manoj Tiwari', 'quote_no': 'STG/Q/26-27/0124 Rev 2', 'changes': 'HDG to ZAM', 'staff': 'Aryan'}),
          contains('Your revised quotation STG/Q/26-27/0124 Rev 2 is ready. What changed: HDG to ZAM.'));
      expect(fillMessage('Hi {name}, {nobody}done', {'name': 'Manoj'}), 'Hi Manoj, done');
    });
  });

  group('the figures of a quote', () {
    test('3 kW on-grid at 1,91,000 with DCR panels: the subsidy comes off', () {
      final f = figuresOf(_draft(), monthlyBill: 3200, sanctionedKw: 3);
      expect(f.pay, 191000);
      expect(f.central + f.state, 108000);
      expect(f.net, 83000);
      expect(f.yearUnits, closeTo(3.48 * 1533, 60));
    });

    test('non-DCR panels, or the subsidy switched off: none', () {
      expect(figuresOf(_draft(dcr: false)).central, 0);
      expect(figuresOf(_draft(subsidy: 'none')).central, 0);
      expect(subsidyOn(_draft(dcr: false)), isFalse);
    });

    test('what is left, in the order of the screen', () {
      final d = QuoteDraft(systemType: 'hybrid', systemKw: 5);
      expect(missing(d), ['panels', 'inverter', 'battery', 'price']);
      expect(missing(_draft()), isEmpty);
    });

    test('the name of an option', () {
      final d = _draft(type: 'hybrid', kw: 5, panels: 9)..parts['battery'] = {'kwh': 5.12, 'count': 2};
      expect(optionName(d), '5 kW hybrid, 10.24 kWh battery');
      expect(optionName(_draft()), '3 kW on-grid');
    });

    test('a bigger inverter than the connection warns of the load enhancement', () {
      final d = _draft(kw: 5, panels: 9);
      expect(warnings(d, sanctionedKw: 3), contains('5 kW on a 3 kW connection: load enhancement added'));
    });
  });

  group('Paste a list', () {
    test('panels, inverters and batteries read into a make and a model', () {
      final rows = readPastedList('1. Waaree 580 W TOPCon bifacial DCR\n- premier energies 550wp mono perc non-DCR\nDeye 5 kW hybrid three phase\nDeye 5.12 kWh lithium\nExide 12 V 150 Ah tubular',
          knownBrands: ['Waaree', 'Premier Energies']);
      expect(rows.length, 5);
      expect(rows[0].ok, isTrue);
      expect(rows[0].brand, 'Waaree');
      expect(rows[0].specs, {'watt': 580, 'cell': 'topcon', 'bifacial': true, 'dcr': true});
      expect(rows[0].model, '580 W TOPCon bifacial, DCR');
      expect(rows[1].brand, 'Premier Energies');
      expect(rows[1].specs['dcr'], isFalse);
      expect(rows[2].category, 'inverter');
      expect(rows[2].specs, {'kw': 5.0, 'type': 'hybrid', 'phase': 'three'});
      expect(rows[3].category, 'battery');
      expect(rows[3].specs['kwh'], 5.12);
      expect(rows[4].specs['kwh'], 1.8);
      expect(rows[4].specs['chem'], 'lead_acid');
    });

    test('a line it cannot read says why', () {
      final rows = readPastedList('Waaree panels\n580 W', category: 'panel', knownBrands: ['Waaree']);
      expect(rows[0].ok, isFalse);
      expect(rows[0].problem, 'Say the watt, such as 580 W');
      expect(rows[1].problem, 'Start the line with the make');
    });
  });
}
