import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/data/live.dart';
import '../attendance/attendance_repository.dart';
import 'drive.dart';
import 'office_hours.dart';
import 'places.dart';
import 'settings_models.dart';

/// The settings pages ask the database through these: the `settings` rows are read as they are (everyone in the
/// team reads them), and every change goes through settings_update or office_set (`settings.edit`), which check
/// the values and keep what the patch does not name. Build 15 adds the holidays (rows of `holidays`, which every
/// working-day rule reads, written under that table's own Settings policy), the places Arka names location stops
/// from (`places`, `place_save`) and the Drive connection test (the `drive` server function).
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

  // ----- holidays

  /// Every holiday on the list, in date order.
  Future<List<Holiday>> holidays() async {
    final rows = await _db.from('holidays').select('day, name').order('day');
    final out = <Holiday>[];
    for (final r in rows) {
      final h = Holiday.tryFrom(r);
      if (h != null) out.add(h);
    }
    return out;
  }

  /// Puts [day] on the list as a holiday called [name].
  Future<void> addHoliday(DateTime day, String name) async {
    await _db.from('holidays').insert({'day': holidayIso(day), 'name': name.trim()});
  }

  /// Takes [day] off the list. Row security lets only Settings delete, and says nothing otherwise, so a delete
  /// that took no row is answered as not allowed.
  Future<void> removeHoliday(DateTime day) async {
    final gone = await _db.from('holidays').delete().eq('day', holidayIso(day)).select('day');
    if (gone.isEmpty) throw PostgrestException(message: 'not_allowed');
  }

  // ----- places

  /// The places Arka knows (the office, the DISCOM offices, bank branches and others), the ones taken off too.
  Future<List<Place>> places() async {
    final rows = await _db.from('places').select('id, kind, name, lat, lng, radius_m, active').order('name');
    return [for (final r in rows) Place.fromMap(r)];
  }

  /// Adds a place ([id] null) or changes one; [active] false takes it off the list. Returns it as saved.
  Future<Place> savePlace({String? id, required String kind, required String name, required double lat, required double lng, required int radiusM, bool active = true}) async {
    final row = await _db.rpc('place_save', params: {
      'p_place': id,
      'p_kind': kind,
      'p_name': name.trim(),
      'p_lat': lat,
      'p_lng': lng,
      'p_radius_m': radiusM,
      'p_active': active,
    });
    return Place.fromMap(Map<String, dynamic>.from(row as Map));
  }

  // ----- the Drive connection

  /// Whether the Drive connection's secrets are set (the server function only says yes or no, never a value).
  Future<DriveStatus> driveStatus() async {
    final res = await _db.functions.invoke('drive', body: {'action': 'status'});
    return DriveStatus.fromResponse(res.data);
  }

  /// Uploads a small text file to the Drive folder and returns its link (`settings.edit`).
  Future<DriveTest> driveTest() async {
    final res = await _db.functions.invoke('drive', body: {'action': 'test'});
    return DriveTest.fromResponse(res.data, at: DateTime.now());
  }

  /// Plain words for what went wrong. `invalid_value` names the setting in its detail.
  static String explain(Object error) {
    if (error is FunctionException) return driveErrorWords(error.details, status: error.status);
    if (error is PostgrestException) {
      final detail = error.details?.toString() ?? '';
      if (error.code == '23505') return 'That day is already on the list.';
      if (error.code == '42501') return 'Only someone with Settings changes this.';
      return switch (error.message) {
        'not_allowed' => 'Only someone with Settings changes this.',
        'invalid_value' => invalidWords(detail),
        'unknown_setting' => 'Arka does not know that setting. Refresh and try again.',
        'radius_invalid' => 'Give a radius from 50 to 1000 metres.',
        'name_required' => 'Give it a name, such as Office, Sanjay Place.',
        'not_staff' => 'Pick someone who is in the team.',
        'not_found' => 'This is no longer there. Refresh and try again.',
        'kind_invalid' || 'unknown_kind' => 'Pick what kind of place it is: the office, a DISCOM office, a bank branch or another place.',
        'location_invalid' || 'pin_required' => 'Set the pin first: Set to where I am now, or paste it from Maps.',
        'name_taken' => 'Another place already has this name. Give this one its own.',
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
      'rating' => 'Check the rating numbers and the time a Hot lead may go without a touch.',
      'calls' => 'Check the talk line and the redial minutes.',
      'quote_valid_days' => 'Check how many days a quote is valid.',
      'whatsapp' => 'Check the message: at most $maxTemplateLength letters.',
      'default_telecaller' => 'Pick someone who takes new leads.',
      'name' || 'address' || 'phone' || 'email' || 'gstin' => 'Check the company details.',
      'office_start' || 'office_end' => 'The office closes after it opens. Check the two times.',
      'grace_minutes' => 'Check the minutes of grace after the office opens.',
      'late_counts_minutes' => 'Check how much a late check-in counts.',
      'weekly_off' => 'Check the days off: at least one working day in the week.',
      'notice_after_late_days' || 'alert_after_late_days' => 'The alert comes on the same late day as the notice or after it.',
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

/// The sales settings with their defaults, and the length of the office day for the limits in office time.
final salesSettingsProvider = FutureProvider<SalesSettings>((ref) async {
  final crm = await ref.watch(settingValueProvider('crm').future);
  var day = 540;
  try {
    final rules = await ref.watch(rulesProvider.future);
    day = rules.officeEndMinutes - rules.officeStartMinutes;
  } catch (_) {
    // the office hours only make the words nicer; one working day is 9 hours by default
  }
  return SalesSettings(crm, officeDayMinutes: day > 0 ? day : 540);
});

/// The office hours, the late rule and the days off (`settings.attendance`), live.
final attendanceSettingsProvider = FutureProvider<AttendanceSettings>((ref) async => AttendanceSettings(await ref.watch(settingValueProvider('attendance').future)));

/// The company details for receipts.
final companyProvider = FutureProvider<CompanyDetails>((ref) async => CompanyDetails.fromSettings(await ref.watch(settingValueProvider('company').future)));

/// The holidays. `holidays` is not in the live feed (liveTables), so another device's change arrives with the
/// next resync (the app back in front, a reconnect, a pull); a change here reads again at once.
final holidaysProvider = FutureProvider<List<Holiday>>((ref) async {
  watchLive(ref, {'holidays'});
  await ref.watch(meProvider.future);
  return ref.watch(settingsRepositoryProvider).holidays();
});

/// The places Arka knows. `places` is not in the live feed either: it reloads on a resync and after a change here.
final placesProvider = FutureProvider<List<Place>>((ref) async {
  watchLive(ref, {'places'});
  await ref.watch(meProvider.future);
  return ref.watch(settingsRepositoryProvider).places();
});

/// Whether the Drive connection is set up. Asked when the page opens and on a pull or a resync.
final driveStatusProvider = FutureProvider.autoDispose<DriveStatus>((ref) async {
  watchLive(ref, const {});
  await ref.watch(meProvider.future);
  return ref.watch(settingsRepositoryProvider).driveStatus();
});

/// Every settings value read again (after a change on this device; other devices hear it live).
void refreshSettings(ProviderContainer container) {
  container.invalidate(settingValueProvider);
  container.invalidate(rulesProvider);
}
