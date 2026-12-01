import 'package:arka/modules/leads/leads_models.dart';
import 'package:arka/modules/leads/leads_products.dart';
import 'package:arka/modules/leads/leads_time.dart';
import 'package:flutter_test/flutter_test.dart';

// Rows as PostgREST sends them (supabase/SCHEMA.md), and the small rules the Leads screens use.
void main() {
  group('a lead row', () {
    test('is read from the lead_list view with its names and dots', () {
      final l = LeadRow.fromMap({
        'id': 'l1',
        'name': 'Sunita Gupta',
        'phones': ['9837010001', '9837010002'],
        'area': 'Kamla Nagar',
        'source': 'website',
        'own_house': true,
        'monthly_bill': 3400.0,
        'monthly_units': 420,
        'discom': 'Torrent Power',
        'sanctioned_kw': 2,
        'pay_way': 'bank_loan',
        'loan_bank': 'SBI',
        'loan_precheck_done': false,
        'decides_by': '2026-11-12',
        'owner_id': 's-aryan',
        'owner_name': 'Aryan',
        'telecaller_id': 's-anjali',
        'telecaller_name': 'Anjali',
        'stage': 'survey_booked',
        'stage_label': 'Survey booked',
        'status': 'open',
        'temperature': 'hot',
        'dots': 5,
        'dots_why': {
          'adds': ['Own house', 'Bill of ₹2,500 a month or more'],
          'takes': ['Wants a loan, pre-check not done'],
          'grey': false,
        },
        'dots_word': 'Very strong',
        'next_step': 'Visit: Sunita Gupta, Kamla Nagar',
        'next_step_at': '2026-10-31T05:00:00+00:00',
        'help_open': true,
        'form_answers': {'demo': true},
        'created_at': '2026-10-28T13:10:00+00:00',
        'updated_at': '2026-10-29T10:55:00.123456+00:00',
      });
      expect(l.name, 'Sunita Gupta');
      expect(l.mainPhone, '9837010001');
      expect(l.monthlyBill, 3400);
      expect(l.sanctionedKw, 2.0);
      expect(l.decidesBy, DateTime(2026, 11, 12));
      expect(l.ownerName, 'Aryan');
      expect(l.stageLabel, 'Survey booked');
      expect(l.stagePosition, 3);
      expect(l.isHot, isTrue);
      expect(l.helpOpen, isTrue);
      expect(l.dotsAdds, hasLength(2));
      expect(l.dotsTakes.single, 'Wants a loan, pre-check not done');
      expect(l.dotsGrey, isFalse);
      expect(l.nextStepAt, DateTime.utc(2026, 10, 31, 5));
      expect(l.nextStepAt!.isUtc, isTrue);
      expect(l.formAnswers['demo'], isTrue);
    });

    test('a leads row from a function, without the names, still reads', () {
      final l = LeadRow.fromMap({
        'id': 'l2',
        'name': 'Komal Sinha',
        'phones': ['9837010003'],
        'source': 'walk_in',
        'pay_way': 'not_asked',
        'stage': 'new',
        'status': 'open',
        'dots': 1,
        'dots_why': {'adds': [], 'takes': [], 'grey': false},
      });
      expect(l.ownerName, isNull);
      expect(l.helpOpen, isFalse);
      expect(l.dotsWord, 'Weak');
      expect(l.area, isNull);
      expect(l.isOpen, isTrue);
    });

    test('the search box matches the name, the area and any phone', () {
      final l = LeadRow.fromMap({
        'id': 'l3',
        'name': 'Rakesh Agarwal',
        'phones': ['9837010001'],
        'second_contact_phone': '9837010009',
        'area': 'Kamla Nagar',
        'source': 'call',
        'stage': 'new',
        'status': 'open',
      });
      expect(l.matches('raKesh'), isTrue);
      expect(l.matches('kamla'), isTrue);
      expect(l.matches('98370 10001'), isTrue);
      expect(l.matches('+91 98370 10009'), isTrue);
      expect(l.matches('10001'), isTrue);
      expect(l.matches('Sikandra'), isFalse);
      expect(l.matches('5555'), isFalse);
      expect(l.matches(''), isTrue);
    });

    test('the lead code finds the lead, with its letters or by the number alone (Build 20, note 151)', () {
      final l = LeadRow.fromMap({'id': 'l4', 'name': 'Pooja Verma', 'phones': ['9837011111'], 'code': 'AG1042', 'source': 'call', 'stage': 'new', 'status': 'open'});
      expect(l.code, 'AG1042');
      expect(l.matches('AG1042'), isTrue);
      expect(l.matches('ag 1042'), isTrue);
      expect(l.matches('1042'), isTrue);
      expect(l.matches('AG1043'), isFalse);
      expect(leadCodeMatches('AG1042', '104'), isFalse);
      expect(leadCodeMatches(null, '1042'), isFalse);
    });
  });

  group('a timeline row', () {
    test('a call with its result, tags and next step', () {
      final t = TimelineLine.fromMap({
        'id': 41,
        'at': '2026-10-30T03:42:00+00:00',
        'by_staff': 's-aryan',
        'lead_id': 'l1',
        'job_id': null,
        'kind': 'call',
        'summary': 'Call by Aryan: Talked',
        'note': 'Confirmed the survey for tomorrow.',
        'result': 'talked',
        'tags': ['asked_quote_or_visit'],
        'next_step_at': '2026-11-02T04:30:00+00:00',
        'verified': false,
        'ref_table': 'tasks',
        'ref_id': 't1',
        'detail': {},
      });
      expect(t.id, 41);
      expect(t.kind, 'call');
      expect(t.result, 'talked');
      expect(t.tags, ['asked_quote_or_visit']);
      expect(t.verified, isFalse);
      expect(t.at, DateTime.utc(2026, 10, 30, 3, 42));
      expect(t.nextStepAt, DateTime.utc(2026, 11, 2, 4, 30));
      expect(t.jobId, isNull);
    });

    test('a stage line with no note, and the order newest first', () {
      final a = TimelineLine.fromMap({'id': 7, 'at': '2026-10-29T10:00:00Z', 'kind': 'stage', 'summary': 'Stage: Contacted', 'tags': [], 'detail': {'from': 'new', 'to': 'contacted'}});
      final b = TimelineLine.fromMap({'id': 8, 'at': '2026-10-29T10:00:00Z', 'kind': 'note', 'summary': 'Note by Anjali', 'tags': ['price']});
      final c = TimelineLine.fromMap({'id': 3, 'at': '2026-10-30T10:00:00Z', 'kind': 'call', 'summary': 'Call by Anjali: Busy', 'tags': []});
      expect(a.note, isNull);
      expect(a.detail['to'], 'contacted');
      final lines = [a, b, c]..sort(TimelineLine.newestFirst);
      expect([for (final x in lines) x.id], [3, 8, 7]);
    });
  });

  group('the other rows on the lead page', () {
    test('a task, a visit and a requirement line', () {
      final task = LeadTask.fromMap({'id': 't1', 'kind': 'first_call', 'title': 'First call: Komal Sinha', 'due_at': '2026-11-02T04:35:00Z', 'status': 'open'});
      expect(task.isCall, isTrue);
      expect(task.closesByHand, isFalse);
      final quote = LeadTask.fromMap({'id': 't2', 'kind': 'quote', 'title': 'Make the quote: Komal Sinha', 'due_at': '2026-11-02T13:30:00Z', 'status': 'open'});
      expect(quote.closesByHand, isTrue);

      final visit = VisitBooking.fromMap({
        'id': 'b1',
        'lead_id': 'l1',
        'day': '2026-10-31',
        'slot': 'morning',
        'exact_time': '10:30:00',
        'visit_at': '2026-10-31T05:00:00+00:00',
        'executive_id': 's-aryan',
        'status': 'confirmed',
        'over_cap': false,
        'leads': {'name': 'Sunita Gupta', 'area': 'Kamla Nagar'},
      });
      expect(visit.isOpen, isTrue);
      expect(visit.time, (hour: 10, minute: 30));
      expect(visit.leadName, 'Sunita Gupta');
      expect(visit.day, DateTime(2026, 10, 31));

      final line = RequirementLine.fromMap({
        'id': 'r1',
        'name': '3 kW on-grid, with the bank loan',
        'version': 2,
        'basis': 'measured',
        'made_how': 'visit',
        'active': true,
        'panel_brand': 'Waaree',
        'panel_watt': '545',
        'panel_count': 6,
        'panel_kwp': 3.27,
        'panel_in_list': true,
        'inverter_brand': 'Solis',
        'inverter_model': 'S6 3 kW hybrid',
        'inverter_in_list': false,
        'structure_mounting': 'elevated',
        'structure_height': '6x8',
      });
      expect(line.version, 2);
      expect(line.notInList, ['Inverter']);
      expect(line.summary, 'Waaree 545 W, 6 panels (3.27 kWp), Solis S6 3 kW hybrid, elevated structure 6x8 ft');
    });

    test('a staff member with the rights of two roles', () {
      final p = StaffMember.fromMap({
        'id': 's1',
        'name': 'Shravan (CEO)',
        'active': true,
        'staff_roles': [
          {'roles': {'key': 'owner', 'name': 'Owner', 'rights': ['leads.all', 'leads.assign']}},
          {'roles': {'key': 'installation_lead', 'name': 'Installation lead', 'rights': ['site_checks.do']}},
        ],
      });
      expect(p.roleKeys, {'owner', 'installation_lead'});
      expect(p.worksLeads, isTrue);
      expect(p.isInstaller, isTrue);
      expect(p.isExecutive, isFalse);
      final dir = StaffDirectory([p]);
      expect(dir.nameOf('s1'), 'Shravan (CEO)');
      expect(dir.nameOf(null), 'Nobody yet');
      expect(dir.defaultInstaller?.id, 's1');
    });

    test('the CRM settings give the slot hours', () {
      final s = CrmSettings.fromMap({
        'slots': {'morning': ['10:00', '13:00'], 'afternoon': ['13:00', '16:00'], 'evening': ['16:00', '19:30']},
        'visits_per_slot': 3,
      });
      expect(s.slotHours('morning'), '10 to 1');
      expect(s.slotHours('evening'), '4 to 7:30');
      expect(s.visitsPerSlot, 3);
      expect(s.slotStart('afternoon'), (hour: 13, minute: 0));
      expect(const CrmSettings().slotHours('afternoon'), '1 to 4');
    });
  });

  group('small rules', () {
    test('phone numbers are cleaned like the database does', () {
      expect(cleanPhone('+91 98370 10001'), '9837010001');
      expect(cleanPhone('098370-10001'), '9837010001');
      expect(cleanPhone('9837010001'), '9837010001');
      expect(cleanPhone('5837010001'), isNull);
      expect(cleanPhone('12345'), isNull);
      expect(showPhone('9837010001'), '98370 10001');
    });

    test('a task title without the lead name', () {
      expect(shortStep('First call: Rakesh Agarwal', 'Rakesh Agarwal'), 'First call');
      expect(shortStep('Call Rakesh Agarwal', 'Rakesh Agarwal'), 'Call');
      expect(shortStep('Visit: Rakesh Agarwal, Kamla Nagar', 'Rakesh Agarwal'), 'Visit, Kamla Nagar');
      expect(shortStep('Call Rakesh Agarwal (from Anjali)', 'Rakesh Agarwal'), 'Call (from Anjali)');
      expect(shortStep('Make the quote', 'Rakesh Agarwal'), 'Make the quote');
    });

    test('times are shown on the office clock', () {
      final now = DateTime.utc(2026, 11, 2, 5, 0); // Monday 10:30 am in Agra
      expect(OfficeTime.when(DateTime.utc(2026, 11, 2, 6, 30), now: now), 'Today 12:00 pm');
      expect(OfficeTime.when(DateTime.utc(2026, 11, 3, 5, 30), now: now), 'Tomorrow 11:00 am');
      expect(OfficeTime.when(DateTime.utc(2026, 11, 7, 5, 0), now: now), 'Sat 10:30 am');
      expect(OfficeTime.when(DateTime.utc(2026, 11, 10, 5, 0), now: now), 'Tue 10 Nov');
      expect(OfficeTime.when(DateTime.utc(2026, 11, 1, 20, 0), now: now), 'Today 1:30 am');
      expect(OfficeTime.dayAndTime(DateTime.utc(2026, 11, 2, 12, 0), now: now), 'Mon 2 Nov, 5:30 pm');
      expect(OfficeTime.dayLabel(DateTime.utc(2026, 11, 1, 12, 0), now: now), 'Yesterday');
      expect(OfficeTime.iso(DateTime(2026, 11, 2, 11, 0)), '2026-11-02T05:30:00.000Z');
      expect(OfficeTime.wall(DateTime.utc(2026, 11, 2, 18, 45)), DateTime(2026, 11, 3, 0, 15));
    });

    test('how late a next step is', () {
      final now = DateTime.utc(2026, 11, 2, 5, 0);
      expect(OfficeTime.late(now.add(const Duration(minutes: 5)), now: now), isNull);
      expect(OfficeTime.late(now.subtract(const Duration(minutes: 25)), now: now), '25 min late');
      expect(OfficeTime.late(now.subtract(const Duration(hours: 3)), now: now), '3 h late');
      expect(OfficeTime.late(now.subtract(const Duration(hours: 26)), now: now), '1 day late');
      expect(OfficeTime.late(now.subtract(const Duration(hours: 50)), now: now), '2 days late');
    });

    test('the next working day skips Sunday', () {
      expect(OfficeTime.nextWorkingDay(DateTime(2026, 11, 6)), DateTime(2026, 11, 7)); // Friday to Saturday
      expect(OfficeTime.nextWorkingDay(DateTime(2026, 11, 7)), DateTime(2026, 11, 9)); // Saturday to Monday
    });

    test('a product picked or typed in the same field', () {
      expect(ProductList.wattFigures('545'), '545');
      expect(ProductList.wattFigures('545 W'), '545');
      expect(ProductList.wattFigures('550Wp'), '550');
      expect(ProductList.wattFigures('545 W TOPCon'), isNull);
      expect(ProductList.panel('waaree', '545 W TOPCon')?.cell, 'topcon');
      expect(ProductList.panel('Waaree', '540')?.module, 'glass_backsheet');
      expect(ProductList.panel('Adani', '545'), isNull);
      expect(ProductList.inverter('Growatt', '3 kW on-grid, single phase')?.kw, 3);
      expect(ProductList.inverter('Solis', 'S6 3 kW hybrid'), isNull);
    });

    test('what the rights offer', () {
      expect(const LeadRights({'leads.assigned', 'quotes.make'}).canWork, isTrue);
      expect(const LeadRights({'leads.assigned'}).canAssign, isFalse);
      expect(const LeadRights({'leads.assign', 'leads.sales_team'}).followsTeam, isTrue);
      expect(const LeadRights({'jobs.assigned', 'site_checks.do'}).onlySiteChecks, isTrue);
      expect(const LeadRights({'jobs.all'}).canWork, isFalse);
    });

    test('rupees with Indian grouping', () {
      expect(rupees(185000), '₹1,85,000');
      expect(rupees(1000), '₹1,000');
      expect(rupees(999), '₹999');
      expect(rupees(10000000), '₹1,00,00,000');
      expect(plainNumber(3.0), '3');
      expect(plainNumber(3.27), '3.27');
    });
  });
}
