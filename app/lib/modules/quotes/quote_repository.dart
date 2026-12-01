import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/data/live.dart';
import '../attendance/attendance_repository.dart' show meProvider;
import '../leads/leads_models.dart' show QuoteRow, RequirementLine, readText;
import '../leads/leads_repository.dart';
import '../settings/settings_models.dart' show CompanyDetails;
import 'quote_models.dart';

/// The quote maker's database calls (Build 17; supabase/SCHEMA.md, "Build 17"): the product list and its kits,
/// Settings, Quote Maker, an option saved (requirement_save), its quote made (quote_issue), Finish later and the
/// due times, and the PDF kept with the quote.
class QuoteRepository {
  QuoteRepository(this._db);

  final SupabaseClient _db;

  Future<ProductList> productList() async {
    final r = await Future.wait<List<Map<String, dynamic>>>([
      _db.from('product_brands').select().order('position'),
      _db.from('products').select().order('position'),
      _db.from('quote_kits').select().order('position'),
    ]);
    return ProductList(
      brands: [for (final m in r[0]) ProductBrand.fromMap(m)],
      products: [for (final m in r[1]) Product.fromMap(m)],
      kits: [for (final m in r[2]) QuoteKit.fromMap(m)],
    );
  }

  Future<QuoteSettings> settings() async {
    final row = await _db.from('settings').select('value').eq('key', 'quote').maybeSingle();
    final v = row?['value'];
    return QuoteSettings.fromMap(v is Map ? Map<String, dynamic>.from(v) : null);
  }

  Future<({QuoteDue due, int validDays, CompanyDetails company})> salesBits() async {
    final rows = await _db.from('settings').select('key, value').inFilter('key', ['crm', 'company']);
    Map<String, dynamic> of(String k) {
      for (final r in rows) {
        if (r['key'] == k && r['value'] is Map) return Map<String, dynamic>.from(r['value'] as Map);
      }
      return const {};
    }

    final crm = of('crm');
    return (
      due: QuoteDue.fromCrm(crm),
      validDays: (crm['quote_valid_days'] as num?)?.toInt() ?? 15,
      company: CompanyDetails.fromSettings(of('company')),
    );
  }

  /// The executive's name and phone, for the PDF and the message.
  Future<({String name, String? phone})?> staffContact(String? id) async {
    if (id == null) return null;
    final row = await _db.from('staff').select('name, phone').eq('id', id).maybeSingle();
    if (row == null) return null;
    return (name: readText(row['name']) ?? '', phone: readText(row['phone']));
  }

  /// The phones of the team, for the contact on a quote (note 118).
  Future<Map<String, String?>> staffPhones() async {
    final rows = await _db.from('staff').select('id, phone').eq('active', true);
    return {for (final r in rows) r['id'] as String: readText(r['phone'])};
  }

  Future<List<TypedPart>> typedParts({int days = 7}) async {
    final rows = await _db.rpc('product_typed_list', params: {'p_days': days});
    return [for (final r in rows as List) TypedPart.fromMap(Map<String, dynamic>.from(r as Map))];
  }

  /// The due times each choice gives now (quote_due_times): today, tomorrow, his default, the office's by hours.
  Future<Map<String, dynamic>> dueTimes() async {
    final r = await _db.rpc('quote_due_times');
    return r is Map ? Map<String, dynamic>.from(r) : const {};
  }

  Future<Map<String, dynamic>> _call(String fn, Map<String, dynamic> params) async {
    final r = await _db.rpc(fn, params: params);
    if (r is Map) return Map<String, dynamic>.from(r);
    if (r is List && r.isNotEmpty && r.first is Map) return Map<String, dynamic>.from(r.first as Map);
    return const {};
  }

  // ------------------------------------------------------------------ the product list (products.edit)
  Future<ProductBrand> brandSave(String? id, Map<String, dynamic> data) async =>
      ProductBrand.fromMap(await _call('product_brand_save', {'p_brand': id, 'p_data': data}));

  Future<Product> productSave(String? id, Map<String, dynamic> data) async =>
      Product.fromMap(await _call('product_save', {'p_product': id, 'p_data': data}));

  Future<Map<String, dynamic>> productsAdd(List<Map<String, dynamic>> rows) async {
    final r = await _db.rpc('products_add', params: {'p_rows': rows});
    return r is Map ? Map<String, dynamic>.from(r) : const {};
  }

  Future<void> retire(String kind, String id, {bool retired = true}) =>
      _db.rpc('product_retire', params: {'p_kind': kind, 'p_id': id, 'p_retired': retired});

  Future<void> makeDefault(String kind, String id) => _db.rpc('product_default', params: {'p_kind': kind, 'p_id': id});

  Future<QuoteKit> kitSave(String? id, Map<String, dynamic> data) async =>
      QuoteKit.fromMap(await _call('quote_kit_save', {'p_kit': id, 'p_data': data}));

  Future<void> aliasSet(String category, String typed, String state, {String? product}) =>
      _db.rpc('product_alias_set', params: {'p_category': category, 'p_typed': typed, 'p_state': state, 'p_product': product});

  Future<Map<String, dynamic>> settingsUpdate(String key, Map<String, dynamic> patch) async {
    final r = await _db.rpc('settings_update', params: {'p_key': key, 'p_patch': patch});
    return r is Map ? Map<String, dynamic>.from(r) : const {};
  }

  // ------------------------------------------------------------------ an option and its quote
  /// Saves both halves of an option (requirement_save): a new one when [line] is null ([copyOf] starts it from
  /// another option). [how]: visit, call, whatsapp or office.
  Future<RequirementLine> saveOption(String lead, Map<String, dynamic> data, {String? line, String how = 'office', String? copyOf}) async {
    final r = await _call('requirement_save', {
      'p_lead': lead,
      'p_line': line,
      'p_data': {...data, if (copyOf != null) 'copy_of': copyOf},
      'p_how': how,
    });
    return RequirementLine.fromMap(r);
  }

  /// The quote of an option, numbered and ready for its PDF (quote_issue).
  Future<QuoteRow> issue(String line, {String? note}) async =>
      QuoteRow.fromMap(await _call('quote_issue', {'p_line': line, 'p_data': {if (note != null) 'note': note}}));

  Future<QuoteRow> markSent(String quote, {String how = 'whatsapp'}) async =>
      QuoteRow.fromMap(await _call('quote_mark_sent', {'p_quote': quote, 'p_how': how}));

  /// Takes an option out of the quote file (quote_option_remove, note 106): never sent, it goes with its draft;
  /// sent, it is withdrawn with [reason], and the quote stays on record, closed. A booked option cannot go.
  Future<Map<String, dynamic>> removeOption(String line, {String? reason}) =>
      _call('quote_option_remove', {'p_line': line, 'p_reason': reason});

  /// Finish later: [who] me (with [dueAt]) or office (with [dueHours], a note, who sends).
  Future<Map<String, dynamic>> finishLater(String lead, Map<String, dynamic> data) => _call('quote_finish_later', {'p_lead': lead, 'p_data': data});

  /// The PDF kept with the quote: uploaded to the lead's quotes folder, then pointed to (quote_attach).
  Future<void> keepPdf(String lead, String quote, String fileName, Uint8List bytes) async {
    final safe = fileName.replaceAll(RegExp(r'[^A-Za-z0-9 ,.\-]+'), ' ').replaceAll(RegExp(r'\s+'), '_');
    final path = '$lead/quotes/${DateTime.now().millisecondsSinceEpoch}_$safe';
    await _db.storage.from('lead-files').uploadBinary(path, bytes, fileOptions: const FileOptions(contentType: 'application/pdf', upsert: true));
    await _db.rpc('quote_attach', params: {'p_quote': quote, 'p_path': path});
  }

  /// The words people see for the quote maker's error codes; the leads module's words for the rest.
  static String explain(Object error) {
    if (error is PostgrestException) {
      final m = error.message;
      if (m.contains('quote_incomplete')) {
        final what = (error.details?.toString() ?? '').split(',').where((s) => s.trim().isNotEmpty).toList();
        return what.isEmpty ? 'The quote is not ready for its PDF yet.' : 'Still to fill before the PDF: ${what.join(', ')}.';
      }
      for (final e in _words.entries) {
        if (m.contains(e.key)) return e.value;
      }
    }
    return LeadsRepository.explain(error);
  }

  static const _words = {
    'name_taken': 'That name is in the list already.',
    'name_required': 'Give the make its name.',
    'label_required': 'Give the model its words, or its size.',
    'date_in_past': 'That time has passed. Pick a later one.',
    'quote_booked': 'This option is booked: the job stands on it, so it stays.',
  };
}

final quoteRepositoryProvider = Provider<QuoteRepository>((ref) => QuoteRepository(Supabase.instance.client));

/// The product list with its kits, live: a make or model added on any PC shows at once.
final productListProvider = FutureProvider<ProductList>((ref) async {
  watchLive(ref, {'product_brands', 'products', 'quote_kits'});
  await ref.watch(meProvider.future);
  return ref.watch(quoteRepositoryProvider).productList();
});

final quoteSettingsProvider = FutureProvider<QuoteSettings>((ref) async {
  watchLive(ref, {'settings'});
  await ref.watch(meProvider.future);
  return ref.watch(quoteRepositoryProvider).settings();
});

final quoteSalesBitsProvider = FutureProvider<({QuoteDue due, int validDays, CompanyDetails company})>((ref) async {
  watchLive(ref, {'settings'});
  await ref.watch(meProvider.future);
  return ref.watch(quoteRepositoryProvider).salesBits();
});

final typedPartsProvider = FutureProvider.autoDispose<List<TypedPart>>((ref) async {
  watchLive(ref, {'requirement_lines', 'product_aliases'});
  await ref.watch(meProvider.future);
  return ref.watch(quoteRepositoryProvider).typedParts();
});

/// The due times the choices give, read when a sheet opens (they move with the clock).
final quoteDueTimesProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) => ref.watch(quoteRepositoryProvider).dueTimes());

final staffContactProvider = FutureProvider.autoDispose.family<({String name, String? phone})?, String?>((ref, id) async {
  watchLive(ref, {'staff'});
  return ref.watch(quoteRepositoryProvider).staffContact(id);
});

/// The team's phones, for the contact picker on a quote.
final staffPhonesProvider = FutureProvider<Map<String, String?>>((ref) async {
  watchLive(ref, {'staff'});
  return ref.watch(quoteRepositoryProvider).staffPhones();
});
