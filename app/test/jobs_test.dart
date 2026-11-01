import 'package:arka/modules/jobs/jobs_format.dart';
import 'package:arka/modules/jobs/jobs_models.dart';
import 'package:arka/modules/jobs/jobs_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Rows as the database sends them (supabase/SCHEMA.md), and the rules the job screens show.

Map<String, dynamic> jobListRow([Map<String, dynamic> change = const {}]) => {
      'id': 'j1',
      'job_no': 'STG_2026_045',
      'job_year': 2026,
      'job_seq': 45,
      'lead_id': 'l1',
      'customer_id': 'c1',
      'quote_id': null,
      'segment': 'residential',
      'variant': 'standard',
      'pay_way': 'bank_loan',
      'discom': 'Torrent Power',
      'system_kw': 3,
      'system_type': 'on_grid',
      'installed_kw': '3.24',
      'stage': 'net_meter',
      'stage_since': '2026-10-24T04:30:00+00:00',
      'state': 'active',
      'portal_app_no': 'PMSG/UP/2026/100045',
      'portal_registered_on': '2026-10-08',
      'discom_approved_on': '2026-10-12',
      'dcr_cert_no': '1234567890123456',
      'net_meter_no': null,
      'solar_on_at': null,
      'handover_at': null,
      'central_subsidy_on': null,
      'state_subsidy_on': null,
      'second_contact_name': 'Raj Rawat',
      'second_contact_phone': '9837010002',
      'tracking_code': 'abc',
      'booked_by': 's1',
      'booked_at': '2026-10-02T06:00:00+00:00',
      'customer_name': 'Kavita Rawat',
      'customer_phones': ['9837010001'],
      'customer_area': 'Shastripuram',
      'sales_executive_name': 'Aryan',
      'stage_label': 'Net meter',
      'steps_open': 1,
      'next_step_title': 'Inspection and net meter',
      'portal_age_days': 24,
      'price': 185000,
      'paid_by_customer': '6000.00',
      ...change,
    };

Map<String, dynamic> stepRow([Map<String, dynamic> change = const {}]) => {
      'id': 'st1',
      'job_id': 'j1',
      'recipe_key': 'net_meter',
      'stage': 'net_meter',
      'position': 5,
      'kind': 'check',
      'title': 'Inspection and net meter',
      'optional': false,
      'owner_id': 's5',
      'status': 'todo',
      'next_check_on': '2026-11-08',
      'value': null,
      'proof_path': null,
      'note': null,
      'done_by': null,
      'done_at': null,
      ...change,
    };

void main() {
  group('reading rows', () {
    test('a job_list row, with numbers sent as numbers or as text', () {
      final j = JobRow.fromMap(jobListRow());
      expect(j.jobNo, 'STG_2026_045');
      expect(j.customerName, 'Kavita Rawat');
      expect(j.customerPhones, ['9837010001']);
      expect(j.systemKw, 3.0);
      expect(j.installedKw, 3.24);
      expect(j.isLoan, isTrue);
      expect(j.stepsOpen, 1);
      expect(j.portalAgeDays, 24);
      expect(j.price, 185000);
      expect(j.paidByCustomer, 6000);
      expect(j.seesMoney, isTrue);
      expect(j.stageSince, DateTime.utc(2026, 10, 24, 4, 30));
      expect(j.portalRegisteredOn, DateTime.utc(2026, 10, 8));
      expect(j.systemWords, '3 kW on-grid');
      expect(j.shortLine, '3 kW · Torrent Power · loan');
    });

    test('without money rights the price and the paid amount are empty', () {
      final j = JobRow.fromMap(jobListRow({'price': null, 'paid_by_customer': null, 'pay_way': 'own_funds'}));
      expect(j.price, isNull);
      expect(j.paidByCustomer, isNull);
      expect(j.seesMoney, isFalse);
      expect(j.shortLine, '3 kW · Torrent Power · own funds');
    });

    test('a cancel asked and a cancelled job', () {
      expect(JobRow.fromMap(jobListRow({'state': 'cancel_asked'})).cancelAsked, isTrue);
      expect(JobRow.fromMap(jobListRow({'state': 'cancelled'})).isCancelled, isTrue);
    });

    test('a step', () {
      final s = JobStep.fromMap(stepRow());
      expect(s.kind, 'check');
      expect(s.isTodo, isTrue);
      expect(s.ownerId, 's5');
      expect(s.nextCheckOn, DateTime.utc(2026, 11, 8));
      expect(s.doneByItself, isFalse);

      final done = JobStep.fromMap(stepRow({
        'recipe_key': 'dcr_number',
        'kind': 'do',
        'status': 'done',
        'value': '1234567890123456',
        'done_by': 's4',
        'done_at': '2026-10-22T08:15:00+00:00',
      }));
      expect(done.isDone, isTrue);
      expect(done.value, '1234567890123456');
      expect(done.doneAt, DateTime.utc(2026, 10, 22, 8, 15));
      expect(JobStep.fromMap(stepRow({'recipe_key': 'verify_documents'})).doneByItself, isTrue);
    });

    test('a cheque collection, and where it can go next', () {
      final c = Collection.fromMap({
        'id': 'col1',
        'receipt_no': 12,
        'job_id': 'j1',
        'step_id': 'p2',
        'payer': 'customer',
        'amount': '50000.00',
        'mode': 'cheque',
        'reference': null,
        'receipt_path': null,
        'cheque_no': '004512',
        'cheque_bank': 'SBI, Dayal Bagh',
        'cheque_date': '2026-10-30',
        'cheque_photo_path': 'jobs/STG_2026_051/STG_2026_051_Cheque_004512.jpg',
        'state': 'with_executive',
        'held_by': 's2',
        'state_at': '2026-10-30T06:02:00+00:00',
        'collected_by': 's2',
        'collected_at': '2026-10-30T06:02:00+00:00',
        'lat': 27.2,
        'lng': 78.0,
      });
      expect(c.receiptNo, 12);
      expect(c.amount, 50000);
      expect(c.isCheque, isTrue);
      expect(c.chequeDate, DateTime.utc(2026, 10, 30));
      expect(c.clearing, isTrue);
      expect(c.heldBy, 's2');
      expect(c.nextPlaces, ['at_office', 'deposited', 'cleared', 'bounced']);

      final cash = Collection.fromMap({'id': 'col2', 'amount': 5000, 'mode': 'upi', 'state': 'collected', 'reference': 'UPI123'});
      expect(cash.nextPlaces, isEmpty);
      expect(cash.clearing, isFalse);
    });

    test('a payment step with a balance left', () {
      final p = PaymentStep.fromMap({
        'id': 'p2',
        'job_id': 'j1',
        'position': 2,
        'kind': 'booking',
        'label': 'At booking',
        'payer': 'customer',
        'amount_due': '54500.00',
        'due_stage': 'booking',
        'is_due': true,
        'collect_at': '2026-11-02T12:30:00+00:00',
        'collector_id': 's2',
        'amount_paid': 50000,
        'amount_verified': 0,
        'status': 'collection_set',
      });
      expect(p.balance, 4500);
      expect(p.waiting, isTrue);
      expect(p.fromBank, isFalse);
      expect(p.collectAt, DateTime.utc(2026, 11, 2, 12, 30));
    });

    test('stage words fall back to the database\'s own when none load', () {
      final names = StageNames.fromRows(const []);
      expect(names.stageCount, 9);
      expect(names.numbered('net_meter'), '6 Net meter');
      expect(names.label('loan', 'wcr_bank_visit'), 'WCR and bank visit');
    });
  });

  group('money', () {
    test('rupees with Indian grouping', () {
      expect(inr(120000), '₹1,20,000');
      expect(inr(1179000), '₹11,79,000');
      expect(inr(54500), '₹54,500');
      expect(inr(999), '₹999');
      expect(inr(1250.5), '₹1,250.50');
      expect(inr(null), '');
    });

    test('less than agreed stays on the step; more moves on (the spec example: 1,70,000 with a 5,000 token)', () {
      // token 5,000; at booking 35% less the token; before dispatch 50%; after installation 15%
      const dues = [5000.0, 54500.0, 85000.0, 25500.0];
      expect(paidInOrder(dues, 5000 + 50000), [5000, 50000, 0, 0]);
      expect(paidInOrder(dues, 5000 + 60000), [5000, 54500, 5500, 0]);
      expect(paidInOrder(dues, 200000), dues);
    });
  });

  group('what a job waits for', () {
    final since = DateTime.utc(2026, 10, 1, 4, 30); // 10:00 am in India
    JobRow job([Map<String, dynamic> change = const {}]) =>
        JobRow.fromMap(jobListRow({'stage_since': since.toIso8601String(), 'steps_open': 1, ...change}));

    test('a Check step within its usual time, then over it', () {
      final s = JobStep.fromMap(stepRow({'next_check_on': '2026-10-16'}));
      expect(jobStatus(job: job(), waiting: s, usualDays: 15, now: DateTime.utc(2026, 10, 10, 6)).words, 'Day 9, usually 15');
      final over = jobStatus(job: job(), waiting: s, usualDays: 15, now: DateTime.utc(2026, 10, 20, 6));
      expect(over.health, JobHealth.outside);
      expect(over.words, '4 days over the usual 15');
    });

    test('a Do step is ours: on track, then late after its days', () {
      final s = JobStep.fromMap(stepRow({'kind': 'do', 'recipe_key': 'dvvnl_file'}));
      expect(jobStatus(job: job(), waiting: s, usualDays: 2, now: DateTime.utc(2026, 10, 2, 6)).health, JobHealth.onTrack);
      final behind = jobStatus(job: job(), waiting: s, usualDays: 2, now: DateTime.utc(2026, 10, 6, 6));
      expect(behind.health, JobHealth.late);
      expect(behind.words, 'We are 3 days late');
    });

    test('an Ask step waits on the customer', () {
      final s = JobStep.fromMap(stepRow({'kind': 'ask', 'recipe_key': 'updates_number'}));
      expect(jobStatus(job: job(), waiting: s, usualDays: 0, now: DateTime.utc(2026, 10, 2)).health, JobHealth.customer);
    });

    test('every required step done: ready to move on, or in service at the last stage', () {
      expect(jobStatus(job: job({'steps_open': 0}), waiting: null, usualDays: null, now: DateTime.utc(2026, 10, 2)).health, JobHealth.ready);
      expect(jobStatus(job: job({'steps_open': 0, 'stage': 'service'}), waiting: null, usualDays: null, now: DateTime.utc(2026, 10, 2)).health,
          JobHealth.service);
      expect(jobStatus(job: job({'state': 'cancelled'}), waiting: null, usualDays: null, now: DateTime.utc(2026, 10, 2)).health,
          JobHealth.cancelled);
    });

    test('the step waited for is the first required open one', () {
      final steps = [
        JobStep.fromMap(stepRow({'id': 'a', 'position': 1, 'status': 'done'})),
        JobStep.fromMap(stepRow({'id': 'b', 'position': 2, 'optional': true})),
        JobStep.fromMap(stepRow({'id': 'c', 'position': 3})),
      ];
      expect(waitingStep(steps)?.id, 'c');
      expect(waitingStep(steps.take(2).toList())?.id, 'b');
      expect(waitingStep(const []), isNull);
    });

    test('the next stage skips a stage with no steps on this job', () {
      final names = StageNames.fallback;
      final detail = JobDetail(
        job: JobRow.fromMap(jobListRow({'stage': 'solar_on'})),
        steps: [
          JobStep.fromMap(stepRow({'id': 'x', 'stage': 'solar_on'})),
          JobStep.fromMap(stepRow({'id': 'y', 'stage': 'service', 'recipe_key': 'closure'})),
        ],
        history: const [],
        people: const [],
        documents: const [],
        payments: const [],
        collections: const [],
        loan: null,
        cancellations: const [],
        tickets: const [],
        timeline: const [],
      );
      expect(detail.nextStage(names), 'service');
    });
  });

  group('words and times', () {
    test('India time: a wall-clock time and back', () {
      final at = Ist.moment(DateTime.utc(2026, 11, 2), 18, 0);
      expect(at.toIso8601String(), '2026-11-02T12:30:00.000Z');
      expect(Ist.dayOf(DateTime.utc(2026, 11, 1, 20, 0)), DateTime.utc(2026, 11, 2)); // 1:30 am the next day in India
      expect(Ist.dateParam(DateTime.utc(2026, 11, 2)), '2026-11-02');
      expect(clockWords(at), '6:00 pm');
      expect(dayWords(DateTime.utc(2001, 3, 5), relative: false), '5 Mar 2001');
    });

    test('portal-ready file names', () {
      expect(fileFor('STG_2026_045', 'Aadhaar front', ext: 'pdf'), 'jobs/STG_2026_045/STG_2026_045_Aadhaar_front.pdf');
      expect(fileFor('STG_2026_045', 'Cheque 004512'), 'jobs/STG_2026_045/STG_2026_045_Cheque_004512.jpg');
    });

    test('the database codes in plain words', () {
      expect(JobsRepository.explain(PostgrestException(message: 'steps_open')), 'Required steps of this stage are still open.');
      expect(JobsRepository.explain(PostgrestException(message: 'bank_amount_required')), 'A loan job needs the bank amount, up to the price.');
      expect(JobsRepository.explain(PostgrestException(message: 'amount_required')), 'Type an amount more than ₹0.');
      expect(JobsRepository.explain(PostgrestException(message: 'not_allowed'), {'not_allowed': 'Only the owner.'}), 'Only the owner.');
      expect(JobsRepository.explain(Exception('SocketException')), 'That did not go through. Check the network and try again.');
    });
  });
}
