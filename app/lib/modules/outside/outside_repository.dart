import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/data/live.dart';
import '../attendance/attendance_repository.dart';
import '../jobs/jobs_format.dart';
import 'outside_models.dart';

typedef _Rows = List<Map<String, dynamic>>;

_Rows _rows(Object? v) => v is List ? [for (final r in v) if (r is Map) Map<String, dynamic>.from(r)] : <Map<String, dynamic>>[];

/// A trip with its tasks, done and open, for the trip page.
class TripDetail {
  const TripDetail({required this.trip, required this.tasks});

  final Trip trip;
  final List<TripTask> tasks;

  int get doneCount => tasks.where((t) => t.done).length;
}

/// Everything Outside work asks of the database (docs/build-15.md 4.2): the open outside tasks
/// (outside_work), the other open tasks at the same place (outside_along), a trip planned (trip_plan)
/// and done (trip_done), and the trips with their tasks. Row security leaves out what the person may
/// not see; the functions check the rights.
class OutsideRepository {
  OutsideRepository(this._db);

  final SupabaseClient _db;

  /// The open outside tasks of [staffId], or of everyone the person may see when null.
  Future<List<OutsideTask>> work({String? staffId}) async {
    final rows = await _db.rpc('outside_work', params: {'p_staff': staffId});
    return [for (final r in _rows(rows)) OutsideTask.fromMap(r)];
  }

  /// The other open tasks at the same place as [taskId]: what to take along.
  Future<List<OutsideTask>> along(String taskId) async {
    final rows = await _db.rpc('outside_along', params: {'p_task': taskId});
    return [for (final r in _rows(rows)) if ('${r['task_id']}' != taskId) OutsideTask.fromMap(r)];
  }

  /// Plans a trip: the person who goes, the place, the day and the tasks (the ones of other people
  /// are given to that person for the trip). Returns the trip's id.
  Future<String?> plan(TripPlan p) async {
    final row = await _db.rpc('trip_plan', params: {
      'p_staff': p.staffId,
      'p_place_key': p.placeKey,
      'p_day': Ist.dateParam(p.day),
      'p_tasks': [for (final t in p.tasks) t.taskId],
    });
    if (row is Map && row['id'] != null) return '${row['id']}';
    if (row is List && row.isNotEmpty && row.first is Map) return '${(row.first as Map)['id']}';
    return null;
  }

  /// The trip is over; tasks not finished stay on their owners' lists with their own dates.
  Future<void> done(String tripId) async {
    await _db.rpc('trip_done', params: {'p_trip': tripId});
  }

  /// The trips of the last two weeks and ahead that are not done, the soonest first, with their tasks.
  Future<List<Trip>> trips({required DateTime today}) async {
    final rows = _rows(await _db.from('trips').select().gte('day', Ist.dateParam(today.subtract(const Duration(days: 14)))).order('day', ascending: true));
    final trips = [for (final r in rows) Trip.fromMap(r)]..removeWhere((t) => !t.open);
    if (trips.isEmpty) return trips;
    final links = _rows(await _db.from('trip_tasks').select('trip_id, task_id').inFilter('trip_id', [for (final t in trips) t.id]));
    final byTrip = <String, List<String>>{};
    for (final l in links) {
      byTrip.putIfAbsent('${l['trip_id']}', () => []).add('${l['task_id']}');
    }
    return [for (final t in trips) t.withTasks(byTrip[t.id] ?? const [])];
  }

  /// One trip with every task on it, done or open, the customer and job of each, and what the open
  /// ones need from [work] (the outside_work rows of the trip's person).
  Future<TripDetail?> trip(String id) async {
    final row = await _db.from('trips').select().eq('id', id).maybeSingle();
    if (row == null) return null;
    final trip = Trip.fromMap(Map<String, dynamic>.from(row));
    final links = _rows(await _db.from('trip_tasks').select('task_id').eq('trip_id', id));
    final ids = [for (final l in links) '${l['task_id']}'];
    if (ids.isEmpty) return TripDetail(trip: trip, tasks: const []);
    final reads = await Future.wait<Object?>([
      _db.from('tasks').select('id, title, status, job_id, ref_table, ref_id, owner_id, done_at').inFilter('id', ids),
      _optionalWork(trip.staffId),
    ]);
    final tasks = _rows(reads[0]);
    final work = {for (final w in reads[1] as List<OutsideTask>) w.taskId: w};
    final jobIds = {for (final t in tasks) if (t['job_id'] is String) t['job_id'] as String};
    final jobs = <String, Map<String, dynamic>>{};
    if (jobIds.isNotEmpty) {
      for (final j in _rows(await _db.from('job_list').select('id, job_no, customer_name').inFilter('id', jobIds.toList()))) {
        jobs['${j['id']}'] = j;
      }
    }
    final list = [
      for (final t in tasks)
        TripTask.fromMap(
          t,
          customer: jobs['${t['job_id']}']?['customer_name'] as String?,
          jobNo: jobs['${t['job_id']}']?['job_no'] as String?,
          row: work['${t['id']}'],
        ),
    ]..sort((a, b) => a.done == b.done ? (a.customer ?? '').compareTo(b.customer ?? '') : (a.done ? 1 : -1));
    return TripDetail(trip: trip.withTasks(ids), tasks: list);
  }

  Future<List<OutsideTask>> _optionalWork(String staffId) async {
    try {
      return await work(staffId: staffId);
    } catch (_) {
      return const <OutsideTask>[];
    }
  }
}

final outsideRepositoryProvider = Provider<OutsideRepository>((ref) => OutsideRepository(Supabase.instance.client));

/// The tables whose changes move outside work: a task done or given, a step done, a trip's tasks.
const outsideLiveTables = {'tasks', 'job_steps', 'jobs', 'timeline'};

/// The open outside tasks of one person (their id), or of everyone the person may see (null), live.
final outsideWorkProvider = FutureProvider.autoDispose.family<List<OutsideTask>, String?>((ref, staffId) async {
  watchLive(ref, outsideLiveTables);
  await ref.watch(meProvider.future);
  return ref.watch(outsideRepositoryProvider).work(staffId: staffId);
});

/// The open trips, live.
final tripsProvider = FutureProvider.autoDispose<List<Trip>>((ref) async {
  watchLive(ref, outsideLiveTables);
  await ref.watch(meProvider.future);
  return ref.watch(outsideRepositoryProvider).trips(today: Ist.dayOf(DateTime.now().toUtc()));
});

/// One trip with its tasks, live.
final tripDetailProvider = FutureProvider.autoDispose.family<TripDetail?, String>((ref, id) async {
  watchLive(ref, outsideLiveTables);
  await ref.watch(meProvider.future);
  return ref.watch(outsideRepositoryProvider).trip(id);
});

/// The other open tasks at the same place as a task: the "take along" hint.
final outsideAlongProvider = FutureProvider.autoDispose.family<List<OutsideTask>, String>((ref, taskId) async {
  watchLive(ref, {'tasks'});
  await ref.watch(meProvider.future);
  return ref.watch(outsideRepositoryProvider).along(taskId);
});

/// After a trip is planned or done, or a task given: the lists read again.
void reloadOutside(ProviderContainer container) {
  container.invalidate(outsideWorkProvider);
  container.invalidate(tripsProvider);
  container.invalidate(tripDetailProvider);
  container.invalidate(outsideAlongProvider);
}
