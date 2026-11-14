import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/offline.dart';
import '../../core/data/photos.dart';
import 'job_proof.dart';
import 'jobs_repository.dart';

// A step's Done with no network (testing note 47; docs/build-15.md 3.1 and 5.2): on a roof, in a
// basement or at a bank, the owner still takes the photos, types the numbers and taps Done. The Done
// waits in the outbox, its photos in the outbox's folder on the phone; when the network returns the
// sender uploads the photos, then calls job_step_done with them, then moves the stage on when that was
// its last required step. Until then the step shows "Waiting to send".

/// The outbox kind of a step's Done saved on the phone.
const jobStepDoneKind = 'job_step_done';

/// What a Done sheet pops with when the Done was saved on the phone instead of sent.
const stepQueued = 'queued';

/// Saves a step's Done on the phone: the photos taken offline go into a folder of the outbox, and the
/// Done (the step, its values, its note, where each photo goes) waits to be sent.
Future<OutboxItem> queueStepDone(
  Outbox box, {
  required String jobId,
  required String stepId,
  required String title,
  required Map<String, dynamic> values,
  List<PhonePhoto> photos = const [],
  String? note,
}) async {
  final folder = await box.filesFolder('${jobStepDoneKind}_${stepId}_${DateTime.now().millisecondsSinceEpoch}');
  final files = <String>[];
  final kept = <Map<String, dynamic>>[];
  for (var i = 0; i < photos.length; i++) {
    final p = photos[i];
    String? file;
    if (folder != null) {
      final f = File('${folder.path}${Platform.pathSeparator}photo-$i.jpg');
      await f.writeAsBytes(p.bytes, flush: true);
      file = f.path;
      files.add(file);
    }
    kept.add({
      'field': p.field,
      'file': file,
      'path': p.path,
      'at': p.at.toUtc().toIso8601String(),
      if (p.lat != null) 'lat': p.lat,
      if (p.lng != null) 'lng': p.lng,
    });
  }
  return box.add(
    jobStepDoneKind,
    {
      'job_id': jobId,
      'step_id': stepId,
      'title': title,
      'values': values,
      'photos': kept,
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    },
    files: files,
  );
}

/// A photo of a Done saved offline is no longer on the phone (the item is refused with this).
const photoMissing = 'photo_missing';

/// How a Done kept on the phone is sent: the upload of each photo, the step's Done, and the stage moved
/// on. One seam, so a test can stand in for the bucket and the database.
class StepDoneSender {
  const StepDoneSender({required this.upload, required this.done, required this.moveOn});

  /// The sender of the app: the job-files bucket and the jobs repository.
  factory StepDoneSender.of(JobsRepository repo, JobPhotoStore store) => StepDoneSender(upload: store.upload, done: repo.stepDone, moveOn: repo.moveOnAfter);

  final Future<StoredPhoto> Function(String path, Uint8List jpeg, {double? lat, double? lng}) upload;
  final Future<void> Function(String stepId, {String? note, Map<String, dynamic>? values}) done;
  final Future<bool> Function(String jobId) moveOn;

  /// Sends one Done from the outbox: the photos first (each to the path it was given, keeping when and
  /// where it was taken), then job_step_done with them, then the stage moves on when it can. A missing
  /// network keeps it waiting (the error is rethrown as it came); the database's refusal marks it
  /// refused, with the reason shown on the step.
  Future<void> send(OutboxItem item) async {
    final p = item.payload;
    final stepId = '${p['step_id']}';
    final jobId = '${p['job_id']}';
    final values = <String, dynamic>{
      if (p['values'] is Map)
        for (final e in (p['values'] as Map).entries) '${e.key}': e.value,
    };
    final photos = p['photos'] is List ? p['photos'] as List : const [];
    for (final raw in photos) {
      if (raw is! Map) continue;
      final file = raw['file'];
      final path = raw['path'];
      if (file is! String || path is! String) continue;
      final f = File(file);
      if (!await f.exists()) throw StateError(photoMissing);
      final lat = raw['lat'] is num ? (raw['lat'] as num).toDouble() : null;
      final lng = raw['lng'] is num ? (raw['lng'] as num).toDouble() : null;
      try {
        await upload(path, await f.readAsBytes(), lat: lat, lng: lng);
      } catch (e) {
        // a second try after the photo went up the first time finds it there already
        if (isOfflineError(e) || !_alreadyThere(e)) rethrow;
      }
      final at = DateTime.tryParse('${raw['at']}') ?? item.createdAt;
      final key = '${raw['field']}';
      values[key] = [
        if (values[key] is List) ...values[key] as List,
        StoredPhoto(path: path, at: at, lat: lat, lng: lng).toJson(),
      ];
    }
    await done(stepId, note: p['note'] is String ? p['note'] as String : null, values: values);
    try {
      // when it was the stage's last required step, the stage closes now (there was no Undo bar)
      await moveOn(jobId);
    } catch (_) {
      // the Done went through; the stage closes from the job page
    }
    for (final file in item.files) {
      try {
        final f = File(file);
        final dir = f.parent;
        if (await f.exists()) await f.delete();
        if (await dir.exists() && (await dir.list().isEmpty)) await dir.delete();
      } catch (_) {
        // a file left behind takes a little room, nothing more
      }
    }
  }
}

bool _alreadyThere(Object e) {
  final t = e.toString();
  return t.contains('already exists') || t.contains('Duplicate') || t.contains('409');
}

/// Registers how a Done saved on the phone is sent, and sends what waits. Read by the job pages, the
/// stage pages and Outside work; the app's start should read it too, so waiting Dones go up before a
/// job page opens.
final jobStepOutboxProvider = Provider<Outbox>((ref) {
  final box = ref.watch(outboxProvider);
  box.register(jobStepDoneKind, (item) => StepDoneSender.of(ref.read(jobsRepositoryProvider), ref.read(jobPhotoStoreProvider)).send(item));
  unawaited(box.flush());
  return box;
});

/// The Dones waiting on this phone (and the ones the database refused), live as the outbox changes.
final jobOutboxItemsProvider = Provider<List<OutboxItem>>((ref) {
  final box = ref.watch(outboxProvider);
  void changed() => ref.invalidateSelf();
  box.waiting.addListener(changed);
  ref.onDispose(() => box.waiting.removeListener(changed));
  return [for (final i in box.waiting.value) if (i.kind == jobStepDoneKind) i];
});

/// The Dones waiting for one job, by step id.
Map<String, OutboxItem> outboxByStep(List<OutboxItem> items, String jobId) => {
      for (final i in items)
        if ('${i.payload['job_id']}' == jobId) '${i.payload['step_id']}': i,
    };
