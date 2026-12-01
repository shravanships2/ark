import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import 'lead_sheets.dart' show pickChip;
import 'leads_time.dart';

/// Build 18 (solution, section 21): the Monday scorecard, one row per person who works leads, for a week:
/// follow-ups done by their due day, moved by us, late now, the share of typed logs, the first call's speed,
/// visits met, leads closed, and the spot checks with what they found. Build 20 (section 25) adds the visits found
/// not done, the leads given up and the cover calls. The CEO and the watchers see
/// everyone; the rest see their own row (the database decides).
class ScoreRow {
  const ScoreRow({
    required this.staffId,
    required this.name,
    this.due = 0,
    this.onTime = 0,
    this.movedByUs = 0,
    this.lateNow = 0,
    this.calls = 0,
    this.typed = 0,
    this.firstCalls = 0,
    this.firstCallMinutes,
    this.visits = 0,
    this.closedLost = 0,
    this.closedLater = 0,
    this.spotChecked = 0,
    this.spotFlagged = 0,
    this.handedBack = 0,
    this.coversAsked = 0,
    this.coversLate = 0,
    this.visitsDisputed = 0,
  });

  factory ScoreRow.fromMap(Map<String, dynamic> m) {
    int n(String k) => (m[k] as num?)?.toInt() ?? 0;
    return ScoreRow(
      staffId: m['staff_id'] as String,
      name: (m['name'] as String?) ?? '',
      due: n('due'),
      onTime: n('on_time'),
      movedByUs: n('moved_by_us'),
      lateNow: n('late_now'),
      calls: n('calls'),
      typed: n('typed'),
      firstCalls: n('first_calls'),
      firstCallMinutes: (m['first_call_minutes'] as num?)?.toInt(),
      visits: n('visits'),
      closedLost: n('closed_lost'),
      closedLater: n('closed_later'),
      spotChecked: n('spot_checked'),
      spotFlagged: n('spot_flagged'),
      handedBack: n('handed_back'),
      coversAsked: n('covers_asked'),
      coversLate: n('covers_late'),
      visitsDisputed: n('visits_disputed'),
    );
  }

  final String staffId;
  final String name;
  final int due;
  final int onTime;
  final int movedByUs;
  final int lateNow;
  final int calls;
  final int typed;
  final int firstCalls;
  final int? firstCallMinutes;
  final int visits;
  final int closedLost;
  final int closedLater;
  final int spotChecked;
  final int spotFlagged;

  /// Build 19: leads handed back to Anjali (Take it, or Try once); since Build 20 with the leads given up.
  final int handedBack;

  /// Build 20 (section 25): cover calls he asked for, cover calls Arka made because his follow-ups were 2 working
  /// days late, and his visits the CEO found did not happen.
  final int coversAsked;
  final int coversLate;
  final int visitsDisputed;

  /// "2 asked, 1 late", or "None".
  String get coverWords => coversAsked == 0 && coversLate == 0 ? 'None' : '$coversAsked asked, $coversLate late';

  /// "8 of 10", or "None due".
  String get onTimeWords => due == 0 ? 'None due' : '$onTime of $due';

  /// "20%" of the calls typed by hand, or "No calls".
  String get typedWords => calls == 0 ? 'No calls' : '${(typed * 100 / calls).round()}%';

  /// "12 min" (the middle first call), or "None".
  String get firstCallWords => firstCallMinutes == null ? 'None' : (firstCallMinutes! < 120 ? '$firstCallMinutes min' : '${(firstCallMinutes! / 60).round()} h');

  /// "1 flagged of 2", "2 confirmed", or "None".
  String get spotWords => spotChecked == 0 ? 'None' : (spotFlagged == 0 ? '$spotChecked confirmed' : '$spotFlagged flagged of $spotChecked');

  /// Worth a word on Monday: late now, moved more than it is done on time, or a spot check flagged.
  bool get attention => lateNow > 0 || spotFlagged > 0 || visitsDisputed > 0 || (due > 0 && onTime * 2 < due);
}

/// The week shown: the last 7 days up to yesterday, or the week before it.
final scorecardWeekProvider = StateProvider<int>((ref) => 0);

final scorecardProvider = FutureProvider<List<ScoreRow>>((ref) async {
  final back = ref.watch(scorecardWeekProvider);
  final today = OfficeTime.todayOf(ref.watch(clockProvider)());
  final to = DateTime(today.year, today.month, today.day - 1 - 7 * back);
  final from = DateTime(to.year, to.month, to.day - 6);
  final rows = await Supabase.instance.client.rpc('scorecard', params: {'p_from': OfficeTime.dayKey(from), 'p_to': OfficeTime.dayKey(to)});
  return [for (final r in (rows as List)) ScoreRow.fromMap(Map<String, dynamic>.from(r as Map))];
});

class ScorecardScreen extends ConsumerWidget {
  const ScorecardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final back = ref.watch(scorecardWeekProvider);
    final async = ref.watch(scorecardProvider);
    final now = ref.watch(clockProvider)();
    final today = OfficeTime.todayOf(now);
    final to = DateTime(today.year, today.month, today.day - 1 - 7 * back);
    final from = DateTime(to.year, to.month, to.day - 6);
    final span = '${OfficeTime.date(from, now: now)} to ${OfficeTime.date(to, now: now)}';
    final rows = async.valueOrNull ?? const <ScoreRow>[];
    final weeks = ArkaChips(children: [
      pickChip('Last 7 days', on: back == 0, onTap: () => ref.read(scorecardWeekProvider.notifier).state = 0),
      pickChip('The week before', on: back == 1, onTap: () => ref.read(scorecardWeekProvider.notifier).state = 1),
    ]);
    const caption = 'Follow-ups done by their due day, moved because "my day is full", late now, calls typed by hand '
        '(Arka did not see them in the call log), the first call\'s speed, visits met and not done, leads closed, given up, '
        'cover calls asked and caused by being late, and the spot checks.';
    Future<void> refresh() => ref.refresh(scorecardProvider.future);

    if (ArkaFrame.isWide(context)) {
      return ArkaWinPage(onRefresh: refresh, children: [
        ArkaTop(title: 'Scorecard', sub: span, actions: [weeks]),
        if (async.isLoading && rows.isEmpty)
          const ArkaWinCard(children: [ArkaMoment(picture: 'clock', title: 'Adding up the week', line: 'One row for each person who works leads.')])
        else if (rows.isEmpty)
          const ArkaWinCard(children: [ArkaMoment(picture: 'house', title: 'Nobody to show', line: 'The people who work leads show here.')])
        else
          ArkaTable(
            columns: const [
              ArkaTableColumn('Person', flex: 2),
              ArkaTableColumn('Done on time', right: true),
              ArkaTableColumn('Moved by us', right: true),
              ArkaTableColumn('Late now', right: true),
              ArkaTableColumn('Typed calls', right: true),
              ArkaTableColumn('First call', right: true),
              ArkaTableColumn('Visits met', right: true),
              ArkaTableColumn('Closed', right: true),
              ArkaTableColumn('Not done', right: true),
              ArkaTableColumn('Given up', right: true),
              ArkaTableColumn('Cover calls', flex: 1.3, right: true),
              ArkaTableColumn('Spot checks', flex: 1.4, right: true),
            ],
            rows: [
              for (final r in rows)
                ArkaTableRow(attention: r.attention, <Widget>[
                  ArkaTableName(r.name, line: r.calls == 1 ? '1 call' : '${r.calls} calls'),
                  ArkaTableText(r.onTimeWords, tabular: true),
                  ArkaTableText('${r.movedByUs}', tabular: true),
                  ArkaTableText('${r.lateNow}', tabular: true, bold: r.lateNow > 0),
                  ArkaTableText(r.typedWords, tabular: true),
                  ArkaTableText(r.firstCallWords, tabular: true),
                  ArkaTableText('${r.visits}', tabular: true),
                  ArkaTableText('${r.closedLost} lost, ${r.closedLater} later', tiny: true),
                  ArkaTableText('${r.visitsDisputed}', tabular: true, bold: r.visitsDisputed > 0),
                  ArkaTableText('${r.handedBack}', tabular: true),
                  ArkaTableText(r.coverWords, tiny: true),
                  ArkaTableText(r.spotWords, tiny: r.spotChecked == 0, bold: r.spotFlagged > 0),
                ]),
            ],
          ),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text(caption, style: ArkaType.tiny)),
      ]);
    }
    return ArkaPage(
      onRefresh: refresh,
      navBar: const ArkaNavBar(title: 'Scorecard', back: 'More'),
      children: [
        const ArkaGap(8),
        weeks,
        ArkaLabel(span),
        if (async.isLoading && rows.isEmpty)
          const ArkaMoment(picture: 'clock', title: 'Adding up the week', line: 'One row for each person who works leads.')
        else if (rows.isEmpty)
          const ArkaMoment(picture: 'house', title: 'Nobody to show', line: 'The people who work leads show here.')
        else
          ArkaGroup(children: [
            for (final r in rows)
              ArkaCell(
                leading: ArkaTile(icon: ArkaIcons.person, color: r.attention ? ArkaTileColor.orange : ArkaTileColor.green),
                title: r.name,
                titleStyle: ArkaType.titleSmall,
                subtitle: [
                  'On time ${r.onTimeWords}',
                  'moved ${r.movedByUs}',
                  'late now ${r.lateNow}',
                  'typed ${r.typedWords}',
                  'first call ${r.firstCallWords}',
                  'visits ${r.visits}',
                  if (r.visitsDisputed > 0) 'not done ${r.visitsDisputed}',
                  'closed ${r.closedLost} lost, ${r.closedLater} later',
                  'given up ${r.handedBack}',
                  'cover calls ${r.coverWords}',
                  'spot checks ${r.spotWords}',
                ].join(' · '),
              ),
          ]),
        const ArkaCaption(caption),
      ],
    );
  }
}
