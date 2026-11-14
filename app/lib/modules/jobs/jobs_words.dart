import '../../core/ui/arka_ui.dart';
import 'job_waits.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';

// The words of the process, worked out from the rows: what a job waits for and on whom, the status
// tag, the board card, the money line, and the one line at the top of a stage. The boards write these
// by hand; here they come from the step's recipe key, its kind and the job's facts.

/// The colour of a status group.
ArkaStatus statusOf(JobHealth h) => switch (h) {
      JobHealth.late => ArkaStatus.late,
      JobHealth.outside => ArkaStatus.out,
      JobHealth.customer => ArkaStatus.cust,
      JobHealth.waiting || JobHealth.cancelled => ArkaStatus.wait,
      JobHealth.onTrack || JobHealth.ready || JobHealth.service => ArkaStatus.ok,
    };

/// The words for each status group, as the chips show them.
const healthWords = {
  JobHealth.late: 'We are late',
  JobHealth.ready: 'Ready to move on',
  JobHealth.outside: 'Outside is over its usual time',
  JobHealth.customer: 'Waiting on the customer',
  JobHealth.waiting: 'Waiting, within the usual time',
  JobHealth.onTrack: 'On track',
  JobHealth.service: 'In service',
  JobHealth.cancelled: 'Cancelled',
};

/// The outside party a Check step waits on: Torrent, DVVNL, SBI, the portal. [place] is the recipe's
/// place of the step (Build 15), which says it best.
String partyOf(JobStep s, JobRow job, {String? bank, String? place}) {
  if (place != null && place.isNotEmpty) return placeParty(place, bank: bank, discom: job.discom);
  switch (s.recipeKey) {
    case 'loan_sanctioned':
      return bank ?? 'The bank';
    case 'central_subsidy':
      return 'The central subsidy';
    case 'state_subsidy':
      return 'The UP subsidy';
  }
  return discomShort(job.discom);
}

/// What a step is about, as a noun: "Torrent feasibility", "SBI sanction", "Anil's PAN".
String stepThing(JobStep s, JobRow job, {String? bank}) {
  final name = possessive(job.customerName);
  final discom = discomShort(job.discom);
  switch (s.recipeKey) {
    case 'site_survey':
      return 'Site survey';
    case 'token':
      return 'Booking amount';
    case 'scan_documents':
      return 'Aadhaar, PAN, bill and passbook';
    case 'updates_number':
      return 'Our updates number on $name phone';
    case 'verify_documents':
      return '$name documents';
    case 'portal_register':
      return 'PM Surya Ghar registration';
    case 'agreement_made':
      return 'Agreement';
    case 'agreement_stamped':
      return 'Agreement stamped at $discom';
    case 'agreement_sent':
      return 'Stamped agreement on the portal';
    case 'feasibility_report':
      return 'Feasibility report';
    case 'agreement_approved':
      return '$name one-time code for the agreement';
    case 'discom_feasibility':
      return '$discom feasibility';
    case 'discom_fixes':
      return 'Fixes from the $discom check';
    case 'name_correction':
      return 'Name correction at $discom';
    case 'load_enhancement':
      return 'Load enhancement at $discom';
    case 'cash_before_dispatch':
      return '50% before dispatch';
    case 'loan_sanctioned':
      return '${bank ?? 'Bank'} sanction';
    case 'loan_balance':
      return '$name margin money';
    case 'dispatch':
      return 'Dispatch list';
    case 'serials':
      return 'Panel and inverter serials';
    case 'install':
      return 'Installation';
    case 'install_check':
      return 'Installation check';
    case 'install_approve':
      return 'Installation approval';
    case 'wcr_signed':
      return 'WCR signed';
    case 'dcr_number':
      return 'DCR certificate number';
    case 'portal_upload':
      return 'Installation upload on the portal';
    case 'dvvnl_file':
      return 'DVVNL file';
    case 'estimate_paid':
      return '$discom estimate';
    case 'net_meter':
      return '$discom net meter';
    case 'switch_on':
      return 'Switch on';
    case 'handover':
      return 'Handover';
    case 'cash_last_15':
      return 'The last 15%';
    case 'jcr_submitted':
      return 'JCR';
    case 'central_subsidy':
      return 'Central subsidy';
    case 'state_subsidy':
      return 'UP subsidy';
    case 'closure':
      return 'Closure';
    case 'referral_ask':
      return 'Ask for referrals';
  }
  return s.title;
}

/// What the owner of a Do step does, in the imperative: "get the agreement stamped at Torrent".
String stepPhrase(JobStep s, JobRow job, {String? bank}) {
  final first = firstName(job.customerName);
  final name = possessive(job.customerName);
  final discom = discomShort(job.discom);
  switch (s.recipeKey) {
    case 'site_survey':
      return 'do the site survey';
    case 'token':
      return 'take the booking amount';
    case 'scan_documents':
      return 'scan Aadhaar, PAN, the bill and the passbook';
    case 'updates_number':
      return '$first saves our updates number';
    case 'verify_documents':
      return 'verify $name documents';
    case 'portal_register':
      return 'register on PM Surya Ghar';
    case 'agreement_made':
      return 'make the agreement';
    case 'agreement_stamped':
      return 'get the agreement stamped at $discom';
    case 'agreement_sent':
      return 'upload the stamped agreement';
    case 'feasibility_report':
      return 'feasibility report with the survey photos';
    case 'agreement_approved':
      return 'approve the agreement with $name one-time code';
    case 'discom_feasibility':
      return 'wait for the $discom feasibility';
    case 'discom_fixes':
      return 'fixes from the $discom check';
    case 'name_correction':
      return 'file the name correction at $discom';
    case 'load_enhancement':
      return 'file the load enhancement at $discom';
    case 'cash_before_dispatch':
      return '50% before dispatch';
    case 'loan_sanctioned':
      return 'the ${bank ?? 'bank'} sanction';
    case 'loan_balance':
      return '$name margin money';
    case 'dispatch':
      return 'dispatch list';
    case 'serials':
      return 'scan the panel and inverter serials';
    case 'install':
      return 'install and take the after photos';
    case 'install_check':
      return 'check the installation';
    case 'install_approve':
      return 'approve the installation';
    case 'wcr_signed':
      return '$first signs the WCR';
    case 'dcr_number':
      return 'save the DCR certificate number';
    case 'portal_upload':
      return 'upload the installation on the portal';
    case 'dvvnl_file':
      return 'make the DVVNL file';
    case 'estimate_paid':
      return 'pay the $discom estimate';
    case 'net_meter':
      return 'the net meter fitted by $discom';
    case 'switch_on':
      return 'switch the plant on';
    case 'handover':
      return 'handover, $first signs';
    case 'cash_last_15':
      return 'the last 15%';
    case 'jcr_submitted':
      return 'submit the JCR';
    case 'central_subsidy':
      return 'central subsidy';
    case 'state_subsidy':
      return 'UP subsidy';
    case 'closure':
      return 'closure: money and the first bill checked';
    case 'referral_ask':
      return 'ask $first for referrals';
  }
  return phraseOf(s.title);
}

/// A step's title inside a sentence: the first letter small, unless the title starts with a name or
/// a short form (Torrent, DVVNL, JCR, PM Surya Ghar).
String phraseOf(String title) {
  final first = title.trim().split(RegExp(r'\s+')).first;
  const names = {'Torrent', 'DVVNL', 'JanSamarth', 'Jan', 'PM', 'UP', 'JCR', 'WCR', 'DCR', 'CFA', 'SBI', 'JE', 'E-token'};
  return names.contains(first) ? title.trim() : lowerFirst(title.trim());
}

/// The same phrase with a capital, for a line of its own.
String capital(String words) => words.isEmpty ? words : words[0].toUpperCase() + words.substring(1);

/// What started a Check step's wait and when: "filed 11 Oct", "claimed 9 Sep", "estimate paid 24 Oct".
String? startedWords(JobStep s, JobListItem item, DateTime now) {
  final job = item.job;
  String date(DateTime? m) => momentShort(m, now: now);
  DateTime? doneOf(String key) {
    for (final x in item.stageSteps) {
      if (x.recipeKey == key && x.doneAt != null) return x.doneAt;
    }
    return null;
  }

  switch (s.recipeKey) {
    case 'discom_feasibility':
      return 'filed ${date(job.stageSince)}';
    case 'loan_sanctioned':
      return 'applied ${date(job.stageSince)}';
    case 'net_meter':
      final paid = doneOf('estimate_paid');
      return paid == null ? 'asked ${date(job.stageSince)}' : 'estimate paid ${date(paid)}';
    case 'central_subsidy':
    case 'state_subsidy':
      final jcr = doneOf('jcr_submitted');
      return 'claimed ${date(jcr ?? job.stageSince)}';
  }
  return null;
}

/// The name of a step's owner, from the team list.
String ownerName(JobStep? s, Map<String, StaffInfo> staff) {
  if (s == null || s.ownerId == null) return '';
  return staff[s.ownerId]?.name ?? 'someone';
}

/// The Jobs list's "Waiting for": the thing and the date it started, or what is ours to do.
String waitingFor(JobListItem item, DateTime now) {
  final s = item.waiting;
  final job = item.job;
  if (job.isCancelled) return 'Cancelled';
  if (s == null) {
    return job.stage == 'service' ? 'AMC visits and complaints' : 'Every step done: moving on';
  }
  final thing = stepThing(s, job, bank: item.loanBank);
  if (stepNeedsCustomer(s)) return capital(thing);
  switch (s.kind) {
    case 'ask':
      return capital(thing);
    case 'check':
      final started = startedWords(s, item, now);
      return started == null ? capital(thing) : '${capital(thing)}, $started';
  }
  final due = stepDueAt(s, item.stageSteps, job.stageSince, item.usualDays);
  final diff = Ist.daysBetween(Ist.dayOf(now), Ist.dayOf(due));
  if (s.recipeKey == 'install' && (diff == 0 || materialOutToday(item, now))) return 'Installing today';
  if (s.recipeKey == 'handover' && diff == 1) return 'Handover tomorrow';
  return 'Us: ${stepPhrase(s, job, bank: item.loanBank)}';
}

/// The material went out today: the dispatch or the serials were done today, so the team installs today.
bool materialOutToday(JobListItem item, DateTime now) => item.stageSteps.any(
    (x) => (x.recipeKey == 'dispatch' || x.recipeKey == 'serials') && x.doneAt != null && Ist.daysBetween(Ist.dayOf(x.doneAt!), Ist.dayOf(now)) == 0);

/// The status tag of a job: its words and colour.
(String, ArkaStatus) statusTag(JobListItem item) => (item.status.words, statusOf(item.status.health));

/// The tag on a board card: the thing with its timing.
String boardTag(JobListItem item, DateTime now) {
  final s = item.waiting;
  final job = item.job;
  if (job.cancelAsked) return 'Cancel asked, Shravan decides';
  if (s == null) return item.status.words;
  final thing = capital(stepThing(s, job, bank: item.loanBank));
  final today = Ist.dayOf(now);
  final started = Ist.dayOf(job.stageSince);
  if (stepNeedsCustomer(s)) return 'Needs ${possessive(job.customerName)} one-time code';
  switch (s.kind) {
    case 'ask':
      return item.status.words.startsWith('Promised') ? item.status.words : 'Waiting for ${thing[0].toLowerCase()}${thing.substring(1)}';
    case 'check':
      final usual = item.usualDays ?? 15;
      final checkOn = s.nextCheckOn ?? started.add(Duration(days: usual));
      final over = Ist.daysBetween(checkOn, today);
      return over > 0 ? '$thing, ${dayCount(over)} over' : '$thing, day ${Ist.daysBetween(started, today)}';
  }
  final due = stepDueAt(s, item.stageSteps, job.stageSince, item.usualDays);
  final phrase = capital(stepPhrase(s, job, bank: item.loanBank));
  if (now.isAfter(due)) {
    final behind = Ist.daysBetween(Ist.dayOf(due), today);
    return behind <= 0 ? '$phrase, late since today' : (behind == 1 ? '$phrase, late since yesterday' : '$phrase, ${dayCount(behind)} late');
  }
  final diff = Ist.daysBetween(today, Ist.dayOf(due));
  if (s.recipeKey == 'install' && (diff == 0 || materialOutToday(item, now))) return 'Installing today';
  if (diff == 0) return '$phrase today';
  if (diff == 1) return '$phrase tomorrow';
  return phrase;
}

/// The line under a board card's tag: a detail and who has it.
String boardNote(JobListItem item, Map<String, StaffInfo> staff, DateTime now) {
  final s = item.waiting;
  final job = item.job;
  if (s == null) return job.stage == 'service' ? 'AMC and complaints' : 'Moving on';
  final who = ownerName(s, staff);
  switch (s.kind) {
    case 'check':
      final started = startedWords(s, item, now);
      return [if (started != null) capital(started), 'usually ${dayCount(item.usualDays ?? 15)}', if (who.isNotEmpty) who].join(' · ');
    case 'ask':
      return [stepNeedsCustomer(s) ? 'Approve the agreement' : capital(stepPhrase(s, job, bank: item.loanBank)), if (who.isNotEmpty) who].join(' · ');
  }
  final due = stepDueAt(s, item.stageSteps, job.stageSince, item.usualDays);
  final diff = Ist.daysBetween(Ist.dayOf(now), Ist.dayOf(due));
  final when = diff < 0 ? 'Was due ${dayLower(Ist.of(due), now)}' : 'Due ${dayLower(Ist.of(due), now)}';
  return [when, if (who.isNotEmpty) who].join(' · ');
}

/// "today", "tomorrow", "yesterday" in lower case, else "Mon 2 Nov": a day inside a sentence.
String dayLower(DateTime date, DateTime now) {
  final words = dayWords(date, now: now);
  return const {'Today', 'Tomorrow', 'Yesterday'}.contains(words) ? words.toLowerCase() : words;
}

/// The "Money due" column, for those who see money: what is due now, with whom and when; or, in
/// small words, what comes next. [strong] says whether to draw it bold.
({String words, bool strong}) moneyDue(JobListItem item, Map<String, StaffInfo> staff, DateTime now) {
  final job = item.job;
  if (!job.seesMoney) return (words: '', strong: false);
  final due = item.moneyDue;
  if (due != null) {
    if (due.fromBank) return (words: '${inr(due.balance)} from ${item.loanBank ?? 'the bank'}', strong: true);
    final who = due.collectorId == null ? null : staff[due.collectorId]?.name;
    final at = due.collectAt;
    final promised = item.status.words.startsWith('Promised');
    final String rest;
    if (promised) {
      rest = who ?? 'promised';
    } else if (at != null) {
      rest = who == null ? momentBrief(at, now: now) : '$who, ${momentBrief(at, now: now)}';
    } else {
      rest = 'no date yet';
    }
    return (words: '${inr(due.balance)} · $rest', strong: true);
  }
  final next = item.nextMoney;
  if (next == null) return (words: 'None now', strong: false);
  if (next.fromBank) {
    final before = item.loanStep == null || const ['pre_check', 'jan_samarth', 'branch_visit', 'sanction'].contains(item.loanStep);
    return (words: before ? 'After the sanction' : '${inr(next.balance)} from ${item.loanBank ?? 'the bank'}', strong: false);
  }
  final price = job.price;
  final percent = price == null || price <= 0 ? null : (next.amountDue / price * 100).round();
  final label = next.label.isEmpty ? next.kind.replaceAll('_', ' ') : next.label;
  final lower = label[0].toLowerCase() + label.substring(1);
  return (words: percent == null ? capital(lower) : '$percent% $lower', strong: false);
}

/// A soft gold row on the list: something on this job is due today (a step of ours, or a collection).
bool isAttention(JobListItem item, DateTime now) {
  final today = Ist.dayOf(now);
  final due = item.moneyDue;
  if (due != null && !due.fromBank && due.collectAt != null && Ist.daysBetween(Ist.dayOf(due.collectAt!), today) >= 0 && !due.paidInFull) {
    return true;
  }
  final s = item.waiting;
  if (s == null || s.kind != 'do') return false;
  final at = stepDueAt(s, item.stageSteps, item.job.stageSince, item.usualDays);
  return Ist.daysBetween(today, Ist.dayOf(at)) == 0 && !now.isAfter(at);
}

/// The one line at the top of a stage: what is next and whose it is.
/// "Pankaj: get the agreement stamped at Torrent", "Torrent: feasibility, day 9 of 15",
/// "Anil: the one-time code for the agreement".
String nowLine({
  required JobRow job,
  required JobStep? waiting,
  required Map<String, StaffInfo> staff,
  required int? usualDays,
  required DateTime now,
  String? bank,
  String? nextStage,
  String? place,
}) {
  final s = waiting;
  if (job.isCancelled) return 'Cancelled: nothing more is done on this job';
  if (s == null) {
    if (job.stage == 'service') return 'In service: AMC visits and complaints';
    return nextStage == null ? 'Every required step is done' : 'Every required step is done: moving on to $nextStage';
  }
  final first = firstName(job.customerName);
  if (stepNeedsCustomer(s)) return '$first: the one-time code for the agreement';
  switch (s.kind) {
    case 'ask':
      return switch (s.recipeKey) {
        'updates_number' => '$first: save our updates number',
        'cash_before_dispatch' => '$first: 50% before dispatch',
        'loan_balance' => '$first: the margin money',
        'referral_ask' => '$first: referrals',
        'cash_last_15' => '$first: the last 15%',
        _ => '$first: ${stepThing(s, job, bank: bank).toLowerCase()}',
      };
    case 'check':
      // a wait of its own (Build 15) counts from when it started, with its expected days
      final usual = s.waitDays ?? usualDays ?? 15;
      final day = Ist.daysBetween(Ist.dayOf(s.waitSince ?? job.stageSince), Ist.dayOf(now));
      final party = partyOf(s, job, bank: bank, place: place);
      final thing = stepThing(s, job, bank: bank);
      final short = thing.toLowerCase().startsWith(party.toLowerCase()) ? thing.substring(party.length).trim() : phraseOf(thing);
      return '$party: $short, day $day of $usual';
  }
  final who = ownerName(s, staff);
  return '${who.isEmpty ? 'Nobody yet' : who}: ${stepPhrase(s, job, bank: bank)}';
}

/// How long the open step has been waiting: since the step before it was done, or the stage started.
String waitingSince(List<JobStep> stageSteps, DateTime stageSince, DateTime now) {
  var from = stageSince;
  for (final s in stageSteps) {
    if (s.doneAt != null && s.doneAt!.isAfter(from)) from = s.doneAt!;
  }
  final days = Ist.daysBetween(Ist.dayOf(from), Ist.dayOf(now));
  if (days <= 0) return 'since today';
  if (days == 1) return 'since yesterday';
  return 'waiting ${dayCount(days)}';
}

/// The line under a done stage: when and what, from its steps.
String doneStageLine({
  required String stage,
  required JobRow job,
  required List<JobStep> steps,
  required Map<String, StaffInfo> staff,
  required StageVisit? visit,
  required DateTime now,
  String? bank,
}) {
  String nameOf(String key) {
    for (final s in steps) {
      if (s.recipeKey == key && s.doneBy != null) return staff[s.doneBy]?.name ?? 'someone';
    }
    return '';
  }

  DateTime? first;
  for (final s in steps) {
    if (s.doneAt != null && (first == null || s.doneAt!.isBefore(first))) first = s.doneAt;
  }
  final when = momentShort(visit?.enteredAt ?? first, now: now);
  final String what;
  switch (stage) {
    case 'booking':
      final v = nameOf('verify_documents');
      what = v.isEmpty ? 'booking amount and documents verified' : 'booking amount and documents, verified by $v';
    case 'registration':
      final a = nameOf('agreement_approved');
      what = a.isEmpty ? 'agreement approved on the portal' : '$a approved the agreement from ${possessive(job.customerName)} login';
    case 'discom_approval':
      final days = visit == null || visit.leftAt == null ? null : Ist.daysBetween(Ist.dayOf(visit.enteredAt), Ist.dayOf(visit.leftAt!));
      what = days == null ? '${discomShort(job.discom)} approved' : '${discomShort(job.discom)} approved in ${dayCount(days)}';
    case 'payment':
      what = job.isLoan ? '${bank ?? 'the bank'} sanctioned and checked the loan' : '50% before dispatch verified';
    case 'installation':
      final lead = nameOf('install');
      final approved = steps.where((s) => s.recipeKey == 'install_approve' && s.doneAt != null).firstOrNull;
      what = [
        if (lead.isNotEmpty) "$lead's team" else 'installed',
        if (approved != null) 'approved ${momentShort(approved.doneAt, now: now)}',
      ].join(' · ');
    case 'net_meter':
      final dvvnl = discomShort(job.discom) == 'DVVNL';
      what = job.netMeterNo != null ? 'net meter ${job.netMeterNo} fitted' : (dvvnl ? 'the signed file submitted at DVVNL' : 'net meter fitted');
    case 'solar_on':
      what = 'switched on, handover signed';
    case 'subsidy':
      what = 'central and UP subsidy credited';
    default:
      what = 'done';
  }
  return when.isEmpty ? capital(what) : '$when · $what';
}

/// The line under a stage still to come: who does it and what it takes.
String futureStageLine({
  required String stage,
  required JobRow job,
  required List<JobStep> steps,
  required Map<String, StaffInfo> staff,
  String? bank,
}) {
  String owner(String key) {
    for (final s in steps) {
      if (s.recipeKey == key && s.ownerId != null) return staff[s.ownerId]?.name ?? 'someone';
    }
    return '';
  }

  final discom = discomShort(job.discom);
  switch (stage) {
    case 'registration':
      final a = owner('portal_register');
      return '${a.isEmpty ? 'Registration' : '$a registers'} on PM Surya Ghar; the agreement is approved last';
    case 'discom_approval':
      return '$discom checks the site, normally within 15 days';
    case 'payment':
      return job.isLoan ? '${bank ?? 'The bank'} sanctions and checks the loan' : '50% before dispatch, verified against the bank';
    case 'installation':
      final lead = owner('install');
      final check = owner('install_check');
      return [
        if (lead.isNotEmpty) "$lead's team installs" else 'Installation',
        if (check.isNotEmpty) '$check checks',
        'then the approval',
      ].join(' · ');
    case 'net_meter':
      return discom == 'DVVNL'
          ? 'DCR number, the portal upload, then the DVVNL file: made, signed by the JE and submitted'
          : 'DCR number, the portal upload, the $discom survey, the estimate, then $discom fits the meter';
    case 'solar_on':
      final on = owner('switch_on');
      final hand = owner('handover');
      return [
        if (on.isNotEmpty) '$on switches the plant on' else 'The plant is switched on',
        'the JCR, the last 15%',
        if (hand.isNotEmpty) 'then the handover by $hand' else 'then the handover',
      ].join(', ');
    case 'subsidy':
      return job.isLoan ? 'Central then UP subsidy · to the loan account' : 'Central subsidy, then the UP subsidy';
    case 'service':
      return job.isCommercial ? 'AMC twice a month for 5 years' : 'AMC every 2 months for 5 years';
  }
  final owners = <String>{for (final s in steps) if (s.ownerId != null) staff[s.ownerId]?.name ?? 'someone'};
  return owners.isEmpty ? 'Comes later' : 'With ${owners.join(', ')}';
}

/// The line under a step on a stage: who did it and when, or who does it and what it needs.
String stepLine({
  required JobStep s,
  required Map<String, StaffInfo> staff,
  required DateTime now,
  required bool current,
  String? extra,
}) {
  String name(String? id) => id == null ? '' : staff[id]?.name ?? 'someone';
  if (s.isDone) {
    final kept = valuePhotos(s.values, skip: checklistKeys(s.proof));
    final photos = kept.length + (s.proofPath != null && !kept.contains(s.proofPath) ? 1 : 0);
    final summary = proofSummary(s.proof, s.values, now: now);
    return [
      momentShort(s.doneAt, now: now),
      if (s.doneBy != null) name(s.doneBy),
      if (summary.isNotEmpty) summary else if (s.value != null) s.value!,
      if (photos == 1) 'photo saved' else if (photos > 1) '$photos photos',
      if (extra != null) extra,
    ].join(' · ');
  }
  if (s.isSkipped) return ['Not applicable', if (s.doneBy != null) name(s.doneBy), if (s.note != null) s.note!].join(' · ');
  switch (s.recipeKey) {
    case 'token':
      return 'Done at Won, with the receipt photo';
    case 'cash_before_dispatch':
    case 'loan_balance':
    case 'cash_last_15':
      return ['Clears by itself when the money is in', if (s.ownerId != null) name(s.ownerId)].join(' · ');
    case 'scan_documents':
      return 'Done by itself when every required document is in';
    case 'verify_documents':
      return 'Done by itself when every required document is verified';
  }
  final who = name(s.ownerId);
  switch (s.kind) {
    case 'check':
      return [
        'Check',
        if (who.isNotEmpty) who,
        if (current && s.nextCheckOn != null) 'next check ${dayWords(s.nextCheckOn, now: now)}',
        if (extra != null) extra,
      ].join(' · ');
    case 'ask':
      return [if (s.optional) 'Optional', 'Ask', if (who.isNotEmpty) who, if (extra != null) extra].join(' · ');
  }
  return [if (s.optional) 'Optional', 'Do', if (who.isNotEmpty) who, if (extra != null) extra].join(' · ');
}

/// What a step needs and how it goes (SCHEMA.md "Job steps: keys and what they need", Module 2).
class StepGuide {
  const StepGuide({this.what, this.actionTitle, this.actionLine, this.doneWords = 'Done', this.note, this.valueLabel, this.proofLabel, this.proofRequired = false});

  /// What the step is, in a line or two, on the stage page.
  final String? what;

  /// The action card's title ("Call Anil for the code") and line.
  final String? actionTitle;
  final String? actionLine;

  /// The words on the Done button.
  final String doneWords;

  /// A note under the action (the portal lock).
  final String? note;

  /// The value the database needs, and the photo.
  final String? valueLabel;
  final String? proofLabel;
  final bool proofRequired;

  bool get needsValue => valueLabel != null;
}

StepGuide stepGuide(JobStep s, JobRow job, {String? bank, String? sales}) {
  final first = firstName(job.customerName);
  final name = possessive(job.customerName);
  final discom = discomShort(job.discom);
  switch (s.recipeKey) {
    case 'site_survey':
      return const StepGuide(what: 'The booking amount came on an estimate, so the survey comes first: the roof, the meter, the shade and the board spot.', doneWords: 'Done, survey saved');
    case 'token':
      return const StepGuide(what: 'The booking amount, taken at Won with its receipt photo. It is the first receipt on the Money page.');
    case 'scan_documents':
      return const StepGuide(what: 'Aadhaar, PAN, the bill and the passbook as portal-ready PDFs. Done by itself when every required document is in.');
    case 'updates_number':
      return StepGuide(what: 'Ask $first to save our updates number, so the stage messages reach the phone.', doneWords: 'Done, $first saved it');
    case 'verify_documents':
      return const StepGuide(what: 'Each scan checked against the original, with the bank\'s stamp on the passbook where it is needed. Done by itself when every document is verified.');
    case 'portal_register':
      return StepGuide(
        what: 'On PM Surya Ghar with $name details. The application number starts the portal age clock.',
        doneWords: 'Done, with the application number',
        valueLabel: 'Application number',
      );
    case 'agreement_made':
      return const StepGuide(what: 'The vendor and customer agreement, with the kit and the price from the quote.');
    case 'agreement_stamped':
      return StepGuide(what: 'Take the agreement to $discom and get it stamped.', doneWords: 'Done, stamped at $discom');
    case 'agreement_sent':
      return const StepGuide(what: 'Upload the stamped agreement on the portal.', doneWords: 'Done, uploaded');
    case 'feasibility_report':
      return StepGuide(
        what: 'With the survey photos${sales == null ? '' : " from $sales's survey"}, and the bank quotation on a loan job.',
        doneWords: 'Done, with the report',
      );
    case 'agreement_approved':
      return StepGuide(
        what: 'We do this for the customer. The portal sends a one-time code to $name phone; call $first for it, then tap Approve.',
        actionTitle: 'Call $first for the code',
        actionLine: 'Takes 2 minutes. If the agreement is edited later, approve it again the same way.',
        doneWords: 'Done, with a portal screenshot',
        note: 'Until it is approved, the portal keeps "Upload Installation" locked. Any edit after approval cancels it, so approve last.',
        proofLabel: 'Portal screenshot',
      );
    case 'discom_feasibility':
      return StepGuide(
        what: '$discom checks the site, normally within 15 days. Look again on the check date.',
        doneWords: 'Approved: save the approval date',
        note: 'If $discom asks for a name change or a load enhancement, the fix step takes it.',
      );
    case 'discom_fixes':
      return StepGuide(what: 'A name change, a load enhancement, or whatever $discom asked for.');
    case 'name_correction':
      return StepGuide(
        what: 'The bill is not in the applicant\'s name. File the name correction at $discom with the fee, then add the new bill with the corrected name.',
        doneWords: 'Done, the name is corrected',
      );
    case 'load_enhancement':
      return StepGuide(
        what: 'The sanctioned load is below the planned ${kw(job.systemKw)}. Apply for the load enhancement at $discom with the fee, then add the new sanctioned load and the new bill.',
        doneWords: 'Done, the load is enhanced',
      );
    case 'cash_before_dispatch':
      return StepGuide(what: '$first pays 50% before the material goes out. It clears by itself once the money is in: record each payment as a receipt on the Money page.');
    case 'loan_sanctioned':
      return StepGuide(what: '${bank ?? 'The bank'} sanctions the loan and checks it. Installation can start after that; it does not wait for the money.', doneWords: 'Done, the loan is sanctioned');
    case 'loan_balance':
      return StepGuide(what: '$name margin money (the share above the loan), before dispatch. It clears by itself once it is received on the Money page.');
    case 'dispatch':
      return const StepGuide(what: 'Tick the dispatch list on the job, with a photo of the loaded vehicle.', doneWords: 'Open the dispatch list', proofLabel: 'Photo of the loaded vehicle');
    case 'serials':
      return const StepGuide(what: 'Scan each panel and the inverter. Every serial is checked once and reused everywhere.', doneWords: 'Scan serials');
    case 'install':
      return const StepGuide(
        what: 'Structure, modules, inverter, earthing and stickers, with the after photos: every module must show in the array photo.',
        doneWords: 'Done, with the installed kW',
        valueLabel: 'Installed kW',
        proofLabel: 'After photos',
      );
    case 'install_check':
      return const StepGuide(what: 'The site against the QC list and the after photos: a thumbs up, or the problems go back to the team as snags.', doneWords: 'Checked, all good');
    case 'install_approve':
      return const StepGuide(what: 'The final approval before the inspection is asked for.', doneWords: 'Approved');
    case 'wcr_signed':
      return StepGuide(what: '$first signs the WCR and the satisfaction letter; the app fills them in for the bank.', doneWords: 'Done, signed', proofLabel: 'Photo of the signed WCR');
    case 'dcr_number':
      return const StepGuide(
        what: 'The 16-digit certificate number from the NISE DCR portal. PM Surya Ghar pulls the serials and the capacity from it.',
        doneWords: 'Done, with the number',
        valueLabel: 'DCR certificate number',
      );
    case 'portal_upload':
      return const StepGuide(what: 'Upload the installation on PM Surya Ghar. It opens once the customer has approved the agreement.', doneWords: 'Done, uploaded');
    case 'dvvnl_file':
      return const StepGuide(what: 'Every document on the checklist collected or made, printed and ticked present; done when the file is handed over for the JE.', doneWords: 'Done, the file is handed over');
    case 'estimate_paid':
      return StepGuide(what: 'Pay the $discom estimate at the office and keep the receipt: its photo, the estimate number, the amount and the day it was paid.', doneWords: 'Done, paid', proofLabel: 'Receipt photo');
    case 'net_meter':
      return StepGuide(
        what: '$discom fits the net meter or smart meter, about 4 to 5 days after the estimate is paid.',
        doneWords: 'Fitted: save the meter number',
        valueLabel: 'Net meter number',
        proofLabel: 'Photo of the meter with its number',
        proofRequired: true,
      );
    case 'switch_on':
      return StepGuide(what: discom == 'DVVNL' ? 'Switch the plant on, once the signed file is submitted at DVVNL.' : 'Switch the plant on, once $discom has fitted the meter.', doneWords: 'Switched on');
    case 'handover':
      return StepGuide(what: 'The warranty cards and the remaining papers to $first, who signs the handover sheet. It comes after the last 15% is received.', doneWords: 'Done, signed', proofLabel: 'Photo of the signed handover sheet', proofRequired: true);
    case 'cash_last_15':
      return const StepGuide(what: 'The last 15%, if still due, at handover. It clears by itself once the money is in.');
    case 'jcr_submitted':
      return StepGuide(what: 'Submit the JCR to $discom. The subsidy redeem on the portal starts from it.', doneWords: 'Done, submitted');
    case 'central_subsidy':
      return const StepGuide(what: 'The central subsidy (CFA), normally 15 to 20 days after the redeem on the portal.', doneWords: 'Credited today');
    case 'state_subsidy':
      return const StepGuide(what: 'The UP subsidy, checked about 75 days after the central subsidy is credited.', doneWords: 'Credited today');
    case 'closure':
      return const StepGuide(what: 'Money and the first bill checked: export units visible and the bill down.', doneWords: 'Closed');
    case 'referral_ask':
      return StepGuide(
        what: 'Ask $first for neighbours or relatives who may want solar. WhatsApp opens with the message from Settings filled in; nothing is sent until you tap Send there.',
        doneWords: 'Done, $first was asked',
      );
  }
  return const StepGuide();
}

/// The proof the DISCOM or the bank will want later, when the owner closes a stage from the top:
/// the steps left whose value or photo the database needs.
bool stepNeedsProof(JobStep s) => const {'portal_register', 'dcr_number', 'install', 'net_meter', 'handover'}.contains(s.recipeKey);

// ------------------------------------------------------------------ step proof, as people read it

/// A proof value in words: ₹2,500, 3.24 kW, 24 Oct 2026, Yes, the words typed; photos as a count.
String proofValueWords(ProofField f, Object? v, {DateTime? now}) {
  if (v == null) return '';
  switch (f.type) {
    case 'photo':
      final n = photoCountOf(v);
      return n == 0 ? '' : (n == 1 ? '1 photo' : '$n photos');
    case 'number':
      final x = v is num ? v : double.tryParse('$v'.replaceAll(',', ''));
      if (x == null) return '$v';
      if (f.unit == '₹') return inr(x);
      return f.unit == null || f.unit!.isEmpty ? plainNumber(x) : '${plainNumber(x)} ${f.unit}';
    case 'date':
      final d = readDate(v);
      return d == null ? '$v' : fullDate(d);
    case 'yesno':
      return v == true ? 'Yes' : (v == false ? 'No' : '');
    case 'checklist':
      final ticked = checkedKeys(v).toSet();
      final n = f.items.where((i) => ticked.contains(i.key)).length;
      if (f.items.isEmpty) return ticked.isEmpty ? '' : '${ticked.length} ticked';
      return n == f.items.length ? 'All ${f.items.length} ticked' : '$n of ${f.items.length} ticked';
  }
  return '$v'.trim();
}

/// A step's values as label and words, in the proof's order, then any value the proof no longer lists.
/// Photos are left out: they show as pictures.
List<({String label, String words})> proofLines(List<ProofField> proof, Map<String, dynamic> values, {DateTime? now}) {
  final out = <({String label, String words})>[];
  final known = <String>{extraPhotosKey};
  for (final f in proof) {
    known.add(f.key);
    if (f.isPhoto) continue;
    final words = proofValueWords(f, values[f.key], now: now);
    if (words.isNotEmpty) out.add((label: f.label, words: words));
  }
  for (final e in values.entries) {
    final v = e.value;
    if (known.contains(e.key) || v == null || v is Map || v is List) continue;
    final words = v is bool ? (v ? 'Yes' : 'No') : '$v'.trim();
    if (words.isNotEmpty) out.add((label: wordFor(const {}, e.key), words: words));
  }
  return out;
}

/// Every photo in a step's values: its proof photos and the extra ones. [skip] leaves out the fields
/// that hold something else as a list (a checklist's ticked keys).
List<String> valuePhotos(Map<String, dynamic> values, {Set<String> skip = const {}}) => [
      for (final e in values.entries)
        if (!skip.contains(e.key)) ...photoPathsOf(e.value),
    ];

/// A step's values on one line: "4471 · ₹2,500 · 24 Oct 2026".
String proofSummary(List<ProofField> proof, Map<String, dynamic> values, {DateTime? now}) => [for (final l in proofLines(proof, values, now: now)) l.words].join(' · ');
