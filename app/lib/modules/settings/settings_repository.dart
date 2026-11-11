import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/data/live.dart';
import '../attendance/attendance_repository.dart';
import 'settings_models.dart';

/// The settings pages ask the database through these: the `settings` rows are read as they are (everyone in the
/// team reads them), and every change goes through settings_update or office_set (`settings.edit`), which check
/// the values and keep what the patch does not name.
class SettingsRepository {
  SettingsRepository(this._db);

  final SupabaseClient _db;

  /// One settings row's value (`crm`, `attendance`, `company`, `operations`), or an empty map.
  Future<Map<String, dynamic>> read(String key) async {
    final row = await _db.from('settings').select('value').eq('key', key).maybeSingle();
    final value = row?['value'];
    return value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
  }

  /// Merges the top-level keys of [patch] into the setting [key]. Returns the new value.
  Future<Map<String, dynamic>> update(String key, Map<String, dynamic> patch) async {
    final res = await _db.rpc('settings_update', params: {'p_key': key, 'p_patch': patch});
    return res is Map ? Map<String, dynamic>.from(res) : <String, dynamic>{};
  }

  /// The office pin: where, how far around it counts as the office (50 to 1000 m) and its name.
  Future<void> setOffice({required double lat, required double lng, required int radiusM, required String name}) async {
    await _db.rpc('office_set', params: {'p_lat': lat, 'p_lng': lng, 'p_radius_m': radiusM, 'p_name': name.trim()});
  }

  /// Plain words for what went wrong. `invalid_value` names the setting in its detail.
  static String explain(Object error) {
    if (error is PostgrestException) {
      final detail = error.details?.toString() ?? '';
      return switch (error.message) {
        'not_allowed' => 'Only someone with Settings changes this.',
        'invalid_value' => invalidWords(detail),
        'unknown_setting' => 'Arka does not know that setting. Refresh and try again.',
        'radius_invalid' => 'Give a radius from 50 to 1000 metres.',
        'name_required' => 'Give the office a name, such as Office, Sanjay Place.',
        'not_staff' => 'Pick someone who is in the team.',
        _ => 'That did not go through. Try again.',
      };
    }
    if (error is TimeoutException) return 'The phone could not find its place in time. Step near a window or outside and try again.';
    if (error.toString().contains('location_required')) return 'The phone did not give its location. Turn location on and allow it for Arka.';
    return 'That did not go through. Check the network and try again.';
  }

  /// Which value was refused, in words, from the key settings_update names.
  static String invalidWords(String detail) {
    final key = detail.trim();
    final top = key.split('.').first;
    return switch (top) {
      'cadences' => 'Check the follow-up days: each one after the one before, and within what Arka allows.',
      'limits' => 'Check the tries a day, the time between them and the quiet hours.',
      'sla' => 'Check the response times.',
      'calls' => 'Check the talk line and the redial minutes.',
      'quote_valid_days' => 'Check how many days a quote is valid.',
      'whatsapp' => 'Check the message: at most $maxTemplateLength letters.',
      'default_telecaller' => 'Pick someone who takes new leads.',
      'name' || 'address' || 'phone' || 'email' || 'gstin' => 'Check the company details.',
      _ => 'One of the values is outside what Arka allows. Check it and try again.',
    };
  }
}

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) => SettingsRepository(Supabase.instance.client));

/// One settings row's value, live: a change saved on any device reaches every open page.
final settingValueProvider = FutureProvider.family<Map<String, dynamic>, String>((ref, key) async {
  watchLive(ref, {'settings'}, where: (c) => c['key'] == key);
  await ref.watch(meProvider.future);
  return ref.watch(settingsRepositoryProvider).read(key);
});

/// The sales settings with their defaults.
final salesSettingsProvider = FutureProvider<SalesSettings>((ref) async => SalesSettings(await ref.watch(settingValueProvider('crm').future)));

/// The company details for receipts.
final companyProvider = FutureProvider<CompanyDetails>((ref) async => CompanyDetails.fromSettings(await ref.watch(settingValueProvider('company').future)));

/// Every settings value read again (after a change on this device; other devices hear it live).
void refreshSettings(ProviderContainer container) {
  container.invalidate(settingValueProvider);
  container.invalidate(rulesProvider);
}
