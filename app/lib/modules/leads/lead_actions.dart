import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/tokens.dart';
import 'assign_page.dart';
import 'book_visit_page.dart';
import 'call_outcome_sheet.dart';
import 'close_lead.dart';
import 'help_ask_page.dart';
import 'lead_widgets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'note_sheet.dart';
import 'quote_task_sheet.dart';
import 'requirement_page.dart';
import 'site_check_page.dart';

/// After any action on a lead, the lead page and the lists read again.
void refreshAfterAction(ProviderContainer container, String leadId) {
  container.invalidate(leadPageProvider(leadId));
  container.invalidate(leadListProvider);
}

/// A sheet from the bottom, as tall as it needs, on the grey ground of the forms.
Future<T?> openSheet<T>(BuildContext context, Widget sheet) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: ArkaColors.bg,
      builder: (_) => sheet,
    );

Future<T?> openPage<T>(BuildContext context, Widget page) => Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

/// The outcome sheet after a call; it may ask to fill in the requirement next.
Future<void> openCallOutcome(BuildContext context, LeadPage page, {LeadTask? task}) async {
  final next = await openSheet<String>(context, CallOutcomeSheet(page: page, task: task));
  if (next == 'requirement' && context.mounted) {
    await openRequirement(context, page, how: 'call');
  }
}

Future<void> openNote(BuildContext context, LeadPage page) => openSheet<bool>(context, NoteSheet(page: page));

Future<void> openAssign(BuildContext context, LeadPage page) => openPage<bool>(context, AssignPage(page: page));

Future<void> openHelpAsk(BuildContext context, LeadPage page) => openPage<bool>(context, HelpAskPage(page: page));

/// Book a visit, or move the open one.
Future<void> openBookVisit(BuildContext context, LeadPage page, {VisitBooking? booking}) =>
    openPage<bool>(context, BookVisitPage(page: page, booking: booking));

Future<void> openSiteCheck(BuildContext context, LeadPage page) => openPage<bool>(context, SiteCheckPage(page: page));

/// A requirement line: a new one (line null) or a change.
Future<void> openRequirement(BuildContext context, LeadPage page, {RequirementLine? line, String how = 'office'}) async {
  final quote = await openPage<bool>(context, RequirementPage(page: page, line: line, how: how));
  if (quote == true && context.mounted) await openQuoteTask(context, page);
}

Future<void> openQuoteTask(BuildContext context, LeadPage page) => openSheet<bool>(context, QuoteTaskSheet(page: page));

Future<void> openLater(BuildContext context, LeadPage page) => openSheet<bool>(context, LaterSheet(page: page));

Future<void> openLost(BuildContext context, LeadPage page) => openSheet<bool>(context, LostSheet(page: page));

/// Won: the job is made; then the job can be opened.
Future<void> openWon(BuildContext context, LeadPage page) async {
  final job = await openPage<JobLink>(context, WonPage(page: page));
  if (job == null || !context.mounted) return;
  final open = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Won. The job is made.'),
      content: Text('Job ${job.jobNo} is in Booking, with its tasks, the documents checklist and the payment plan.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Stay on the lead')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Open the job'),
        ),
      ],
    ),
  );
  if (open == true && context.mounted) context.go('/jobs/${job.id}');
}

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

/// A pencilled visit confirmed with its executive.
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
  final at = await pickDayAndTime(context, initial: OfficeTime.wall(check.checkAt));
  if (at == null || !context.mounted) return;
  final reason = await showDialog<String>(
    context: context,
    builder: (context) => _OutcomeDialog(
      title: 'Move to ${OfficeTime.dayAndTime(OfficeTime.moment(at))}',
      hint: reasonNeeded ? 'Why it moves' : 'Why it moves (optional)',
      required: reasonNeeded,
      action: 'Move it',
    ),
  );
  if (reason == null) return;
  try {
    await repo.moveSiteCheck(check.id, OfficeTime.moment(at), reason: reason.isEmpty ? null : reason);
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
