// Fixed demo values for the step proof and receipts ledger screenshots (Build 14, jobs-money): a
// stand-in for the camera and the bucket, the steps with their proof and history, the conditional
// DISCOM steps, and Anil Bansal's ledger with its dues, receipts, a reversal and a variation.
import 'dart:typed_data';

import 'package:arka/core/data/photos.dart';
import 'package:arka/modules/jobs/job_proof.dart';
import 'package:arka/modules/jobs/jobs_models.dart';
import 'package:arka/modules/jobs/jobs_repository.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;

import 'fakes.dart';
import 'jobs_fakes.dart' as jf;

/// A small gray JPEG, as a photo just taken.
Uint8List samplePhoto() => Uint8List.fromList(img.encodeJpg(img.Image(width: 16, height: 12)..clear(img.ColorRgb8(170, 176, 170))));

/// The camera and the bucket, without either: a pick gives [samplePhoto], an upload keeps the path
/// at the demo clock, and kept photos show as their soft tiles.
class FakePhotoStore extends JobPhotoStore {
  const FakePhotoStore();

  @override
  bool get hasCamera => false;

  @override
  Future<Uint8List?> pick({required bool camera}) async => samplePhoto();

  @override
  Future<StoredPhoto> upload(String path, Uint8List jpeg, {double? lat, double? lng}) async => StoredPhoto(path: path, at: demoNow, lat: lat, lng: lng);

  @override
  Future<Map<String, ImageProvider>> images(List<String> paths) async => const {};

  @override
  Future<({double lat, double lng})?> place() async => null;
}

Map<String, dynamic> _photo(String path, DateTime at) => StoredPhoto(path: path, at: at).toJson();

// ----- proof, as the recipe gives it (contract 4.3)

const ProofField receiptPhoto = ProofField(key: 'receipt_photo', label: 'Receipt photo', type: 'photo', required: true, locked: true);
const ProofField estimateNo = ProofField(key: 'estimate_no', label: 'Estimate number', type: 'text', required: true);
const ProofField estimateAmount = ProofField(key: 'amount', label: 'Amount', type: 'number', unit: '₹', required: true);
const ProofField paidOn = ProofField(key: 'paid_on', label: 'Date paid', type: 'date', required: true);

/// Estimate paid (note 16): the receipt photo, the estimate number, the amount and the date paid.
const List<ProofField> estimateProof = [receiptPhoto, estimateNo, estimateAmount, paidOn];

/// The recipe with the Build 14 steps: the DISCOM corrections (conditional, from booking) and the
/// referral ask.
final Map<String, RecipeStep> moneyRecipe = {
  ...jf.demoRecipe,
  'name_correction': const RecipeStep(
    key: 'name_correction',
    stage: 'discom_approval',
    position: 0,
    kind: 'do',
    title: 'Name correction at the DISCOM',
    roleKey: 'inventory',
    optional: false,
    dueDays: 21,
    condition: 'name_mismatch',
    startStage: 'booking',
  ),
  'load_enhancement': const RecipeStep(
    key: 'load_enhancement',
    stage: 'discom_approval',
    position: 0,
    kind: 'do',
    title: 'Load enhancement at the DISCOM',
    roleKey: 'inventory',
    optional: false,
    dueDays: 21,
    condition: 'load_short',
    startStage: 'booking',
  ),
  'referral_ask': const RecipeStep(key: 'referral_ask', stage: 'solar_on', position: 4, kind: 'ask', title: 'Ask for referrals', roleKey: 'sales_exec', optional: true, dueDays: 7),
};

// ----- Kavita Rawat at 6 Net meter: Estimate paid to do (the confirm sheet), or just done (the Undo
// bar), or done, reopened and done again (the step's history)

JobDetail _kavitaWith(JobStep Function(JobStep s) change, {List<TimelineLine> lines = const []}) =>
    jf.demoKavita.copyWith(steps: [for (final s in jf.demoKavita.steps) change(s)], timeline: [...lines, ...jf.demoKavita.timeline]);

/// Estimate paid still to do, with its proof: Pankaj's open step.
final JobDetail kavitaEstimateOpen = _kavitaWith((s) => s.recipeKey == 'estimate_paid'
    ? JobStep(id: s.id, jobId: s.jobId, recipeKey: s.recipeKey, stage: s.stage, position: s.position, kind: s.kind, title: s.title, optional: s.optional, status: 'todo', ownerId: s.ownerId, proof: estimateProof)
    : (s.recipeKey == 'net_meter' ? s.copyWith(proof: const [ProofField(key: 'meter_no', label: 'Net meter number', type: 'text', required: true, locked: true)]) : s));

/// The values Pankaj gave: the receipt photo, the estimate number, ₹2,500, paid on 24 Oct.
Map<String, dynamic> estimateValues(DateTime at, {String number = 'TP/AGR/EST/26/4471', num amount = 2500}) => {
      'receipt_photo': [_photo('kavita/steps/kavita_estimate_paid/receipt_photo-1.jpg', at)],
      'estimate_no': number,
      'amount': amount,
      'paid_on': OfficeDay.iso(at),
    };

/// Estimate paid, just done this morning by Pankaj: the Undo bar's moment.
final JobDetail kavitaEstimateJustDone = _kavitaWith((s) => s.recipeKey == 'estimate_paid'
    ? s.copyWith(status: 'done', doneBy: 'pankaj', doneAt: jf.ago(0, 9, 41), proof: estimateProof, values: estimateValues(jf.ago(0, 9, 41)), undoUntil: jf.ago(0, 9, 41).add(const Duration(seconds: 30)))
    : s);

/// Estimate paid done on 24 Oct with the wrong amount, reopened by Shravan the next morning, done again.
final JobDetail kavitaEstimateHistory = _kavitaWith(
  (s) => s.recipeKey == 'estimate_paid'
      ? s.copyWith(status: 'done', doneBy: 'pankaj', doneAt: jf.ago(5, 11, 20), proof: estimateProof, values: {
          ...estimateValues(jf.ago(5, 11, 20)),
          extraPhotosKey: [_photo('kavita/steps/kavita_estimate_paid/extra-2.jpg', jf.ago(5, 11, 19))],
        })
      : s,
);

/// The step lines of Kavita's Estimate paid: done, reopened with the reason, done again.
final List<TimelineLine> kavitaEstimateLines = [
  TimelineLine(
    id: 31,
    at: jf.ago(6, 10, 5),
    kind: 'step',
    summary: 'Estimate paid',
    byStaff: 'pankaj',
    detail: {'step_id': 'kavita_estimate_paid', 'recipe_key': 'estimate_paid', 'action': 'done', 'values': estimateValues(jf.ago(6, 10, 5), amount: 250)},
  ),
  TimelineLine(
    id: 34,
    at: jf.ago(5, 9, 30),
    kind: 'step',
    summary: 'Estimate paid reopened',
    byStaff: 'shravan',
    detail: {
      'step_id': 'kavita_estimate_paid',
      'recipe_key': 'estimate_paid',
      'action': 'reopened',
      'reason': 'The amount says ₹250; the receipt says ₹2,500',
      'values': estimateValues(jf.ago(6, 10, 5), amount: 250),
    },
  ),
  TimelineLine(
    id: 36,
    at: jf.ago(5, 11, 20),
    kind: 'step',
    summary: 'Estimate paid',
    byStaff: 'pankaj',
    detail: {
      'step_id': 'kavita_estimate_paid',
      'recipe_key': 'estimate_paid',
      'action': 'done',
      'values': {
        ...estimateValues(jf.ago(5, 11, 20)),
        extraPhotosKey: [_photo('kavita/steps/kavita_estimate_paid/extra-2.jpg', jf.ago(5, 11, 19))],
      },
    },
  ),
];

/// Office dates as the database takes them.
class OfficeDay {
  static String iso(DateTime moment) {
    final d = moment.toUtc().add(const Duration(hours: 5, minutes: 30));
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }
}

// ----- Anil Bansal's ledger: own funds, ₹1,70,000 and a ₹8,000 variation, at 2 Registration

PaymentStep _due(String id, int position, String kind, String label, num due, {String? stage, bool isDue = false, num paid = 0, String status = 'not_due', DateTime? collectAt, String? collector}) =>
    PaymentStep.fromMap({
      'id': id,
      'job_id': 'anil',
      'position': position,
      'kind': kind,
      'label': label,
      'payer': 'customer',
      'amount_due': due,
      'due_stage': stage,
      'is_due': isDue,
      'amount_paid': paid,
      'amount_verified': status == 'verified' ? paid : 0,
      'status': status,
      'collect_at': collectAt?.toUtc().toIso8601String(),
      'collector_id': collector,
    });

Collection _receipt(String id, int no, num amount, String mode, String kind, DateTime at, {String? step, String state = 'collected', String? reference, String? chequeNo, String? bank, String? reverses, String? reversedBy, String? reason, String? photo}) =>
    Collection.fromMap({
      'id': id,
      'receipt_no': no,
      'job_id': 'anil',
      'step_id': step,
      'payer': 'customer',
      'amount': amount,
      'mode': mode,
      'kind': kind,
      'reference': reference,
      'receipt_path': mode == 'cash' ? photo : null,
      'cheque_no': chequeNo,
      'cheque_bank': bank,
      'cheque_date': chequeNo == null ? null : OfficeDay.iso(at),
      'cheque_photo_path': chequeNo == null ? null : photo,
      'state': state,
      'held_by': mode == 'cheque' ? 'aryan' : null,
      'state_at': at.toUtc().toIso8601String(),
      'collected_by': 'aryan',
      'collected_at': at.toUtc().toIso8601String(),
      'reverses': reverses,
      'reversed_by': reversedBy,
      'reverse_reason': reason,
    });

final List<PaymentStep> anilDues = [
  _due('anil_p1', 1, 'token', 'Token', 5000, stage: 'booking', isDue: true, paid: 5000, status: 'verified'),
  _due('anil_p2', 2, 'booking', 'At booking', 54500, stage: 'booking', isDue: true, paid: 10000, status: 'collection_set', collectAt: jf.later(3, 18, 0), collector: 'aryan'),
  _due('anil_p3', 3, 'before_dispatch', 'Before dispatch', 85000, stage: 'payment'),
  _due('anil_p4', 4, 'after_installation', 'After installation', 25500, stage: 'solar_on'),
  _due('anil_p5', 5, 'variation', 'Variation: a taller structure, 2 m', 8000, stage: 'installation'),
];

final List<Collection> anilReceipts = [
  _receipt('anil_c4', 24, 50000, 'cheque', 'milestone', jf.ago(0, 9, 32), step: 'anil_p2', state: 'with_executive', chequeNo: '004512', bank: 'SBI, Dayal Bagh', photo: 'anil/money/cheque-1.jpg'),
  _receipt('anil_c5', 25, -5000, 'cash', 'milestone', jf.ago(1, 17, 5), reverses: 'anil_c3', reason: 'Typed twice; the same money as receipt 21'),
  _receipt('anil_c3', 23, 5000, 'cash', 'booking', jf.ago(2, 12, 10), step: 'anil_p1', reversedBy: 'anil_c5', reason: 'Typed twice; the same money as receipt 21', photo: 'anil/money/receipt-3.jpg'),
  _receipt('anil_c2', 22, 10000, 'cash', 'advance', jf.ago(2, 12, 0), photo: 'anil/money/receipt-2.jpg'),
  _receipt('anil_c1', 21, 5000, 'upi', 'booking', jf.ago(4, 11, 30), step: 'anil_p1', state: 'verified', reference: 'UPI641120'),
];

/// Name correction at the DISCOM, added at Won (the bill is in his father's name): Pankaj's, open from
/// booking on, with its proof.
const JobStep anilNameCorrection = JobStep(
  id: 'anil_name_correction',
  jobId: 'anil',
  recipeKey: 'name_correction',
  stage: 'discom_approval',
  position: 0,
  kind: 'do',
  title: 'Name correction at the DISCOM',
  optional: false,
  status: 'todo',
  ownerId: 'pankaj',
  proof: [
    ProofField(key: 'application_no', label: 'Application number', type: 'text', required: true, locked: true),
    ProofField(key: 'fee_receipt', label: 'Fee receipt', type: 'photo', required: true, locked: true),
    ProofField(key: 'new_bill', label: 'The new bill with the corrected name', type: 'photo', required: true, locked: true),
  ],
);

/// Anil's job page with the ledger: the dues, the receipts, the view's totals and the name correction.
final JobDetail anilLedger = jf.demoAnil.copyWith(
  steps: [...jf.demoAnil.steps, anilNameCorrection],
  payments: anilDues,
  collections: anilReceipts,
  money: const JobMoney(planned: 178000, received: 15000, dueNow: 44500, credit: 0),
);

/// The overrides the jobs-money screenshots read: the stage words, the recipe with the Build 14 steps,
/// the team, Settings, the photo stand-in, and the job pages given.
List<Override> jobsMoneyOverrides({Map<String, JobDetail> jobs = const {}, Map<String, List<TimelineLine>> lines = const {}}) => [
      jobStageNamesProvider.overrideWith((ref) async => StageNames.fallback),
      jobRecipeProvider.overrideWith((ref) async => moneyRecipe),
      jobStaffProvider.overrideWith((ref) async => jf.demoJobStaff),
      jobSettingsProvider.overrideWith((ref) async => const OpsSettings()),
      jobCompanyProvider.overrideWith((ref) async => const CompanyDetails(name: 'ST Green Energy')),
      jobWhatsappTextsProvider.overrideWith((ref) async => const {}),
      jobPhotoStoreProvider.overrideWithValue(const FakePhotoStore()),
      for (final e in jobs.entries) jobDetailProvider(e.key).overrideWith((ref) async => e.value),
      for (final e in lines.entries) jobStepLinesProvider(e.key).overrideWith((ref) async => e.value),
    ];
