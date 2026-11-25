import 'package:arka/modules/leads/lead_close_sheet.dart';
import 'package:arka/modules/leads/leads_models.dart';
import 'package:flutter_test/flutter_test.dart';

// Build 16, part D3 (docs/leads-visits-quotes.md, section 13): closing a lead with a reason, in the app.

final today = DateTime(2026, 11, 2);
CloseReason reason(String key) => defaultCloseReasons.firstWhere((r) => r.key == key);

void main() {
  test('the reasons from Settings: in their order, retired ones kept but marked', () {
    final list = CloseReason.listFrom({
      'b': {'group': 'price', 'label': 'B', 'closes': 'lost', 'asks': ['budget'], 'order': 20},
      'a': {'group': 'timing', 'label': 'A', 'closes': 'nurture', 'asks': ['until'], 'order': 10, 'retired': true},
    });
    expect(list.map((r) => r.key), ['a', 'b']);
    expect(list.first.retired, isTrue);
    expect(list.last.asks, ['budget']);
    final s = CrmSettings.fromSettings({
      'crm': {'close_reasons': {'x': {'group': 'other', 'label': 'X', 'closes': 'pick', 'asks': ['words'], 'order': 1}}},
    });
    expect(s.hasCloseReasons, isTrue);
    expect(s.closeReasons.single.key, 'x');
    expect(CrmSettings.fromSettings({'crm': {}}).hasCloseReasons, isFalse);
    expect(defaultCloseReasons.length, 20);
  });

  test('what Save needs: a reason; Nurture its day after today; Other its words and how it closes', () {
    expect(closeProblem(null, {}, today: today), 'Pick what happened, then the reason.');
    expect(closeProblem(reason('not_interested'), {}, today: today), isNull);
    expect(closeProblem(reason('postponed'), {}, today: today), 'Pick the day to call back, after today.');
    expect(closeProblem(reason('postponed'), {'until': DateTime(2026, 12, 2)}, today: today), isNull);
    expect(closeProblem(reason('other'), {'closes': 'lost'}, today: today), 'Type what happened.');
    expect(closeProblem(reason('other'), {'words': 'Moving to Delhi'}, today: today), 'Pick how it closes: Lost, Nurture or Disqualified.');
    expect(closeProblem(reason('other'), {'words': 'Moving to Delhi', 'closes': 'lost'}, today: today), isNull);
  });

  test('what lead_close gets: only the facts the reason asks, blanks out, the day as a plain day', () {
    expect(closePayload(reason('lower_price_elsewhere'), {'installer': 'Sunrise Solar', 'price': 182000, 'bank': 'SBI', 'budget': null}),
        {'installer': 'Sunrise Solar', 'price': 182000});
    expect(closePayload(reason('postponed'), {'until': DateTime(2026, 12, 2)}), {'until': '2026-12-02'});
    expect(closePayload(reason('other'), {'words': ' Moving ', 'closes': 'nurture'}), {'words': 'Moving', 'closes': 'nurture'});
    expect(closePayload(reason('bought_elsewhere'), {'installer': '  '}), isEmpty);
  });
}
