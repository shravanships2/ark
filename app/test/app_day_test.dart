import 'dart:io';

import 'package:arka/app/access.dart';
import 'package:arka/core/data/offline.dart';
import 'package:arka/modules/location/location_models.dart';
import 'package:arka/modules/my_day/my_day_models.dart';
import 'package:arka/modules/my_day/my_day_offline.dart';
import 'package:arka/modules/my_day/my_day_sections.dart';
import 'package:arka/modules/updates/update_check.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

// Build 15, app-day (docs/build-15.md, 5.4): the rules of the day screens in plain Dart. Tabs and cards by
// rights, the location trail's stops (note 46), one-tap updates (note 48), the outbox that keeps work done
// with no network (note 47), and where a task of the new kinds opens.

const _ceo = {'leads.all', 'leads.assign', 'jobs.all', 'money.all', 'people.manage', 'settings.edit', 'attendance.view_all', 'tasks.give'};
const _opsManager = {'jobs.all', 'jobs.loans', 'money.all', 'money.refund', 'customers.edit', 'tasks.give', 'jobs.reopen'};
const _founder = {'view.all', 'attendance.approve'};
const _anjali = {'leads.new', 'leads.watch', 'leads.assign'};
const _aryan = {'leads.assigned', 'jobs.assigned'};

DayTask _task(String kind, {String? refTable, String? refId, String? jobId = 'job1'}) => DayTask(
      id: 't-$kind',
      kind: kind,
      filterGroup: 'other',
      title: kind,
      dueAt: DateTime.utc(2026, 11, 16, 5, 30),
      jobId: jobId,
      refTable: refTable,
      refId: refId,
    );

void main() {
  group('tabs and cards by rights (13 Nov 2026: roles and their powers)', () {
    test('the Operations manager has no Leads; the Founder sees every tab; executives and Anjali open Leads', () {
      expect(opensLeads(_opsManager), isFalse);
      expect(opensLeads(_founder), isTrue);
      expect(opensLeads(_aryan), isTrue);
      expect(opensLeads(_anjali), isTrue);
      expect(opensLeads({'customers.edit'}), isFalse, reason: 'a jobs right too, it does not open Leads');
    });

    test('View everything alone is read only; any right that changes something is not', () {
      expect(readOnlyRights(_founder), isTrue);
      expect(readOnlyRights({'view.all', 'jobs.all'}), isFalse);
      expect(readOnlyRights(_ceo), isFalse);
    });

    test('Needs attention in two sides, the Today feed and Last seen, each for its own people', () {
      expect(seesLeadsAttention(_ceo) && seesJobsAttention(_ceo), isTrue);
      expect(seesLeadsAttention(_opsManager), isFalse);
      expect(seesJobsAttention(_opsManager), isTrue);
      expect(seesLeadsAttention(_anjali) && !seesJobsAttention(_anjali), isTrue);
      expect(seesJobsAttention({'tasks.give'}), isTrue, reason: 'the Document coordinator gives tasks');
      expect(seesAttention(_aryan), isFalse);
      expect(seesTodayFeed(_founder), isTrue);
      expect(seesTodayFeed(_ceo, roleKeys: const ['owner']), isTrue);
      expect(seesTodayFeed(_opsManager, roleKeys: const ['manager']), isFalse);
      expect(seesLastSeen(_ceo) && seesLastSeen(_founder) && !seesLastSeen(_aryan), isTrue);
    });
  });

  group('the location trail: stops, not dots (note 46)', () {
    final t0 = DateTime.utc(2026, 11, 16, 5, 0);
    const lat = 27.1967, lng = 78.0079; // the office
    // about 500 m north
    const lat2 = 27.2012;

    test('distances on the ground', () {
      expect(metersBetween(lat, lng, lat, lng), 0);
      expect(metersBetween(lat, lng, lat2, lng), inInclusiveRange(480, 520));
    });

    test('5 minutes within 100 m opens a stop from its start; a point away closes it at that time', () {
      final d = StopDetector();
      expect(d.add(Fix(lat, lng, t0)), isNull);
      expect(d.confirmDue(t0.add(const Duration(minutes: 3))), isFalse);
      expect(d.confirmDue(t0.add(const Duration(minutes: 5))), isTrue);
      expect(d.add(Fix(lat + 0.0003, lng, t0.add(const Duration(minutes: 6))), confirm: true), isNull);
      expect(d.open?.arrivedAt, t0);
      expect(d.confirmDue(t0.add(const Duration(minutes: 7))), isFalse, reason: 'a stop is open already');
      final closed = d.add(Fix(lat2, lng, t0.add(const Duration(minutes: 40))));
      expect(closed?.arrivedAt, t0);
      expect(closed?.leftAt, t0.add(const Duration(minutes: 40)));
      expect(d.open, isNull);
    });

    test('a fix less sure than 150 m says nothing; passing through makes no stop', () {
      final d = StopDetector();
      d.add(Fix(lat, lng, t0));
      expect(d.add(Fix(lat2, lng, t0.add(const Duration(minutes: 1)), accuracy: 400)), isNull);
      expect(d.last?.accuracy, 0, reason: 'the poor fix is not kept as the last position');
      d.add(Fix(lat2, lng, t0.add(const Duration(minutes: 2))));
      expect(d.open, isNull);
    });

    test('check-out closes the open stop at that time', () {
      final d = StopDetector();
      d.add(Fix(lat, lng, t0));
      d.add(Fix(lat, lng, t0.add(const Duration(minutes: 6))), confirm: true);
      final s = d.finish(t0.add(const Duration(hours: 2)));
      expect(s?.leftAt, t0.add(const Duration(hours: 2)));
      expect(d.open, isNull);
    });

    test('the queue: a stop split by a stray fix is one stop; batches go and come off', () {
      final q = TrailQueue();
      q.add(TrailStop(lat: lat, lng: lng, arrivedAt: t0, leftAt: t0.add(const Duration(minutes: 30))));
      q.add(TrailStop(lat: lat, lng: lng, arrivedAt: t0.add(const Duration(minutes: 35)), leftAt: t0.add(const Duration(minutes: 70))));
      expect(q.length, 1);
      expect(q.stops.single.leftAt, t0.add(const Duration(minutes: 70)));
      q.add(TrailStop(lat: lat2, lng: lng, arrivedAt: t0.add(const Duration(minutes: 80)), leftAt: t0.add(const Duration(minutes: 95))));
      expect(q.length, 2);
      q.name(q.stops.last, 'Kamla Nagar');
      final again = TrailQueue.fromJson(q.toJson());
      expect(again.stops.last.area, 'Kamla Nagar');
      final batch = again.batch(max: 1);
      again.sent(batch);
      expect(again.length, 1);
      expect(again.stops.single.lat, lat2);
    });

    test('a batch every 15 minutes; a stay in words', () {
      expect(syncDue(now: t0), isTrue);
      expect(syncDue(now: t0.add(const Duration(minutes: 10)), lastSent: t0), isFalse);
      expect(syncDue(now: t0.add(const Duration(minutes: 15)), lastSent: t0), isTrue);
      expect(stayWords(const Duration(seconds: 20)), '1 min');
      expect(stayWords(const Duration(minutes: 40)), '40 min');
      expect(stayWords(const Duration(minutes: 85)), '1 h 25 min');
      expect(stayWords(const Duration(hours: 2)), '2 h');
    });
  });

  group('one-tap updates (note 48)', () {
    test('the build and commit from the release notes; only a newer numbered build is offered', () {
      const notes = 'Build 16, from commit 050a5ae.\n\n**Windows:** download arka-windows.zip';
      expect(buildInNotes(notes), 16);
      expect(commitInNotes(notes), '050a5ae');
      expect(buildInNotes(null), isNull);
      expect(installedBuild(' 15 '), 15);
      expect(installedBuild(''), isNull);
      expect(isNewerBuild(latest: 16, installed: 15), isTrue);
      expect(isNewerBuild(latest: 15, installed: 15), isFalse);
      expect(isNewerBuild(latest: 16, installed: null), isFalse, reason: 'a build without a number is never offered one');
    });

    test('the release from GitHub: the phone file and the PC file with their checksums', () {
      final r = LatestRelease.fromGitHub({
        'body': 'Build 16, from commit 050a5ae.',
        'published_at': '2026-11-16T05:00:00Z',
        'assets': [
          {'name': 'arka-android.apk', 'browser_download_url': 'https://example.org/a.apk', 'size': 52000000, 'digest': 'sha256:abc123'},
          {'name': 'arka-windows.zip', 'browser_download_url': 'https://example.org/w.zip', 'size': 30000000},
          {'name': 'broken'},
        ],
      });
      expect(r.build, 16);
      expect(r.apk?.sha256, 'abc123');
      expect(r.zip?.size, 30000000);
      expect(r.files.length, 2);
    });

    test('Android refusals in plain words; a different signing key says to uninstall once', () {
      final key = installFailureWords('INSTALL_FAILED_UPDATE_INCOMPATIBLE: signatures do not match', build: 16);
      expect(key.signing, isTrue);
      expect(key.words, contains('Uninstall Arka once'));
      expect(installFailureWords('Install aborted by user').words, contains('stopped on the phone'));
      expect(installFailureWords(null, build: 16).words, contains('Build 16'));
    });

    test('the Windows script waits for Arka, copies the new build over it, starts it and says how it went', () {
      final script = windowsUpdateScript(
        pid: 4242,
        exeName: 'arka.exe',
        from: r'C:\Users\pankaj\Arka update 16\Arka',
        to: r'C:\Users\pankaj\Arka 100%',
        stage: r'C:\Users\pankaj\Arka update 16',
        result: r'C:\Users\pankaj\AppData\Roaming\arka\update_result.txt',
        build: 16,
      );
      expect(script, contains('PID eq 4242'));
      expect(script, contains(r'robocopy "C:\Users\pankaj\Arka update 16\Arka" "C:\Users\pankaj\Arka 100%%"'));
      expect(script, contains('(echo ok 16)>'));
      expect(script, contains('(echo failed 16)>'));
      expect(script.contains('\r\n'), isTrue);
      expect(readUpdateResult('ok 16\r\n'), (ok: true, build: 16));
      expect(readUpdateResult('failed 16'), (ok: false, build: 16));
      expect(readUpdateResult('something else'), isNull);
    });
  });

  group('offline field work (note 47)', () {
    test('a Done with no network waits on the phone, keeps its order through a restart, and goes when the network is back',
        () async {
      final dir = await Directory.systemTemp.createTemp('arka_outbox');
      addTearDown(() => dir.delete(recursive: true));
      var online = false;
      final sent = <String>[];
      Future<void> send(OutboxItem item) async {
        if (!online) throw const SocketException('Failed host lookup');
        sent.add(item.payload['step'] as String);
      }

      final box = Outbox(dir: dir, login: () => 'aryan', loginChanges: const Stream.empty(), retryAfter: const Duration(hours: 1));
      box.register('job_step_done', send);
      await box.add('job_step_done', {'step': 's1', 'title': 'Install, after photos and stickers'});
      await box.add('job_step_done', {'step': 's2'});
      await box.flush();
      expect(sent, isEmpty);
      expect(box.waiting.value.map((i) => i.payload['step']), ['s1', 's2']);
      expect(box.waiting.value.first.attempts, greaterThan(0));
      expect(waitingWords(box.waiting.value.length), '2 waiting to send');
      expect(waitingTitle(box.waiting.value.first), 'Install, after photos and stickers');
      expect(waitingTitle(box.waiting.value.last), 'A step done');
      box.dispose();

      // the phone restarted with the network back: the same list, sent in the order it was saved
      online = true;
      final after = Outbox(dir: dir, login: () => 'aryan', loginChanges: const Stream.empty());
      after.register('job_step_done', send);
      await after.flush();
      expect(sent, ['s1', 's2']);
      expect(after.waiting.value, isEmpty);
      after.dispose();
    });

    test('a refusal from the database stops that item with the reason; the next one still goes', () async {
      final dir = await Directory.systemTemp.createTemp('arka_outbox');
      addTearDown(() => dir.delete(recursive: true));
      final sent = <String>[];
      final box = Outbox(dir: dir, login: () => 'pankaj', loginChanges: const Stream.empty());
      box.register('job_step_done', (item) async {
        if (item.payload['step'] == 'held') throw PostgrestException(message: 'issue_open', code: 'P0001');
        sent.add(item.payload['step'] as String);
      });
      await box.add('job_step_done', {'step': 'held'});
      await box.add('job_step_done', {'step': 'next'});
      await box.flush();
      expect(sent, ['next']);
      expect(box.waiting.value.single.refused, isTrue);
      expect(box.waiting.value.single.error, 'issue_open');
      await box.dismiss(box.waiting.value.single.id);
      expect(box.waiting.value, isEmpty);
      box.dispose();
    });

    test('what counts as no network, and the wait before the next try', () {
      expect(isOfflineError(const SocketException('Failed host lookup')), isTrue);
      expect(isOfflineError(PostgrestException(message: 'busy', code: '503')), isTrue);
      expect(isOfflineError(PostgrestException(message: 'step_not_now', code: 'P0001')), isFalse);
      expect(outboxRetryDelay(1), const Duration(minutes: 1));
      expect(outboxRetryDelay(9), const Duration(minutes: 5));
    });
  });

  group('My Day: where the new kinds open (docs/build-15.md, 5.4)', () {
    test('a step and a check open the job at that step, an issue at the issue, a message about a step at the step', () {
      expect(jobRouteFor(_task('job_step', refTable: 'job_steps', refId: 's1')), '/jobs/job1?step=s1');
      expect(jobRouteFor(_task('check', refTable: 'job_steps', refId: 's2')), '/jobs/job1?step=s2');
      expect(jobRouteFor(_task('issue', refTable: 'issues', refId: 'i1')), '/jobs/job1?issue=i1');
      expect(jobRouteFor(_task('message', refTable: 'job_steps', refId: 's3')), '/jobs/job1?step=s3');
      expect(jobRouteFor(_task('message')), '/jobs/job1');
      expect(routeFor(_task('collection', jobId: 'job2')), startsWith('/jobs/job2'));
    });
  });
}
