import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/clock.dart';
import '../../core/contact.dart';
import '../../core/theme/tokens.dart';
import '../../core/ui/arka_ui.dart' show ArkaButton, ArkaButtonKind, ArkaCaption, ArkaCell, ArkaChevron, ArkaFrame, ArkaGap, ArkaGroup, ArkaIcons, ArkaTile, ArkaTileColor, ArkaTextArea;
import '../calls/call_tracker.dart';
import '../calls/phone_calls.dart' show phoneHasCalls;
import '../quotes/quote_screen.dart' show QuoteScreen;
import 'assign_page.dart';
import 'book_visit_page.dart';
import 'close_lead.dart';
import 'help_ask_page.dart';
import 'lead_after_visit.dart' show confirmTalkedToday, openGiveUp;
import 'lead_close_sheet.dart';
import 'lead_icons.dart';
import 'lead_location_ui.dart' show askLocationAtBooking;
import 'lead_log_sheet.dart';
import 'lead_meeting_end.dart';
import 'lead_next_sheet.dart';
import 'lead_outcome_sheet.dart';
import 'lead_rules.dart';
import 'lead_sheets.dart';
import 'lead_whatsapp.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'quote_task_sheet.dart';
import 'site_check_page.dart';
import 'survey_page.dart';
import 'won_moment.dart';

/// After any action on a lead, the lead page and the lists read again (the live feed does it too, a
/// moment later, on every other phone and PC).
void refreshAfterAction(ProviderContainer container, String leadId) {
  container.invalidate(leadPageProvider(leadId));
  container.invalidate(leadListProvider);
}

/// A sheet from the bottom, as tall as it needs, on the grey ground of the forms (the sheets that draw no
/// grab handle of their own: the quote task, Nurture, Lost).
Future<T?> openSheet<T>(BuildContext context, Widget sheet) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: ArkaColors.bg,
      builder: (_) => sheet,
    );

Future<T?> openPage<T>(BuildContext context, Widget page) => Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

// ====================================================================== calls, the outcome and the Log

/// What Call and WhatsApp say on a lead without a number.
const String noNumberWords = 'This lead has no number yet. Add it in Details.';

/// What Visit says on a closed lead.
String closedVisitWords(LeadRow lead) =>
    lead.status == 'won' ? 'Won: the visits are on the job now.' : 'Open the lead again first (More, Open it again).';

/// Calls the customer from the phone (CallTracker.dial: back in Arka the outcome sheet opens with the call
/// from the call log). On a PC, or a phone that cannot call, the number shows with Copy.
Future<void> callLead(BuildContext context, LeadPage page, {LeadTask? task, String? phone}) async {
  final number = phone ?? page.lead.mainPhone;
  if (number == null) {
    leadToast(context, noNumberWords);
    return;
  }
  // Build 20 (section 25): someone else spoke to the customer today; say so first, with Call anyway
  if (!await confirmTalkedToday(context, page) || !context.mounted) return;
  final tracker = ProviderScope.containerOf(context, listen: false).read(callTrackerProvider);
  final callTask = task ?? (page.nextTask?.isCall == true ? page.nextTask : null);
  final ok = await tracker.dial(phone: number, leadId: page.lead.id, taskId: callTask?.id);
  if (ok || !context.mounted) return;
  // Build 16 (G1): on the tablet or the PC, her own phone dials when she has one with Arka
  if (!phoneHasCalls) {
    try {
      final rings = await ProviderScope.containerOf(context, listen: false).read(leadsRepositoryProvider).dialOnPhone(page.lead.id, number);
      if (rings) {
        if (context.mounted) leadToast(context, 'Your phone is calling ${page.lead.firstName}. Log the call there or here when it ends.');
        return;
      }
    } catch (_) {
      // show the number, as before
    }
  }
  if (context.mounted) await showNumberToDial(context, phone: number, name: page.lead.name);
}

/// The outcome sheet for a call. After a call (from the call log) it cannot be swiped away: it closes
/// only with its outcome. Then the Do now WhatsApp messages go.
Future<void> openOutcome(BuildContext context, LeadPage page, OutcomeCall call, {LeadTask? task}) async {
  final saved = await showLeadSheet<OutcomeSaved>(
    context,
    dismissible: !call.afterCall,
    builder: (_) => LeadOutcomeSheet(page: page, call: call, task: task),
  );
  if (saved == null || !context.mounted) return;
  leadToast(context, saved.words);
  if (saved.doNow.isNotEmpty) await sendOnWhatsApp(context, page, saved.doNow);
  // booked on this call: the Won moment
  final won = saved.won;
  if (won != null && context.mounted) await showWonMoment(context, page.lead, won);
}

/// A call logged by hand (not verified): the outcome sheet without the call log.
Future<void> openCallOutcome(BuildContext context, LeadPage page, {LeadTask? task}) =>
    openOutcome(context, page, const OutcomeCall.byHand(), task: task);

/// The Log sheet: the type first. A call or a WhatsApp call goes on to the outcome sheet.
Future<void> openLog(BuildContext context, LeadPage page, {String? kind, List<String> sent = const []}) async {
  final end = await showLeadSheet<LogEnd>(context, builder: (_) => LeadLogSheet(page: page, kind: kind, sent: sent));
  if (end == null || !context.mounted) return;
  switch (end) {
    case LogCall(:final kind):
      await openOutcome(context, page, OutcomeCall.byHand(kind: kind));
    case LogSaved(:final words):
      leadToast(context, words);
  }
}

/// A note is a Log of type Note (one Log button: the type first).
Future<void> openNote(BuildContext context, LeadPage page) => openLog(context, page, kind: 'note');

/// WhatsApp: a saved message filled in, or the chat alone; a `whatsapp` line says what was sent.
Future<void> whatsappLead(BuildContext context, LeadPage page) async {
  final picked = await pickWhatsApp(context, page);
  if (picked == null || !context.mounted) return;
  final messages = [if (picked.message != null) picked.message!];
  final logged = await sendOnWhatsApp(context, page, messages);
  if (!logged && context.mounted) {
    leadToast(context, 'Sent. This lead has no next action: log the chat with one.');
    await openLog(context, page, kind: 'whatsapp', sent: [for (final m in messages) m.sent]);
  }
}

// ====================================================================== the next action

/// Change on the next action card: the Next action sheet, then task_move (the same follow-up at another
/// time), lead_log with a new next action (another type, Nurture), or the visit booked first.
Future<void> changeNextAction(BuildContext context, LeadPage page) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final now = container.read(clockProvider)();
  final current = page.nextTask;
  if (current != null && current.isVisitTask) {
    final booking = firstOr(page.visits, (v) => v.id == current.refId);
    await openBookVisit(context, page, booking: booking);
    return;
  }
  NextProposal? proposal;
  if (current == null) {
    try {
      proposal = await container.read(leadProposalProvider((lead: page.lead.id, result: null, task: null, said: null)).future);
    } catch (_) {
      proposal = null;
    }
  }
  if (!context.mounted) return;
  final label = current == null ? proposal?.label : cadenceLabel(current.cadence, current.cadenceStep, current.cadenceOf);
  final initial = current != null ? NextChoice.fromTask(current) : (proposal == null ? null : NextChoice.fromProposal(proposal));
  final nowLine = initial == null
      ? 'Nothing planned yet'
      : '${current != null ? 'Now' : 'Proposed'}: ${nextLine(type: initial.type, at: initial.at, until: initial.until, label: label?.toLowerCase(), now: now)}';
  final choice = await openNextActionSheet(context, page: page, initial: initial, current: current, proposal: current == null ? proposal : null, nowLine: nowLine);
  if (choice == null || !context.mounted) return;
  final plan = changePlan(current, choice, now: now, proposal: proposal);
  try {
    final repo = container.read(leadsRepositoryProvider);
    switch (plan) {
      case MovePlan(:final task, :final at, :final reason, :final owner, :final kind):
        await repo.moveTask(task, at, reason, owner: owner, kind: kind);
      case LogPlan(:final next, :final note, :final task):
        await repo.log(page.lead.id, kind: 'note', note: note, next: next, task: task);
      case VisitPlan(:final note, :final task):
        final booked = await openPage<bool>(context, BookVisitPage(page: page));
        if (booked != true) return;
        if (task != null) await repo.log(page.lead.id, kind: 'note', note: note, task: task);
      case WonPlan():
        if (context.mounted) await openWon(context, page);
        return;
    }
    refreshAfterAction(container, page.lead.id);
    if (context.mounted) leadToast(context, 'Next action saved.');
  } catch (e) {
    if (context.mounted) leadToast(context, LeadsRepository.explain(e));
  }
}

/// Asks first, then marks the main worry answered (from its row on Details or on the Windows checklist).
Future<void> confirmWorryAnswered(BuildContext context, LeadPage page) async {
  final worry = (page.lead.worry ?? '').trim();
  if (worry.isEmpty) return;
  final yes = await showLeadSheet<bool>(
    context,
    builder: (sheet) => LeadSheetBody(children: [
      LeadSheetTitle(title: "${page.lead.firstName}'s worry answered?", line: worry),
      Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 0), child: ArkaButton('Yes, answered', block: true, onPressed: () => Navigator.pop(sheet, true))),
      Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), child: ArkaButton('Not yet', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(sheet, false))),
    ]),
  );
  if (yes == true && context.mounted) await markWorryAnswered(context, page);
}

/// The main worry answered: a note tagged so, which ticks the win checklist.
Future<void> markWorryAnswered(BuildContext context, LeadPage page) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final worry = (page.lead.worry ?? '').trim();
  try {
    await container.read(leadsRepositoryProvider).log(page.lead.id, kind: 'note', note: worry.isEmpty ? 'Main worry answered' : 'Answered: $worry', tags: const ['worry_answered']);
    refreshAfterAction(container, page.lead.id);
    if (context.mounted) leadToast(context, 'Marked answered.');
  } catch (e) {
    if (context.mounted) leadToast(context, LeadsRepository.explain(e));
  }
}

// ====================================================================== watching, reopening

/// Remind: a reminder to whoever owns the next action (watch mode), with an optional note.
Future<void> remindLead(BuildContext context, LeadPage page, {required String owner}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final note = TextEditingController();
  final send = await showLeadSheet<bool>(
    context,
    builder: (sheet) => LeadSheetBody(children: [
      LeadSheetTitle(title: 'Remind $owner', line: 'A reminder on $owner\'s My Day about ${page.lead.name}. Once an hour at most.'),
      const ArkaGap(14),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ArkaTextArea(hint: 'A few words, if you like', controller: note, lines: 2)),
      Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 0), child: ArkaButton('Send the reminder', block: true, onPressed: () => Navigator.pop(sheet, true))),
    ]),
  );
  if (send != true) return;
  try {
    await container.read(leadsRepositoryProvider).remind(page.lead.id, note: note.text.trim().isEmpty ? null : note.text.trim());
    refreshAfterAction(container, page.lead.id);
    if (context.mounted) leadToast(context, 'Reminder sent to $owner.');
  } catch (e) {
    if (context.mounted) leadToast(context, LeadsRepository.explain(e));
  }
}

/// Opens a Lost, Disqualified or Nurture lead again, back with the telecaller, with the reason.
Future<void> reopenLead(BuildContext context, LeadPage page) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final reason = await askReason(context, title: 'Open ${page.lead.name} again?', hint: 'Why: she called again, wants it now', action: 'Open it again');
  if (reason == null) return;
  try {
    await container.read(leadsRepositoryProvider).reopen(page.lead.id, reason);
    refreshAfterAction(container, page.lead.id);
    if (context.mounted) leadToast(context, 'Opened again, with a first call.');
  } catch (e) {
    if (context.mounted) leadToast(context, LeadsRepository.explain(e));
  }
}

// ====================================================================== the other actions

Future<void> openAssign(BuildContext context, LeadPage page) => openPage<bool>(context, AssignPage(page: page));

Future<void> openHelpAsk(BuildContext context, LeadPage page) => openPage<bool>(context, HelpAskPage(page: page));

/// Book a visit, or move the open one. Before booking only the electricity bill is asked (note 36): a new
/// booking offers the bill ask on WhatsApp when the bill is not in yet; Aadhaar, PAN and the passbook wait
/// for the booking, or come when the customer offers them (Details, Documents).
Future<void> openBookVisit(BuildContext context, LeadPage page, {VisitBooking? booking, bool byCustomer = true}) async {
  final booked = await openPage<bool>(context, BookVisitPage(page: page, booking: booking, byCustomer: byCustomer));
  if (booked != true || booking != null || !context.mounted) return;
  final lead = page.lead;
  if (lead.billPhotoPath != null) {
    if (lead.lat == null) await askLocationAtBooking(context, lead);
    return;
  }
  final settings = ProviderScope.containerOf(context, listen: false).read(crmSettingsProvider).valueOrNull ?? const CrmSettings();
  final message = leadMessages['bill_ask']!;
  if (!settings.whatsapp.containsKey(message.key) || lead.mainPhone == null) return;
  final send = await showLeadSheet<bool>(
    context,
    builder: (sheet) => LeadSheetBody(children: [
      LeadSheetTitle(title: 'Ask for the bill on WhatsApp?', line: 'The bill decides eligibility: the name on it and the sanctioned load. Nothing else is asked before booking.'),
      const ArkaGap(14),
      const ArkaGroup(children: [
        ArkaCell(
          leading: ArkaTile(icon: ArkaIcons.whatsapp, color: ArkaTileColor.teal),
          title: 'The bill ask',
          subtitle: 'A photo of the latest electricity bill',
        ),
      ]),
      Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 0), child: ArkaButton('Send on WhatsApp', icon: ArkaIcons.whatsapp, block: true, onPressed: () => Navigator.pop(sheet, true))),
      Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), child: ArkaButton('Not now', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(sheet, false))),
    ]),
  );
  if (send == true && context.mounted) await sendOnWhatsApp(context, page, [message]);
  if (lead.lat == null && context.mounted) await askLocationAtBooking(context, lead);
}

Future<void> openSiteCheck(BuildContext context, LeadPage page) => openPage<bool>(context, SiteCheckPage(page: page));

/// A requirement line (Build 17, request R54): the requirement is the top half of the quote, so a line opens the
/// quote screen for that option, a new option when [line] is null. Its price and terms wait under it, and Finish
/// later hands it on to himself or to the office with a due time.
Future<void> openRequirement(BuildContext context, LeadPage page, {RequirementLine? line, String how = 'office'}) async {
  if (ArkaFrame.isWide(context)) {
    await GoRouter.of(context).push('/leads/${page.lead.id}/quotes?how=$how${line == null ? '&new=1' : '&line=${line.id}'}');
    return;
  }
  final words = await openPage<String>(context, QuoteScreen(leadId: page.lead.id, lineId: line?.id, start: line == null ? 'kit' : null, how: how));
  if (words != null && context.mounted) leadToast(context, words);
}

Future<void> openQuoteTask(BuildContext context, LeadPage page) => openSheet<bool>(context, QuoteTaskSheet(page: page));

/// Make the quote (Build 17): the customer's quote file, or straight into the option to finish when there is one.
/// [revise] is the sent quote to change: its option opens, and what goes out next is its next revision.
Future<void> openMakeQuote(BuildContext context, LeadPage page, {LeadTask? task, QuoteRow? revise}) async {
  final lines = [for (final l in page.lines) if (l.active) l];
  final open = revise?.lineId ?? (lines.length == 1 ? lines.first.id : null);
  if (ArkaFrame.isWide(context) || (lines.length > 1 && revise == null)) {
    await GoRouter.of(context).push('/leads/${page.lead.id}/quotes${open == null ? (lines.isEmpty ? '?new=1' : '') : '?line=$open'}');
    return;
  }
  final words = await openPage<String>(context, QuoteScreen(leadId: page.lead.id, lineId: open, start: open == null ? 'kit' : null));
  if (words != null && context.mounted) leadToast(context, words);
}

/// The customer's quote file (Build 17): every option with its number and state.
Future<void> openQuotes(BuildContext context, String leadId) => GoRouter.of(context).push('/leads/$leadId/quotes');

/// Build 16 (F2): End the meeting, then what it says comes next: the close with a reason, the quote made
/// now, the technical survey, the booking. Opened from the visit card and from the visit bar.
Future<void> openMeetingEnd(BuildContext context, String leadId, String bookingId) async {
  final next = await openPage<MeetingNext>(context, MeetingEndPage(leadId: leadId, bookingId: bookingId));
  if (next == null || !context.mounted) return;
  final container = ProviderScope.containerOf(context, listen: false);
  final page = await container.read(leadPageProvider(leadId).future);
  if (page == null || !context.mounted) return;
  if (next.close) {
    await openLost(context, page);
    return;
  }
  leadToast(context, next.words);
  if (next.quote == 'now') {
    await openMakeQuote(context, page, task: firstOr(page.tasks, (t) => t.kind == 'quote'));
    if (!context.mounted) return;
  }
  if (next.survey) {
    await openSiteCheck(context, page);
    if (!context.mounted) return;
  }
  if (next.booked) await openWon(context, page);
}

/// Record the survey of a visit: the photos in six groups and how it went (survey_record).
Future<void> openSurvey(BuildContext context, LeadPage page, VisitBooking visit) async {
  final words = await openPage<String>(context, SurveyPage(page: page, visit: visit));
  if (words != null && context.mounted) leadToast(context, words);
}

/// Build 16 (D3): whether the database has the reasons to close a lead (Settings, crm.close_reasons).
bool _closeWithReasons(BuildContext context) =>
    ProviderScope.containerOf(context, listen: false).read(crmSettingsProvider).valueOrNull?.hasCloseReasons ?? false;

/// Nurture until a date: from Build 16 the close sheet on Timing (the reason picks how it closes); before
/// it, lead_mark_later.
Future<void> openLater(BuildContext context, LeadPage page) => _closeWithReasons(context)
    ? showLeadSheet<bool>(context, builder: (_) => CloseLeadSheet(page: page, group: 'timing'))
    : openSheet<bool>(context, LaterSheet(page: page));

/// Lost, or Disqualified: from Build 16 Close the lead with a reason (lead_close); before it, lead_mark_lost.
Future<void> openLost(BuildContext context, LeadPage page) => _closeWithReasons(context)
    ? showLeadSheet<bool>(context, builder: (_) => CloseLeadSheet(page: page))
    : openSheet<bool>(context, LostSheet(page: page));

/// Won: the booking amount received, the job is made; then the job can be opened.
Future<void> openWon(BuildContext context, LeadPage page) async {
  final made = await openPage<WonMade>(context, WonPage(page: page));
  if (made == null || !context.mounted) return;
  await showWonMoment(context, page.lead, made);
}

/// The Won moment (its board, solution section 14), then the job or the Leads list.
Future<void> showWonMoment(BuildContext context, LeadRow lead, WonMade made) async {
  final open = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => WonMomentPage(lead: lead, made: made)));
  if (!context.mounted) return;
  if (open == true) {
    context.go('/jobs/${made.job.id}');
  } else if (open == false) {
    context.go('/leads');
  }
}

/// The page's More menu: the actions that are not on the page itself.
Future<void> openLeadMenu(BuildContext context, LeadPage page, {required LeadRights rights, required bool works, String? meId}) async {
  final lead = page.lead;
  final phone = lead.mainPhone;
  final items = <(IconData, ArkaTileColor, String, String, Future<void> Function())>[
    if (works && (lead.isOpen || lead.isNurture)) ...[
      (ArkaIcons.rupee, ArkaTileColor.yellow, 'Booking amount received', 'Make the job: the price, how they pay, the receipt photo', () => openWon(context, page)),
      (ArkaIcons.clock, ArkaTileColor.softGray, lead.isNurture ? 'Change the Nurture date' : 'Nurture until a date', 'No calls until then; one call on the date', () => openLater(context, page)),
      (ArkaIcons.close, ArkaTileColor.softRed, 'Lost or Disqualified', 'With the reason', () => openLost(context, page)),
      // Build 20 (section 25): Give up the lead in place of Hand back; a single call is a cover call (Can't today)
      if (meId != null && (lead.ownerId == meId || page.tasks.any((t) => t.ownerId == meId && (t.canCover || t.kind == 'meeting'))))
        (ArkaIcons.close, ArkaTileColor.softGray, 'Give up the lead', 'It goes to the office, with the reason', () => openGiveUp(context, page)),
      (ArkaIcons.build, ArkaTileColor.softOrange, 'Ask for a technical check', "When the roof needs an installer's eye", () => openSiteCheck(context, page)),
      (ArkaIcons.list, ArkaTileColor.soft, 'Add a requirement line', 'What the customer wants, one quote per line', () => openRequirement(context, page)),
      (ArkaIcons.quotes, ArkaTileColor.indigo, 'Make the quote', 'The requirement, the quote with its file, then send', () {
        final task = firstOr(page.tasks, (t) => t.kind == 'quote');
        return openMakeQuote(context, page, task: task, revise: task?.isRevise == true ? currentQuote(page) : null);
      }),
      (ArkaIcons.quotes, ArkaTileColor.softBlue, 'Make a quote task', 'For you, a person or the office queue', () => openQuoteTask(context, page)),
    ],
    if (rights.canAssign && lead.status != 'won')
      (ArkaIcons.addPerson, ArkaTileColor.orange, lead.ownerId == null ? 'Give to an executive' : 'Give to someone else', 'With the first task', () => openAssign(context, page)),
    if (rights.canReopen && (lead.status == 'lost' || lead.status == 'not_a_fit' || lead.isNurture))
      (LeadIcons.history, ArkaTileColor.softGreen, 'Open it again', 'Back with the telecaller, with a first call', () => reopenLead(context, page)),
    if (phone != null)
      (LeadIcons.copy, ArkaTileColor.softGray, 'Copy the number', spacedPhone(phone), () async {
        await showNumberToDial(context, phone: phone, name: lead.name);
      }),
  ];
  final picked = await showLeadSheet<int>(
    context,
    builder: (sheet) => LeadSheetBody(children: [
      LeadSheetTitle(title: lead.name),
      const ArkaGap(14),
      ArkaGroup(children: [
        for (var i = 0; i < items.length; i++)
          ArkaCell(
            leading: ArkaTile(icon: items[i].$1, color: items[i].$2),
            title: items[i].$3,
            subtitle: items[i].$4,
            trailing: const ArkaChevron(),
            onTap: () => Navigator.pop(sheet, i),
          ),
      ]),
      if (items.isEmpty) const ArkaCaption('Nothing more to do here.'),
    ]),
  );
  if (picked != null && context.mounted) await items[picked].$5();
}

// ====================================================================== small actions kept from Build 13

/// A task closed by hand with how it ended (a quote task that is not needed, an "other" task).
Future<void> closeTaskByHand(BuildContext context, WidgetRef ref, LeadPage page, LeadTask task) async {
  final repo = ref.read(leadsRepositoryProvider);
  final container = ProviderScope.containerOf(context, listen: false);
  final messenger = ScaffoldMessenger.of(context);
  final outcome = await showDialog<String>(
    context: context,
    builder: (context) => _OutcomeDialog(
      title: 'Close: ${shortStep(task.title, page.lead.name)}',
      hint: task.kind == 'quote' ? 'Not needed: he dropped the hybrid' : 'How it ended',
    ),
  );
  if (outcome == null) return;
  try {
    await repo.taskDone(task.id, outcome);
    refreshAfterAction(container, page.lead.id);
    messenger.showSnackBar(const SnackBar(content: Text('Task closed.')));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(LeadsRepository.explain(e))));
  }
}

/// A Tentative visit confirmed with its executive.
Future<void> confirmVisit(BuildContext context, WidgetRef ref, LeadPage page, VisitBooking visit) async {
  final repo = ref.read(leadsRepositoryProvider);
  final container = ProviderScope.containerOf(context, listen: false);
  final messenger = ScaffoldMessenger.of(context);
  try {
    await repo.confirmVisit(visit.id);
    refreshAfterAction(container, page.lead.id);
    messenger.showSnackBar(const SnackBar(content: Text('Visit confirmed.')));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(LeadsRepository.explain(e))));
  }
}

/// A technical check moved to another day and time; the other person is told.
Future<void> moveSiteCheck(BuildContext context, WidgetRef ref, LeadPage page, SiteCheck check, {required bool reasonNeeded}) async {
  final repo = ref.read(leadsRepositoryProvider);
  final container = ProviderScope.containerOf(context, listen: false);
  final messenger = ScaffoldMessenger.of(context);
  final now = ref.read(clockProvider)();
  final at = await pickMoment(context, now: now, initial: check.checkAt);
  if (at == null || !context.mounted) return;
  final reason = await showDialog<String>(
    context: context,
    builder: (context) => _OutcomeDialog(
      title: 'Move to ${OfficeTime.dayAndTime(at, now: now)}',
      hint: reasonNeeded ? 'Why it moves' : 'Why it moves (optional)',
      required: reasonNeeded,
      action: 'Move it',
    ),
  );
  if (reason == null) return;
  try {
    await repo.moveSiteCheck(check.id, at, reason: reason.isEmpty ? null : reason);
    refreshAfterAction(container, page.lead.id);
    messenger.showSnackBar(const SnackBar(content: Text('Technical check moved. The other person is told.')));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(LeadsRepository.explain(e))));
  }
}

/// A short question with a few words for an answer.
class _OutcomeDialog extends StatefulWidget {
  const _OutcomeDialog({required this.title, required this.hint, this.required = true, this.action = 'Done'});

  final String title;
  final String hint;
  final bool required;
  final String action;

  @override
  State<_OutcomeDialog> createState() => _OutcomeDialogState();
}

class _OutcomeDialogState extends State<_OutcomeDialog> {
  final _text = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() {
    final t = _text.text.trim();
    if (widget.required && t.isEmpty) {
      setState(() => _error = 'Write a few words.');
      return;
    }
    Navigator.pop(context, t);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _text,
        autofocus: true,
        minLines: 2,
        maxLines: 4,
        decoration: InputDecoration(hintText: widget.hint, errorText: _error, fillColor: ArkaColors.bg),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Not now')),
        FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(0, 44)), onPressed: _done, child: Text(widget.action)),
      ],
    );
  }
}

/// Asks for a reason in a dialog; null when the person backs out.
Future<String?> askReason(BuildContext context, {required String title, required String hint, String action = 'Done'}) =>
    showDialog<String>(context: context, builder: (context) => _OutcomeDialog(title: title, hint: hint, action: action));
