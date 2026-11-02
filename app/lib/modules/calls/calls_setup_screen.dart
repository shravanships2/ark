import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_repository.dart';
import '../my_day/my_day_time.dart';
import 'call_tracker.dart';
import 'phone_calls.dart';

/// Calls on this phone (/calls/setup, from More): each permission with why Arka needs it, the office SIM on a
/// phone with two, the battery saving exemption, and the last look at the call log. On a PC it says there
/// are no calls there.
class CallsSetupScreen extends ConsumerStatefulWidget {
  const CallsSetupScreen({super.key});

  @override
  ConsumerState<CallsSetupScreen> createState() => _CallsSetupScreenState();
}

class _CallsSetupScreenState extends ConsumerState<CallsSetupScreen> {
  bool _busy = false;

  String? get _staffId => ref.read(meProvider).valueOrNull?.id;

  Future<void> _act(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        ref.invalidate(phoneCallsStatusProvider(_staffId));
      }
    }
  }

  Future<void> _allowCalls(Access now) => _act(() async {
        if (now == Access.blocked) {
          await PhoneCalls.openPhoneSettings();
          return;
        }
        final got = await PhoneCalls.askCalls();
        if (got == Access.allowed) await ref.read(callTrackerProvider).scanNow();
      });

  Future<void> _allowNotifications(Access now) => _act(() async {
        if (now == Access.blocked) {
          await PhoneCalls.openPhoneSettings();
        } else {
          await PhoneCalls.askNotifications();
        }
      });

  Future<void> _allowBattery() => _act(() async => PhoneCalls.askBattery());

  Future<void> _office(String? id) => _act(() async => PhoneCalls.setOfficeSim(id));

  Future<void> _lookNow() => _act(() async => ref.read(callTrackerProvider).scanNow());

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider).valueOrNull;
    final status = ref.watch(phoneCallsStatusProvider(me?.id));
    final now = ref.watch(clockProvider)();
    final wide = ArkaFrame.isWide(context);
    final s = status.valueOrNull;
    if (s != null && !s.hasCalls) return _noCalls(wide);
    if (wide) return _noCalls(true);
    return ArkaPage(
      navBar: const ArkaNavBar(title: 'Calls on this phone', back: 'More'),
      children: [
        const ArkaNote(
          icon: ArkaIcons.lock,
          kind: ArkaNoteKind.mint,
          strong: 'Calls are never recorded.',
          text: 'Arka reads only the number, time and length of calls with your leads\' and customers\' numbers, '
              'matched on this phone. Other calls never leave it.',
          margin: EdgeInsets.fromLTRB(16, 4, 16, 0),
        ),
        if (s == null)
          const Padding(
            padding: EdgeInsets.only(top: 24),
            child: ArkaGroup(children: [ArkaCell(leading: ArkaTile(icon: ArkaIcons.call, color: ArkaTileColor.softGray), title: 'Looking at this phone', dense: true)]),
          )
        else ...[
          const ArkaLabel('What Arka may use'),
          ArkaGroup(children: [
            _permission(
              icon: ArkaIcons.calls,
              color: ArkaTileColor.green,
              title: 'Call log',
              why: 'Which calls you made to leads and customers, when and how long, so each one asks what happened.',
              access: s.calls,
              onAllow: () => _allowCalls(s.calls),
            ),
            _permission(
              icon: LucideIcons.bellRing,
              color: ArkaTileColor.blue,
              title: 'Phone state',
              why: 'When a lead\'s number rings, Arka shows who it is; when the call ends, it asks what happened.',
              access: s.calls,
              onAllow: () => _allowCalls(s.calls),
            ),
            _permission(
              icon: ArkaIcons.bell,
              color: ArkaTileColor.orange,
              title: 'Notifications',
              why: 'Only four ring: a new lead to call, a missed call from a customer, a visit in 30 minutes, and a call '
                  'waiting for what happened. The rest wait in My Day, without a sound.',
              access: s.notifications,
              onAllow: () => _allowNotifications(s.notifications),
            ),
            _permission(
              icon: LucideIcons.battery,
              color: ArkaTileColor.yellow,
              title: 'Battery saving',
              why: 'Let Arka run in the background, so the call notices and the visit reminders come on time.',
              access: s.battery,
              allowWord: 'Turn off',
              onAllow: _allowBattery,
            ),
          ]),
          const ArkaCaption('Android asks for the call log and the phone state together.'),
          const ArkaLabel('Office SIM'),
          _sims(s),
          const ArkaCaption('On a phone with two SIMs, Arka can watch the office SIM only. Calls on the other SIM never leave the phone.'),
          const ArkaLabel('Last look at the call log'),
          ArkaGroup(children: [
            ArkaCell(
              leading: const ArkaTile(icon: ArkaIcons.clock, color: ArkaTileColor.softGray),
              title: s.lastScan == null ? 'Not yet' : OfficeTime.whenCapital(s.lastScan!, now),
              subtitle: s.lastScan == null
                  ? 'Arka looks each time it opens and each time you come back to it'
                  : _found(s.lastMatched ?? 0),
              trailing: ArkaButton('Look now', kind: ArkaButtonKind.tint, small: true, onPressed: s.calls == Access.allowed && !_busy ? _lookNow : null),
            ),
          ]),
          const ArkaCaption('Arka looks at the calls since the last look, each time it opens and each time you come back to it.'),
        ],
      ],
    );
  }

  String _found(int n) => n == 0 ? 'No new calls with leads' : (n == 1 ? '1 call with a lead saved' : '$n calls with leads saved');

  Widget _permission({
    required IconData icon,
    required ArkaTileColor color,
    required String title,
    required String why,
    required Access access,
    required VoidCallback onAllow,
    String allowWord = 'Allow',
  }) {
    final Widget trailing = switch (access) {
      Access.allowed => const ArkaTag('Allowed', status: ArkaStatus.ok, small: true),
      Access.blocked => ArkaButton('Settings', kind: ArkaButtonKind.tint, small: true, onPressed: _busy ? null : onAllow),
      Access.notYet => ArkaButton(allowWord, kind: ArkaButtonKind.tint, small: true, onPressed: _busy ? null : onAllow),
      Access.none => const ArkaTag('Not on this phone', status: ArkaStatus.wait, small: true),
    };
    return ArkaCell(
      leading: ArkaTile(icon: icon, color: color),
      title: title,
      titleStyle: ArkaType.titleSmall.copyWith(fontWeight: FontWeight.w600),
      subtitle: access == Access.blocked ? '$why Turned off: allow it in the phone\'s Settings.' : why,
      trailing: trailing,
    );
  }

  Widget _sims(PhoneCallsStatus s) {
    if (s.calls != Access.allowed) {
      return const ArkaGroup(children: [
        ArkaCell(leading: ArkaTile(icon: ArkaIcons.calls, color: ArkaTileColor.softGray), title: 'Both SIMs', subtitle: 'Allow the call log to choose one', dense: true),
      ]);
    }
    Widget choice(String title, String? id, {String? subtitle}) {
      final on = s.officeSim == id;
      return ArkaCell(
        leading: ArkaTile(icon: ArkaIcons.calls, color: on ? ArkaTileColor.green : ArkaTileColor.softGray),
        title: title,
        subtitle: subtitle,
        dense: true,
        trailing: on ? const Icon(ArkaIcons.check, size: 20, color: ArkaColors.tint) : null,
        onTap: _busy || on ? null : () => _office(id),
      );
    }

    return ArkaGroup(children: [
      choice('Every SIM', null, subtitle: s.sims.length < 2 ? 'One SIM seen in the calls on this phone' : null),
      for (final sim in s.sims) choice(sim.label, sim.id, subtitle: 'Watch only this SIM'),
    ]);
  }

  Widget _noCalls(bool wide) {
    const line = 'Calls are tracked on the Android phone: this device has no calls and no call log. '
        'Open Calls on this phone from More on your phone.';
    if (wide) {
      return ArkaWinPage(children: [
        const ArkaTop(title: 'Calls on this phone', sub: 'Calls with leads are tracked on the Android phone'),
        ArkaWinCard(children: const [
          ArkaRow(leading: ArkaTile(icon: ArkaIcons.calls, color: ArkaTileColor.softGray), title: 'No calls on this PC', subtitle: line),
        ]),
      ]);
    }
    return const ArkaPage(
      navBar: ArkaNavBar(title: 'Calls on this phone', back: 'More'),
      children: [
        ArkaGap(8),
        ArkaGroup(children: [ArkaCell(leading: ArkaTile(icon: ArkaIcons.calls, color: ArkaTileColor.softGray), title: 'No calls on this device', subtitle: line)]),
      ],
    );
  }
}
