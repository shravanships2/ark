import 'package:arka/modules/leads/lead_first_call.dart';
import 'package:arka/modules/leads/lead_rules.dart';
import 'package:arka/modules/leads/leads_models.dart';
import 'package:flutter_test/flutter_test.dart';

// Build 16, part D2 (docs/leads-visits-quotes.md, section 12): the first call form's rules in the app.

LeadRow row(Map<String, dynamic> extra) => LeadRow.fromMap({'id': 'k', 'name': 'Kavita Sharma', 'status': 'open', 'stage': 'new', 'source': 'referral', ...extra});

void main() {
  group('reading the answers', () {
    test('a lead_list row carries the first call answers and the pre-check', () {
      final l = row({
        'first_call_at': null,
        'size_wanted_kw': 4,
        'system_type': 'on_grid',
        'registry': 'none',
        'bill_same_name': false,
        'applicant_over_age': true,
        'itr': true,
        'precheck': {'verdict': 'note', 'notes': ['No registry: the loan goes on the ITR']},
        'decides_when': 'later',
      });
      expect(l.hasFirstCall, isTrue);
      expect(l.wantsFirstCall, isTrue);
      expect(l.sizeWantedKw, 4);
      expect(l.registry, 'none');
      expect(l.billSameName, isFalse);
      expect(l.applicantOverAge, isTrue);
      expect(l.itr, isTrue);
      expect(l.precheck!.verdict, 'note');
      expect(precheckWords(l.precheck!), 'Loan possible, with a note: No registry: the loan goes on the ITR');
      expect(l.decidesWhen, 'later');
    });

    test('once the form ended a call, or before Build 16, it does not come back', () {
      expect(row({'first_call_at': '2026-11-13T05:40:00Z'}).wantsFirstCall, isFalse);
      expect(row({}).wantsFirstCall, isFalse);
      expect(row({'first_call_at': null, 'status': 'lost'}).wantsFirstCall, isFalse);
    });
  });

  group('the form', () {
    test('what the lead came with is filled in; on-grid unless she picks another', () {
      final a = FirstCallAnswers(row({'first_call_at': null, 'monthly_bill': 4000, 'pay_way': 'not_asked', 'own_house': true}));
      expect(a['monthly_bill'], 4000);
      expect(a['system_type'], 'on_grid');
      expect(a['pay_way'], isNull);
      expect(a.missing, ['pay_way', 'decides_by']);
    });

    test('the musts: the bill, own house, how they pay, when they decide; a house not their own is enough', () {
      final a = FirstCallAnswers(row({'first_call_at': null, 'pay_way': 'not_asked'}));
      expect(a.missing, ['monthly_bill', 'own_house', 'pay_way', 'decides_by']);
      a.set('own_house', false);
      expect(a.missing, isEmpty);
      a.set('own_house', true);
      a.set('monthly_bill', 3000);
      a.set('pay_way', 'own_funds');
      a.set('decides_when', 'this_month');
      expect(a.missing, isEmpty);
    });

    test('the size from the bill: about 1 kW for every 1,000 rupees a month, to the half kW', () {
      expect(sizeFromBill(4200), 4);
      expect(sizeFromBill(4800), 5);
      expect(sizeFromBill(2600), 2.5);
      expect(sizeFromBill(600), 1);
      expect(sizeFromBill(null), isNull);
    });

    test('an ending that closes the lead does not wait for the musts', () {
      expect(const NextChoice(type: 'nurture').closes, isTrue);
      expect(const NextChoice(type: 'disqualified').closes, isTrue);
      expect(const NextChoice(type: 'call').closes, isFalse);
    });

    test('what lead_first_call answers', () {
      final s = FirstCallSaved.fromMap({
        'saved': true,
        'precheck': {'verdict': 'fine', 'notes': <String>[]},
        'missing': ['decides_by'],
        'line': null,
      });
      expect(s.precheck!.verdict, 'fine');
      expect(s.missing, ['decides_by']);
      expect(s.ended, isFalse);
      expect(FirstCallSaved.fromMap({'line': {'id': 1}}).ended, isTrue);
    });
  });
}
