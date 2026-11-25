import 'package:arka/modules/updates/update_prompt.dart';
import 'package:flutter_test/flutter_test.dart';

// Build 16, part G2 (docs/leads-visits-quotes.md, section 17): the update popup.

void main() {
  test('what is new: the lines under "What is new:" in the release notes, at most three', () {
    const notes = 'Build 17, from commit 1a2b3c4.\n\n**Windows:** download ...\n\nWhat is new:\n- The visit bar\n- End the meeting\n- The quote desk\n- The location\n';
    expect(whatsNewIn(notes), ['The visit bar', 'End the meeting', 'The quote desk']);
    expect(whatsNewIn('Build 16, from commit 1a2b3c4.'), isEmpty);
    expect(whatsNewIn(null), isEmpty);
  });

  test('at most 3 times a day, never twice within 2 hours, counted again each day', () {
    final now = DateTime(2026, 11, 25, 15, 0);
    expect(promptAllowed(day: null, count: 0, last: null, now: now), isTrue);
    expect(promptAllowed(day: '2026-11-25', count: 1, last: DateTime(2026, 11, 25, 14, 0), now: now), isFalse);
    expect(promptAllowed(day: '2026-11-25', count: 2, last: DateTime(2026, 11, 25, 12, 30), now: now), isTrue);
    expect(promptAllowed(day: '2026-11-25', count: 3, last: DateTime(2026, 11, 25, 10, 0), now: now), isFalse);
    expect(promptAllowed(day: '2026-11-24', count: 3, last: DateTime(2026, 11, 24, 19, 0), now: now), isTrue);
  });
}
