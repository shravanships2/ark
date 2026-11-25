import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/ui/arka_ui.dart';
import 'update_service.dart';

/// Build 16 (G2, docs/leads-visits-quotes.md, section 17): the update popup on opening Arka while a newer
/// build is out. At most 3 times a day on one device and never twice within 2 hours; never over work in
/// hand (a visit running, a form or a sheet open): it waits for the next time he is on a list. Later is
/// always allowed; after the third Later the strip at the top stays, as before.

/// The lines under "What is new:" in the release notes, at most [max].
List<String> whatsNewIn(String? notes, {int max = 3}) {
  if (notes == null) return const [];
  final at = notes.indexOf('What is new:');
  if (at < 0) return const [];
  return [
    for (final l in notes.substring(at + 'What is new:'.length).split('\n'))
      if (l.trim().startsWith('- ')) l.trim().substring(2).trim(),
  ].take(max).toList();
}

/// Whether the popup may show now, by the counts kept on this device: the day it last showed, how many
/// times that day, and when.
bool promptAllowed({required String? day, required int count, required DateTime? last, required DateTime now, int perDay = 3, Duration gap = const Duration(hours: 2)}) {
  final today = '${now.year}-${now.month}-${now.day}';
  final shownToday = day == today ? count : 0;
  if (shownToday >= perDay) return false;
  if (last != null && now.difference(last) < gap) return false;
  return true;
}

/// The counts on this device.
class PromptCounts {
  static const _day = 'update_prompt_day';
  static const _count = 'update_prompt_count';
  static const _last = 'update_prompt_last';

  static Future<bool> allowed(DateTime now) async {
    final p = await SharedPreferences.getInstance();
    final last = p.getInt(_last);
    return promptAllowed(day: p.getString(_day), count: p.getInt(_count) ?? 0, last: last == null ? null : DateTime.fromMillisecondsSinceEpoch(last), now: now);
  }

  static Future<void> shown(DateTime now) async {
    final p = await SharedPreferences.getInstance();
    final today = '${now.year}-${now.month}-${now.day}';
    final count = p.getString(_day) == today ? (p.getInt(_count) ?? 0) : 0;
    await p.setString(_day, today);
    await p.setInt(_count, count + 1);
    await p.setInt(_last, now.millisecondsSinceEpoch);
  }
}

/// The popup: the build that is ready, the build he has, what is new, Update now and Later.
Future<void> showUpdatePrompt(BuildContext context, UpdateController updates) async {
  final s = updates.state.value;
  final latest = s.latest;
  if (latest == null) return;
  final have = updates.installed;
  final lines = whatsNewIn(s.release?.notes);
  final update = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      backgroundColor: ArkaColors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text('A new version of Arka is ready', style: ArkaType.title.copyWith(fontWeight: FontWeight.w700)),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(have == null ? 'Build $latest' : 'Build $latest, you have Build $have', style: ArkaType.sub),
        if (lines.isNotEmpty) ...[
          const SizedBox(height: 12),
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(padding: EdgeInsets.only(top: 6), child: ArkaDot(color: ArkaColors.tint)),
                const SizedBox(width: 8),
                Expanded(child: Text(l, style: ArkaType.body)),
              ]),
            ),
        ],
      ]),
      actions: [
        ArkaButton('Later', kind: ArkaButtonKind.plain, onPressed: () => Navigator.pop(dialog, false)),
        ArkaButton('Update now', small: true, onPressed: () => Navigator.pop(dialog, true)),
      ],
    ),
  );
  if (update == true) await updates.install();
}
