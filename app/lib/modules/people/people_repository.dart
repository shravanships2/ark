import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../attendance/attendance_repository.dart';

/// One person in the team, as People shows them.
class Person {
  const Person({
    required this.id,
    required this.name,
    required this.phone,
    required this.roles,
    required this.tracked,
    required this.active,
    required this.hasLogin,
  });

  factory Person.fromMap(Map<String, dynamic> m) {
    final roles = <String>[];
    final links = m['staff_roles'];
    if (links is List) {
      for (final link in links) {
        final role = link is Map ? link['roles'] : null;
        if (role is Map && role['name'] is String) roles.add(role['name'] as String);
      }
    }
    return Person(
      id: m['id'] as String,
      name: m['name'] as String,
      phone: m['phone'] as String?,
      roles: roles,
      tracked: m['tracked'] as bool? ?? true,
      active: m['active'] as bool? ?? true,
      hasLogin: m['auth_user_id'] != null,
    );
  }

  final String id;
  final String name;
  final String? phone;
  final List<String> roles;
  final bool tracked;
  final bool active;
  final bool hasLogin;
}

/// A forgotten-password request waiting for Shravan.
class PasswordRequest {
  const PasswordRequest({required this.staffId, required this.name});

  final String staffId;
  final String name;
}

/// People and logins. Logins are made and changed by the staff-admin server function, which checks
/// that the caller manages people; the app never holds the server key.
class PeopleRepository {
  PeopleRepository(this._db);

  final SupabaseClient _db;

  Future<List<Person>> all() async {
    final rows = await _db
        .from('staff')
        .select('id, name, phone, tracked, active, auth_user_id, staff_roles(roles(name))')
        .order('name');
    return [for (final r in rows) Person.fromMap(r)];
  }

  Future<Set<String>> rightsOf(String staffId) async {
    final rows = await _db.from('staff_roles').select('roles(rights)').eq('staff_id', staffId);
    final out = <String>{};
    for (final r in rows) {
      final role = r['roles'];
      final rights = role is Map ? role['rights'] : null;
      if (rights is List) {
        for (final right in rights) {
          if (right is String) out.add(right);
        }
      }
    }
    return out;
  }

  Future<void> setPhone(String staffId, String phone) async {
    await _db.from('staff').update({'phone': phone}).eq('id', staffId);
  }

  /// create_login, set_password, turn_off or turn_on. Returns the new password when one was made.
  Future<String?> loginAction(String action, String staffId) async {
    final res = await _db.functions.invoke('staff-admin', body: {'action': action, 'staff_id': staffId});
    final data = res.data;
    return data is Map && data['password'] is String ? data['password'] as String : null;
  }

  Future<List<PasswordRequest>> passwordRequests() async {
    final rows = await _db
        .from('notifications')
        .select('ref_id, title')
        .eq('kind', 'password_reset')
        .isFilter('read_at', null)
        .order('created_at', ascending: false);
    const tail = ' forgot the password';
    final seen = <String>{};
    final out = <PasswordRequest>[];
    for (final r in rows) {
      final id = r['ref_id'] as String?;
      final title = r['title'] as String? ?? '';
      if (id == null || !seen.add(id)) continue;
      out.add(PasswordRequest(staffId: id, name: title.endsWith(tail) ? title.substring(0, title.length - tail.length) : title));
    }
    return out;
  }

  /// From the login screen, before anyone is logged in.
  Future<void> askPasswordReset(String phone) async {
    await _db.rpc('ask_password_reset', params: {'p_phone': phone});
  }

  /// Plain words for what went wrong.
  static String explain(Object error) {
    if (error is FunctionException) {
      final details = error.details;
      final code = details is Map ? details['error'] : null;
      switch (code) {
        case 'not_allowed':
          return 'Only Shravan (CEO) can change logins.';
        case 'phone_missing':
          return 'Add a phone number first.';
        case 'login_exists':
          return 'This person already has a login.';
        case 'no_login_yet':
          return 'This person has no login yet. Make one first.';
        case 'not_your_own':
          return 'You cannot turn off your own login.';
        case 'login_not_made':
          return 'The login was not made. This number may already have a login.';
      }
      return 'That did not go through. Try again.';
    }
    if (error is PostgrestException) {
      if (error.code == '23505') return 'This number already belongs to someone in the team.';
      if (error.message.contains('staff_phone_is_mobile')) return 'Enter a 10-digit mobile number.';
    }
    return 'That did not go through. Check the network and try again.';
  }
}

final peopleRepositoryProvider = Provider<PeopleRepository>((ref) => PeopleRepository(Supabase.instance.client));

final myRightsProvider = FutureProvider<Set<String>>((ref) async {
  final me = await ref.watch(meProvider.future);
  return ref.watch(peopleRepositoryProvider).rightsOf(me.id);
});

final peopleProvider = FutureProvider<List<Person>>((ref) async {
  await ref.watch(meProvider.future);
  return ref.watch(peopleRepositoryProvider).all();
});

final passwordRequestsProvider = FutureProvider<List<PasswordRequest>>((ref) async {
  await ref.watch(meProvider.future);
  return ref.watch(peopleRepositoryProvider).passwordRequests();
});

/// The signed-in person as People knows them: their roles and phone, for the profile and the
/// sidebar. Null when the team list cannot be read (then only the name from meProvider is shown).
final myPersonProvider = FutureProvider<Person?>((ref) async {
  final me = await ref.watch(meProvider.future);
  try {
    final people = await ref.watch(peopleProvider.future);
    for (final p in people) {
      if (p.id == me.id) return p;
    }
  } catch (_) {
    // the team list is a nicety here; the name alone is enough
  }
  return null;
});
