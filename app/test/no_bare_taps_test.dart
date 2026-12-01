import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Request R73, note 104: everything that can be tapped shows the hand pointer on Windows. Buttons and cells do it by
// themselves; a bare GestureDetector does not, so lib/ taps through ArkaTap (core/ui/tap.dart). Left as they are: the
// Jobs module (on hold since 24 Nov) and the few taps already inside a MouseRegion with the hand.
void main() {
  test('no bare tap without the hand pointer (note 104)', () {
    final bare = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final path = f.path.replaceAll(r'\', '/');
      if (path.contains('modules/jobs/') || path.endsWith('core/ui/tap.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (!lines[i].contains('GestureDetector(')) continue;
        final near = [if (i > 1) lines[i - 2], if (i > 0) lines[i - 1], lines[i]].join(' ');
        if (!near.contains('SystemMouseCursors.click')) bare.add('$path:${i + 1}');
      }
    }
    expect(bare, isEmpty, reason: 'tap through ArkaTap, so the pointer is a hand on Windows');
  });
}
