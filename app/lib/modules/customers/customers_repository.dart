import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/data/live.dart';
import '../attendance/attendance_repository.dart';
import 'customers_models.dart';

/// Customers read from the database: the list from `customer_list`, the page from the view, the lead, the
/// `customers` row, `job_list`, `documents`, `job_money`, `service_tickets`, the referred leads and
/// `customer_referrals`. Nothing here changes anything: the customer page reads, and its buttons call or open.
class CustomersRepository {
  CustomersRepository(this._db);

  final SupabaseClient _db;

  static const _jobCols = 'id, job_no, lead_id, customer_id, stage, stage_label, state, system_kw, installed_kw, pay_way, discom, '
      'booked_at, stage_since, next_step_title';

  /// Every customer the person may see, the newest first.
  Future<List<CustomerRow>> list() async {
    final rows = await _db.from('customer_list').select().order('won_at', ascending: false);
    return [for (final r in rows) CustomerRow.fromMap(r)];
  }

  /// One part of the page, or [empty] when row security or a missing piece keeps it out (the rest still shows).
  Future<T> _part<T>(Future<T> Function() read, T empty) async {
    try {
      return await read();
    } catch (_) {
      return empty;
    }
  }

  /// The customer page of the won lead [leadId].
  Future<CustomerPage> page(String leadId) async {
    final first = await Future.wait<Object?>([
      _db.from('customer_list').select().eq('lead_id', leadId).maybeSingle(),
      _part<Map<String, dynamic>?>(() => _db.from('leads').select().eq('id', leadId).maybeSingle(), null),
      _part<List<Map<String, dynamic>>>(() => _db.from('job_list').select(_jobCols).eq('lead_id', leadId).order('booked_at'), const []),
    ]);
    final rowMap = first[0] as Map<String, dynamic>?;
    final lead = first[1] as Map<String, dynamic>?;
    final jobs = [for (final j in first[2] as List<Map<String, dynamic>>) CustomerJob.fromMap(j)];
    final jobIds = [for (final j in jobs) j.id];
    final customerId = (lead?['customer_id'] as String?) ?? jobs.map((j) => j.customerId).whereType<String>().firstOrNull;

    final noRows = <Map<String, dynamic>>[];
    final second = await Future.wait<Object?>([
      customerId == null ? Future.value(null) : _part<Map<String, dynamic>?>(() => _db.from('customers').select().eq('id', customerId).maybeSingle(), null),
      jobIds.isEmpty
          ? Future.value(null)
          : _part<List<Map<String, dynamic>>?>(
              () => _db.from('documents').select('id, job_id, kind, label, folder, required, status').inFilter('job_id', jobIds).order('kind'),
              null,
            ),
      jobIds.isEmpty ? Future.value(null) : _part<List<Map<String, dynamic>>?>(() => _db.from('job_money').select().inFilter('job_id', jobIds), null),
      jobIds.isEmpty
          ? Future.value(noRows)
          : _part<List<Map<String, dynamic>>>(
              () => _db
                  .from('service_tickets')
                  .select('id, ticket_no, job_id, kind, category, description, status, opened_at, due_at, closed_at, owner_id, resolution')
                  .inFilter('job_id', jobIds)
                  .order('opened_at', ascending: false),
              noRows,
            ),
      customerId == null
          ? Future.value(noRows)
          : _part<List<Map<String, dynamic>>>(
              () => _db
                  .from('leads')
                  .select('id, name, area, stage, status, created_at, won_at')
                  .eq('referrer_customer_id', customerId)
                  .order('created_at', ascending: false),
              noRows,
            ),
      customerId == null
          ? Future.value(null)
          : _part<Map<String, dynamic>?>(() => _db.from('customer_referrals').select('leads, won').eq('customer_id', customerId).maybeSingle(), null),
    ]);
    final docs = second[1] as List<Map<String, dynamic>>?;
    final money = second[2] as List<Map<String, dynamic>>?;
    final counts = second[5] as Map<String, dynamic>?;
    final row = rowMap == null ? null : CustomerRow.fromMap(rowMap);
    return CustomerPage(
      leadId: leadId,
      row: row,
      lead: lead,
      customer: second[0] as Map<String, dynamic>?,
      jobs: jobs,
      documents: [for (final d in docs ?? noRows) CustomerDocument.fromMap(d)],
      documentsShown: docs != null && docs.isNotEmpty,
      money: [for (final m in money ?? noRows) CustomerMoney.fromMap(m)],
      moneyShown: money != null && money.isNotEmpty,
      tickets: [for (final t in second[3] as List<Map<String, dynamic>>) CustomerTicket.fromMap(t)],
      referrals: [for (final r in second[4] as List<Map<String, dynamic>>) CustomerReferral.fromMap(r)],
      referredCount: counts?['leads'] is num ? (counts!['leads'] as num).toInt() : row?.referredLeads,
      referredWon: counts?['won'] is num ? (counts!['won'] as num).toInt() : null,
    );
  }

  /// Plain words for what stopped the list or the page.
  static String explain(Object error) {
    if (error is PostgrestException) {
      if (error.code == '42P01' || error.message.contains('customer_list')) return 'The customers list is not on the server yet. Update the database, then try again.';
      if (error.message == 'not_allowed' || error.code == '42501') return 'This is not open to you.';
    }
    return 'The customers did not load. Check the network and pull to try again.';
  }
}

final customersRepositoryProvider = Provider<CustomersRepository>((ref) => CustomersRepository(Supabase.instance.client));

/// Every customer the person may see, live: a won lead, a job moving on, money or a ticket shows at once.
final customerListProvider = FutureProvider<List<CustomerRow>>((ref) async {
  watchLive(ref, {'leads', 'jobs', 'payment_steps', 'collections', 'service_tickets'}, where: (c) => c.table != 'leads' || c['status'] == 'won');
  await ref.watch(meProvider.future);
  return ref.watch(customersRepositoryProvider).list();
});

/// One customer's page, live on the customer's lead, its jobs and what hangs on them.
final customerPageProvider = FutureProvider.family<CustomerPage, String>((ref, leadId) async {
  var jobIds = const <String>{};
  watchLive(
    ref,
    {'leads', 'jobs', 'documents', 'payment_steps', 'collections', 'service_tickets'},
    where: (c) => switch (c.table) {
      'leads' => c['id'] == leadId || c['referrer_customer_id'] != null,
      'jobs' => c['lead_id'] == leadId,
      _ => jobIds.contains(c['job_id']),
    },
  );
  await ref.watch(meProvider.future);
  final page = await ref.watch(customersRepositoryProvider).page(leadId);
  jobIds = {for (final j in page.jobs) j.id};
  return page;
});
