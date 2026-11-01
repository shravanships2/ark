import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/marks.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_repository.dart';

/// The colours of each status, always shown with words (Module 2).
(Color, Color) healthColors(JobHealth h) => switch (h) {
      JobHealth.late => (ArkaColors.late, ArkaColors.lateBg),
      JobHealth.outside => (ArkaColors.out, ArkaColors.outBg),
      JobHealth.customer => (ArkaColors.cust, ArkaColors.custBg),
      JobHealth.waiting || JobHealth.cancelled => (ArkaColors.wait, ArkaColors.waitBg),
      JobHealth.onTrack || JobHealth.ready || JobHealth.service => (ArkaColors.ok, ArkaColors.okBg),
    };

/// The words for each status group, as the filter shows them.
const healthWords = {
  JobHealth.late: 'We are late',
  JobHealth.ready: 'Ready to move on',
  JobHealth.outside: 'Outside, over its usual time',
  JobHealth.customer: 'Waiting on the customer',
  JobHealth.waiting: 'Waiting, within the usual time',
  JobHealth.onTrack: 'On track',
  JobHealth.service: 'In service',
  JobHealth.cancelled: 'Cancelled',
};

class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key});

  final JobStatus status;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = healthColors(status.health);
    return Pill(status.words, fg: fg, bg: bg);
  }
}

/// A pill in one of the five colours by name: ok, late, out, cust, wait.
Pill tonePill(String text, String tone) {
  switch (tone) {
    case 'ok':
      return Pill(text, fg: ArkaColors.ok, bg: ArkaColors.okBg);
    case 'late':
      return Pill(text, fg: ArkaColors.late, bg: ArkaColors.lateBg);
    case 'out':
      return Pill(text, fg: ArkaColors.out, bg: ArkaColors.outBg);
    case 'cust':
      return Pill(text, fg: ArkaColors.cust, bg: ArkaColors.custBg);
  }
  return Pill(text, fg: ArkaColors.wait, bg: ArkaColors.waitBg);
}

/// The nine stages as a row of marks: done, the one now, and those to come.
class StagePath extends StatelessWidget {
  const StagePath({super.key, required this.total, required this.now, this.big = false, this.stopped = false});

  final int total;

  /// The current stage's position, 1 to [total].
  final int now;
  final bool big;
  final bool stopped;

  @override
  Widget build(BuildContext context) {
    final nowColor = stopped ? ArkaColors.late : ArkaColors.gold;
    if (!big) {
      return Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 1; i <= total; i++)
          Container(
            width: 10,
            height: 4,
            margin: EdgeInsets.only(right: i < total ? 2 : 0),
            decoration: BoxDecoration(
              color: i < now ? ArkaColors.tint : i == now ? nowColor : ArkaColors.sep,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
      ]);
    }
    return Row(children: [
      for (var i = 1; i <= total; i++) ...[
        Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: i < now ? ArkaColors.tint : ArkaColors.card,
            border: Border.all(color: i < now ? ArkaColors.tint : i == now ? nowColor : ArkaColors.sep, width: 2),
          ),
          child: i < now
              ? const Icon(Icons.check, size: 13, color: Colors.white)
              : i == now
                  ? Center(child: Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: nowColor)))
                  : null,
        ),
        if (i < total) Expanded(child: Container(height: 2, color: i < now ? ArkaColors.tint : ArkaColors.sep)),
      ],
    ]);
  }
}

/// A white rounded card with room for anything, matching Group.
class JobCard extends StatelessWidget {
  const JobCard({super.key, required this.children, this.padding = const EdgeInsets.all(16)});

  final List<Widget> children;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: padding,
      decoration: BoxDecoration(color: ArkaColors.card, borderRadius: BorderRadius.circular(ArkaRadius.card)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }
}

/// A label and a value on one line, for money and facts.
class KeyValue extends StatelessWidget {
  const KeyValue(this.label, this.value, {super.key, this.strong = false, this.trailing});

  final String label;
  final String value;
  final bool strong;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Text(label, style: const TextStyle(fontSize: 14, color: ArkaColors.ink2))),
        const SizedBox(width: 12),
        Flexible(
          child: Text(value,
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 15, fontWeight: strong ? FontWeight.w700 : FontWeight.w500, color: ArkaColors.ink)),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ]),
    );
  }
}

/// Small text under a group, for the rules in words.
class Caption extends StatelessWidget {
  const Caption(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Text(text, style: const TextStyle(fontSize: 12, height: 1.4, color: ArkaColors.ink3)),
    );
  }
}

/// A filled button that does not stretch, for rows and dialogs (the theme's filled button is full width).
final ButtonStyle compactFilled = FilledButton.styleFrom(minimumSize: const Size(64, 40), padding: const EdgeInsets.symmetric(horizontal: 16));

/// The same, red, for cancelling a job.
final ButtonStyle dangerFilled =
    FilledButton.styleFrom(minimumSize: const Size(64, 40), padding: const EdgeInsets.symmetric(horizontal: 16), backgroundColor: ArkaColors.late);

/// Loading words in the middle of a scrollable page, so pull to refresh still works.
class LoadingList extends StatelessWidget {
  const LoadingList(this.words, {super.key});

  final String words;

  @override
  Widget build(BuildContext context) {
    return ListView(children: [
      const SizedBox(height: 120),
      const Center(child: CircularProgressIndicator()),
      const SizedBox(height: 16),
      Text(words, textAlign: TextAlign.center, style: const TextStyle(color: ArkaColors.ink2)),
    ]);
  }
}

/// Side padding that keeps a page's content no wider than [max] on a wide Windows window.
double sideFor(double width, double max) => width > max ? (width - max) / 2 : 0;

// ------------------------------------------------------------------ dialogs that save through a function

/// For dialogs that call one database function: keeps the dialog open with the reason when the
/// database refuses, and closes it with true when it went through.
mixin SavingState<T extends StatefulWidget> on State<T> {
  bool saving = false;
  String? problem;

  Future<void> save(Future<void> Function() action, {Map<String, String> words = const {}}) async {
    if (saving) return;
    setState(() {
      saving = true;
      problem = null;
    });
    try {
      await action();
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        saving = false;
        problem = JobsRepository.explain(e, words);
      });
    }
  }

  /// A check before saving, in plain words.
  void refuse(String words) => setState(() => problem = words);
}

/// The frame every action dialog uses: a title, the fields, the reason if refused, and the buttons.
Widget actionDialog({
  required BuildContext context,
  required String title,
  required List<Widget> children,
  required String saveLabel,
  required VoidCallback onSave,
  required bool saving,
  String? problem,
  String cancelLabel = 'Not now',
  bool danger = false,
}) {
  return AlertDialog(
    title: Text(title),
    content: SizedBox(
      width: 460,
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ...children,
          if (problem != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(problem, style: const TextStyle(color: ArkaColors.late, fontWeight: FontWeight.w500)),
            ),
        ]),
      ),
    ),
    actions: [
      TextButton(onPressed: saving ? null : () => Navigator.of(context).pop(false), child: Text(cancelLabel)),
      FilledButton(
        style: danger ? dangerFilled : compactFilled,
        onPressed: saving ? null : onSave,
        child: Text(saving ? 'Saving' : saveLabel),
      ),
    ],
  );
}

/// Opens an action dialog; when it saved, the job and the list read again and [done] shows.
Future<bool> openJobDialog(BuildContext context, String jobId, Widget dialog, {String? done}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final messenger = ScaffoldMessenger.of(context);
  final ok = await showDialog<bool>(context: context, builder: (_) => dialog);
  if (ok != true) return false;
  reloadJob(container, jobId);
  if (done != null) messenger.showSnackBar(SnackBar(content: Text(done)));
  return true;
}

/// A text field with its label, used in every dialog.
class Field extends StatelessWidget {
  const Field({super.key, required this.controller, required this.label, this.help, this.keyboard, this.lines = 1, this.autofocus = false, this.onChanged});

  final TextEditingController controller;
  final String label;
  final String? help;
  final TextInputType? keyboard;
  final int lines;
  final bool autofocus;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: TextField(
        controller: controller,
        autofocus: autofocus,
        keyboardType: keyboard,
        minLines: lines,
        maxLines: lines == 1 ? 1 : lines + 2,
        onChanged: onChanged,
        decoration: InputDecoration(
          labelText: label,
          helperText: help,
          helperMaxLines: 4,
          fillColor: ArkaColors.bg,
        ),
      ),
    );
  }
}

/// Where a photo or scan is kept. Files are text pointers until the Google Drive upload arrives
/// (SCHEMA.md: "Paths are text pointers to files"); the app suggests a portal-ready name.
class FileField extends StatelessWidget {
  const FileField({super.key, required this.controller, required this.label, this.suggestion});

  final TextEditingController controller;
  final String label;

  /// The portal-ready name to fill in with one tap.
  final String? suggestion;

  @override
  Widget build(BuildContext context) {
    final name = suggestion;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: TextField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          fillColor: ArkaColors.bg,
          helperText: 'Save the photo or scan in the job\'s Drive folder with this name. '
              'The app takes the photo itself once Drive is connected.',
          helperMaxLines: 4,
          suffixIcon: name == null
              ? null
              : IconButton(
                  tooltip: 'Use the suggested name',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => controller.text = name,
                ),
        ),
      ),
    );
  }
}

/// A row that opens a picker: a date, a time, a person.
class PickRow extends StatelessWidget {
  const PickRow({super.key, required this.icon, required this.label, required this.value, required this.onTap});

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Material(
        color: ArkaColors.bg,
        borderRadius: BorderRadius.circular(ArkaRadius.button),
        child: InkWell(
          borderRadius: BorderRadius.circular(ArkaRadius.button),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              Icon(icon, size: 18, color: ArkaColors.tint),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: const TextStyle(fontSize: 12, color: ArkaColors.ink2)),
                  Text(value, style: const TextStyle(fontSize: 15, color: ArkaColors.ink)),
                ]),
              ),
              if (onTap != null) const Icon(Icons.chevron_right, color: ArkaColors.ink3),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A date in India, from the platform's date picker. [initial] and the result are office dates.
Future<DateTime?> pickOfficeDate(BuildContext context, {DateTime? initial, DateTime? first, DateTime? last}) async {
  final today = Ist.today();
  final start = first ?? today.subtract(const Duration(days: 365));
  final end = last ?? today.add(const Duration(days: 365));
  var at = initial ?? today;
  if (at.isBefore(start)) at = start;
  if (at.isAfter(end)) at = end;
  final picked = await showDatePicker(
    context: context,
    initialDate: DateTime(at.year, at.month, at.day),
    firstDate: DateTime(start.year, start.month, start.day),
    lastDate: DateTime(end.year, end.month, end.day),
  );
  return picked == null ? null : DateTime.utc(picked.year, picked.month, picked.day);
}

/// A date and a time in India; returns the moment.
Future<DateTime?> pickOfficeMoment(BuildContext context, {DateTime? initial}) async {
  final wall = Ist.of(initial ?? DateTime.now().toUtc().add(const Duration(hours: 1)));
  final day = await pickOfficeDate(context, initial: Ist.dateOf(wall), first: Ist.today());
  if (day == null || !context.mounted) return null;
  final time = await showTimePicker(context: context, initialTime: TimeOfDay(hour: wall.hour, minute: wall.minute));
  if (time == null) return null;
  return Ist.moment(day, time.hour, time.minute);
}

/// A choice from a short list, as a dropdown with a label.
class ChoiceField<T> extends StatelessWidget {
  const ChoiceField({super.key, required this.label, required this.value, required this.items, required this.onChanged});

  final String label;
  final T? value;
  final Map<T, String> items;
  final ValueChanged<T?>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: DropdownButtonFormField<T>(
        // a value missing from the list (a name that did not load) shows as no choice, never an error
        value: items.containsKey(value) ? value : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: label, fillColor: ArkaColors.bg),
        items: [for (final e in items.entries) DropdownMenuItem<T>(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
        onChanged: onChanged,
      ),
    );
  }
}
