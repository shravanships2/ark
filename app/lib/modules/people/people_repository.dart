import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/data/live.dart';
import '../attendance/attendance_repository.dart';
import '../settings/proof_rules.dart';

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
    this.roleIds = const [],
    this.roleKeys = const [],
    this.photoPath,
    this.awayPreapproved = false,
    this.backupId,
    this.archivedAt,
    this.archivedBy,
  });

  factory Person.fromMap(Map<String, dynamic> m) {
    final held = <({String id, String key, String name, int position})>[];
    final links = m['staff_roles'];
    if (links is List) {
      for (final link in links) {
        if (link is! Map) continue;
        final role = link['roles'];
        if (role is! Map || role['name'] is! String) continue;
        final id = role['id'] ?? link['role_id'];
        held.add((
          id: id is String ? id : '',
          key: role['key'] is String ? role['key'] as String : '',
          name: role['name'] as String,
          position: role['position'] is num ? (role['position'] as num).toInt() : 100,
        ));
      }
    }
    held.sort((a, b) => a.position.compareTo(b.position));
    return Person(
      id: m['id'] as String,
      name: m['name'] as String,
      phone: m['phone'] as String?,
      roles: [for (final r in held) r.name],
      roleIds: [for (final r in held) if (r.id.isNotEmpty) r.id],
      roleKeys: [for (final r in held) if (r.key.isNotEmpty) r.key],
      tracked: m['tracked'] as bool? ?? true,
      active: m['active'] as bool? ?? true,
      hasLogin: m['auth_user_id'] != null,
      photoPath: m['photo_path'] as String?,
      awayPreapproved: m['away_preapproved'] as bool? ?? false,
      backupId: m['backup_id'] as String?,
      archivedAt: m['archived_at'] is String ? DateTime.tryParse(m['archived_at'] as String)?.toLocal() : null,
      archivedBy: m['archived_by'] as String?,
    );
  }

  final String id;
  final String name;
  final String? phone;

  /// The names of the roles they hold, in the roles' order.
  final List<String> roles;
  final List<String> roleIds;
  final List<String> roleKeys;
  final bool tracked;
  final bool active;
  final bool hasLogin;
  final String? photoPath;

  /// A check-in away from the office counts as approved at once (the installation team on sites).
  final bool awayPreapproved;

  /// Who takes their calls on a day they have not checked in (leave cover, staff_set_backup).
  final String? backupId;

  /// Archived (staff_archive): out of every list and picker, their name kept on the history.
  final DateTime? archivedAt;
  final String? archivedBy;

  bool get archived => archivedAt != null;

  /// In the team today: active and not archived. Every picker offers only these.
  bool get inTeam => active && !archived;
}

/// The people every picker offers: active and not archived, without [except].
List<Person> teamOf(List<Person> people, {String? except}) => [for (final p in people) if (p.inTeam && p.id != except) p];

/// One role in the roles editor.
class Role {
  const Role({
    required this.id,
    required this.key,
    required this.name,
    required this.rights,
    required this.isSystem,
    required this.position,
  });

  factory Role.fromMap(Map<String, dynamic> m) => Role(
        id: m['id'] as String,
        key: m['key'] as String,
        name: m['name'] as String,
        rights: [for (final r in (m['rights'] as List? ?? const [])) if (r is String) r],
        isSystem: m['is_system'] as bool? ?? false,
        position: m['position'] is num ? (m['position'] as num).toInt() : 100,
      );

  final String id;
  final String key;
  final String name;
  final List<String> rights;

  /// The rules name this role (owner, shown as CEO; manager, shown as Operations manager; sales executive,
  /// installation lead): it is renamed, never removed.
  final bool isSystem;
  final int position;

  bool get isOwner => key == 'owner';
}

/// One right: a tick of the roles editor (scope `role`) or a switch on a person's page (scope `person`),
/// with the words they show.
class RightInfo {
  const RightInfo({
    required this.key,
    required this.area,
    required this.position,
    required this.label,
    required this.detail,
    this.scope = 'role',
    this.ownerLocked = false,
  });

  factory RightInfo.fromMap(Map<String, dynamic> m) => RightInfo(
        key: m['key'] as String,
        area: m['area'] as String,
        position: m['position'] is num ? (m['position'] as num).toInt() : 0,
        label: m['label'] as String,
        detail: m['detail'] as String? ?? '',
        scope: m['scope'] as String? ?? 'role',
        ownerLocked: m['owner_locked'] as bool? ?? false,
      );

  final String key;
  final String area;
  final int position;
  final String label;
  final String detail;

  /// `role`: ticked on a role in the roles editor. `person`: switched on for one person on their page.
  final String scope;

  /// The CEO role (key `owner`) always keeps it (note 3): locked on in the editor, and role_save refuses dropping it.
  final bool ownerLocked;

  bool get forPerson => scope == 'person';
}

/// The areas of the editor, in order, with their headings.
const List<(String, String)> rightAreas = [
  ('leads', 'Leads'),
  ('jobs', 'Jobs'),
  ('money', 'Money'),
  ('team', 'Team and Settings'),
];

/// The rights the CEO role (key `owner`) always keeps, so nobody locks the team out of the leads, the jobs, the
/// money, People and Settings. The database marks them (`rights.owner_locked`); this is the same list for a
/// catalogue read without the mark.
const Set<String> ownerKeeps = {'leads.all', 'jobs.all', 'money.all', 'people.manage', 'settings.edit'};

/// Whether [right] is locked on for [role]: only the CEO role, only its kept rights.
bool lockedOn(Role? role, RightInfo right) => role != null && role.isOwner && (right.ownerLocked || ownerKeeps.contains(right.key));

/// One step of the job recipe, for the role page: which stage, what, whose, in how many days.
class RecipeStepInfo {
  const RecipeStepInfo({
    required this.key,
    required this.stage,
    required this.stageName,
    required this.stagePosition,
    required this.position,
    required this.title,
    required this.roleKey,
    required this.staffId,
    required this.optional,
    required this.dueDays,
    required this.appliesTo,
    this.kind = 'do',
    this.custom = false,
    this.proof = const [],
  });

  final String key;
  final String stage;
  final String stageName;
  final int stagePosition;
  final int position;
  final String title;
  final String roleKey;

  /// Given to one named person instead of the role.
  final String? staffId;
  final bool optional;
  final int dueDays;

  /// all, own_funds, bank_loan, dvvnl or no_survey.
  final String appliesTo;

  /// do (someone acts), check (waiting on an office or the bank) or ask (waiting on the customer).
  final String kind;

  /// One of the team's own steps, added in Settings; Arka's own steps cannot be taken out.
  final bool custom;

  /// What Done needs (note 18): photos, numbers, text, a date, a pick from a list, yes or no.
  final List<ProofField> proof;

  RecipeStepInfo copyWith({String? kind, List<ProofField>? proof, bool? custom}) => RecipeStepInfo(
        key: key,
        stage: stage,
        stageName: stageName,
        stagePosition: stagePosition,
        position: position,
        title: title,
        roleKey: roleKey,
        staffId: staffId,
        optional: optional,
        dueDays: dueDays,
        appliesTo: appliesTo,
        kind: kind ?? this.kind,
        custom: custom ?? this.custom,
        proof: proof ?? this.proof,
      );
}

/// A job stage in its order, for the step recipe.
class JobStage {
  const JobStage({required this.key, required this.label, required this.position});

  final String key;
  final String label;
  final int position;
}

/// The team's profile photos as short-lived links, by staff id and by name (names that are not shared).
class StaffPhotos {
  const StaffPhotos({this.byId = const {}, this.byName = const {}});

  static const none = StaffPhotos();

  final Map<String, String> byId;
  final Map<String, String> byName;

  String? of({String? staffId, String? name}) => staffId != null ? byId[staffId] : (name == null ? null : byName[name]);
}

/// A forgotten-password request waiting for Shravan.
class PasswordRequest {
  const PasswordRequest({required this.staffId, required this.name});

  final String staffId;
  final String name;
}

/// People, roles and logins. Logins are made and changed by the staff-admin server function, which
/// checks that the caller manages people; the app never holds the server key. Roles and who holds them
/// change through the database functions (role_save, staff_set_roles and the rest), which keep the team
/// from locking itself out.
class PeopleRepository {
  PeopleRepository(this._db);

  final SupabaseClient _db;

  static const photoBucket = 'profile-photos';

  Future<List<Person>> all() async {
    final rows = await _db
        .from('staff')
        .select('id, name, phone, tracked, active, auth_user_id, photo_path, away_preapproved, backup_id, archived_at, archived_by, '
            'staff_roles(role_id, roles(id, key, name, position))')
        .order('name');
    return [for (final r in rows) Person.fromMap(r)];
  }

  /// Everything the person may do: the rights of their roles and the rights given to them alone
  /// (staff_rights, such as Watch the sales team's leads), as private.can counts them.
  Future<Set<String>> rightsOf(String staffId) async {
    final read = await Future.wait<List<Map<String, dynamic>>>([
      _db.from('staff_roles').select('roles(rights)').eq('staff_id', staffId),
      _db.from('staff_rights').select('right_key').eq('staff_id', staffId),
    ]);
    final out = <String>{};
    for (final r in read[0]) {
      final role = r['roles'];
      final rights = role is Map ? role['rights'] : null;
      if (rights is List) {
        for (final right in rights) {
          if (right is String) out.add(right);
        }
      }
    }
    for (final r in read[1]) {
      final key = r['right_key'];
      if (key is String) out.add(key);
    }
    return out;
  }

  /// The rights given to one person alone, by staff id (every active staff member may read them).
  Future<Map<String, Set<String>>> personRights() async {
    final rows = await _db.from('staff_rights').select('staff_id, right_key');
    final out = <String, Set<String>>{};
    for (final r in rows) {
      final id = r['staff_id'];
      final key = r['right_key'];
      if (id is String && key is String) (out[id] ??= <String>{}).add(key);
    }
    return out;
  }

  Future<List<Role>> roles() async {
    final rows = await _db.from('roles').select('id, key, name, rights, is_system, position').order('position').order('name');
    return [for (final r in rows) Role.fromMap(r)];
  }

  Future<List<RightInfo>> rights() async {
    final rows = await _db.from('rights').select('key, area, position, label, detail, scope, owner_locked').order('position');
    final list = [for (final r in rows) RightInfo.fromMap(r)];
    final order = [for (final a in rightAreas) a.$1];
    list.sort((a, b) {
      final byArea = order.indexOf(a.area).compareTo(order.indexOf(b.area));
      return byArea != 0 ? byArea : a.position.compareTo(b.position);
    });
    return list;
  }

  /// Every step of the job recipe, in the order of the stages.
  Future<List<RecipeStepInfo>> recipe() async {
    final stages = await _db.from('stage_names').select('key, label, position').eq('pipeline', 'job');
    final names = {for (final s in stages) s['key'] as String: (s['label'] as String, (s['position'] as num).toInt())};
    final rows = await _db
        .from('job_step_recipe')
        .select('key, stage, position, kind, title, role_key, staff_id, optional, due_days, applies_to, custom, proof')
        .neq('applies_to', 'off');
    final steps = [
      for (final r in rows)
        RecipeStepInfo(
          key: r['key'] as String,
          stage: r['stage'] as String,
          stageName: names[r['stage']]?.$1 ?? (r['stage'] as String),
          stagePosition: names[r['stage']]?.$2 ?? 99,
          position: (r['position'] as num).toInt(),
          title: r['title'] as String,
          roleKey: r['role_key'] as String,
          staffId: r['staff_id'] as String?,
          optional: r['optional'] as bool? ?? false,
          dueDays: (r['due_days'] as num?)?.toInt() ?? 1,
          appliesTo: r['applies_to'] as String? ?? 'all',
          kind: r['kind'] as String? ?? 'do',
          custom: r['custom'] as bool? ?? false,
          proof: proofFrom(r['proof']),
        ),
    ];
    steps.sort((a, b) => a.stagePosition != b.stagePosition ? a.stagePosition.compareTo(b.stagePosition) : a.position.compareTo(b.position));
    return steps;
  }

  /// The job stages, Booking to Service.
  Future<List<JobStage>> stages() async {
    final rows = await _db.from('stage_names').select('key, label, position').eq('pipeline', 'job').order('position');
    return [for (final r in rows) JobStage(key: r['key'] as String, label: r['label'] as String, position: (r['position'] as num).toInt())];
  }

  /// Changes a step: its words, whose it is (a role, and a named person in its place or none), its days and
  /// whether it is optional. [moveOpen] moves the open steps on running jobs, and their tasks, to the new owner.
  /// [kind] (the team's own steps only) and [proof] are left as they are when null; a proof list replaces the
  /// old one, and the open copies on running jobs take it.
  Future<void> updateStep(
    RecipeStepInfo step, {
    required String title,
    required String roleKey,
    String? staffId,
    required int dueDays,
    required bool optional,
    bool moveOpen = true,
    String? kind,
    List<ProofField>? proof,
  }) async {
    await _db.rpc('recipe_step_update', params: {
      'p_key': step.key,
      'p_title': title.trim(),
      'p_role': roleKey,
      'p_staff': staffId,
      'p_due_days': dueDays,
      'p_optional': optional,
      'p_move_open': moveOpen,
      'p_kind': kind,
      'p_proof': proof == null ? null : proofJson(proof),
    });
  }

  /// Adds one of the team's own steps to [stage], after the step [afterKey] or at the end, with its [proof].
  Future<void> addStep({
    required String stage,
    required String title,
    required String kind,
    required String roleKey,
    String? staffId,
    required int dueDays,
    required bool optional,
    required String appliesTo,
    String? afterKey,
    List<ProofField> proof = const [],
  }) async {
    await _db.rpc('recipe_step_add', params: {
      'p_stage': stage,
      'p_title': title.trim(),
      'p_kind': kind,
      'p_role': roleKey,
      'p_staff': staffId,
      'p_due_days': dueDays,
      'p_optional': optional,
      'p_applies_to': appliesTo,
      'p_after': afterKey,
      'p_proof': proofJson(proof),
    });
  }

  /// Switches a right of one person (scope `person`) on or off.
  Future<void> setPersonRight(String staffId, String right, bool on) async {
    await _db.rpc('staff_set_right', params: {'p_staff': staffId, 'p_right': right, 'p_on': on});
  }

  /// The backup for leave cover; null takes it off.
  Future<void> setBackup(String staffId, String? backupId) async {
    await _db.rpc('staff_set_backup', params: {'p_staff': staffId, 'p_backup': backupId});
  }

  /// Archives a person: [nameTyped] confirms it, [toId] takes their open leads and tasks.
  Future<void> archive(String staffId, {required String nameTyped, String? toId}) async {
    await _db.rpc('staff_archive', params: {'p_staff': staffId, 'p_name_typed': nameTyped.trim(), 'p_to': toId});
  }

  Future<void> restore(String staffId) async {
    await _db.rpc('staff_restore', params: {'p_staff': staffId});
  }

  /// Deletes someone with no work at all; the database refuses anyone with history (has_history).
  Future<void> delete(String staffId, {required String nameTyped}) async {
    await _db.rpc('staff_delete', params: {'p_staff': staffId, 'p_name_typed': nameTyped.trim()});
  }

  /// How many open leads (open or Nurture) and open tasks the person owns, for the hand-over when they are
  /// archived. Row security counts only what the signed-in person sees; the database decides the hand-over.
  Future<({int leads, int tasks})> openWork(String staffId) async {
    final counts = await Future.wait<PostgrestResponse<PostgrestList>>([
      _db.from('leads').select('id').eq('owner_id', staffId).inFilter('status', ['open', 'later']).limit(1).count(CountOption.exact),
      _db.from('tasks').select('id').eq('owner_id', staffId).eq('status', 'open').limit(1).count(CountOption.exact),
    ]);
    return (leads: counts[0].count, tasks: counts[1].count);
  }

  Future<void> removeStep(RecipeStepInfo step) async {
    await _db.rpc('recipe_step_remove', params: {'p_key': step.key});
  }

  /// Adds a role (no [roleId]) or changes its name and rights.
  Future<Role> saveRole({String? roleId, required String name, required Iterable<String> rights}) async {
    final row = await _db.rpc('role_save', params: {'p_role': roleId, 'p_name': name.trim(), 'p_rights': rights.toList()});
    return Role.fromMap(Map<String, dynamic>.from(row as Map));
  }

  Future<void> removeRole(String roleId) async {
    await _db.rpc('role_remove', params: {'p_role': roleId});
  }

  /// The person's roles, all at once.
  Future<void> setRoles(String staffId, Iterable<String> roleIds) async {
    await _db.rpc('staff_set_roles', params: {'p_staff': staffId, 'p_roles': roleIds.toList()});
  }

  /// A new person in the team. Returns their id.
  Future<String> addPerson({required String name, String? phone, required Iterable<String> roleIds, required bool tracked}) async {
    final row = await _db.rpc('staff_add', params: {
      'p_name': name.trim(),
      'p_phone': (phone ?? '').trim().isEmpty ? null : phone!.trim(),
      'p_roles': roleIds.toList(),
      'p_tracked': tracked,
    });
    return (row as Map)['id'] as String;
  }

  Future<void> updatePerson(String staffId, {required String name, required bool tracked, required bool awayPreapproved}) async {
    await _db.rpc('staff_update', params: {
      'p_staff': staffId,
      'p_name': name.trim(),
      'p_tracked': tracked,
      'p_away_preapproved': awayPreapproved,
    });
  }

  Future<void> setPhone(String staffId, String phone) async {
    await _db.from('staff').update({'phone': phone}).eq('id', staffId);
  }

  /// Puts a new photo in the person's folder (`staff id/p<time>.jpg`), makes it theirs, then lets the old one go.
  Future<void> setPhoto(Person person, Uint8List jpeg) async {
    final path = '${person.id}/p${DateTime.now().millisecondsSinceEpoch}.jpg';
    final bucket = _db.storage.from(photoBucket);
    await bucket.uploadBinary(path, jpeg, fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: false));
    await _db.rpc('staff_set_photo', params: {'p_staff': person.id, 'p_path': path});
    await _removeFile(person.photoPath, keep: path);
  }

  Future<void> removePhoto(Person person) async {
    await _db.rpc('staff_set_photo', params: {'p_staff': person.id, 'p_path': null});
    await _removeFile(person.photoPath);
  }

  Future<void> _removeFile(String? path, {String? keep}) async {
    if (path == null || path == keep) return;
    try {
      await _db.storage.from(photoBucket).remove([path]);
    } catch (_) {
      // an old file left behind costs nothing; the person's photo is already the new one
    }
  }

  /// Links to the photos, good for a day.
  Future<StaffPhotos> photos(List<Person> people) async {
    final withPhoto = [for (final p in people) if (p.photoPath != null) p];
    if (withPhoto.isEmpty) return StaffPhotos.none;
    // every path here was just read from the staff rows; a missing file simply shows the initials
    // ignore: deprecated_member_use
    final signed = await _db.storage.from(photoBucket).createSignedUrls([for (final p in withPhoto) p.photoPath!], 60 * 60 * 24);
    final byPath = {for (final s in signed) s.path: s.signedUrl};
    final byId = <String, String>{};
    for (final p in withPhoto) {
      final url = byPath[p.photoPath];
      if (url != null) byId[p.id] = url;
    }
    final nameCount = <String, int>{};
    for (final p in people) {
      nameCount[p.name] = (nameCount[p.name] ?? 0) + 1;
    }
    final byName = {
      for (final p in withPhoto)
        if (byId[p.id] != null && nameCount[p.name] == 1) p.name: byId[p.id]!,
    };
    return StaffPhotos(byId: byId, byName: byName);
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
          return 'Only someone with People and roles (the CEO) changes logins.';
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
    if (error is StorageException) return 'The photo did not upload. Check the network and try again.';
    if (error is FormatException) return 'That file is not a photo Arka can read. Pick a JPG or PNG photo.';
    if (error is PostgrestException) {
      if (error.code == '23505') return 'This number already belongs to someone in the team.';
      if (error.message.contains('staff_phone_is_mobile')) return 'Enter a 10-digit mobile number.';
      return switch (error.message) {
        'not_allowed' => 'Only someone with People and roles can change this.',
        'name_required' => 'Give it a name.',
        'name_taken' => 'Another role already has this name.',
        'unknown_right' => 'That is not a right Arka knows here. Refresh and try again.',
        'owner_keeps_people' => 'The CEO role always keeps People and roles, and Settings.',
        'owner_keeps_rights' => 'The CEO role always keeps the rights with a lock, so nobody is locked out.',
        'owner_needed' => 'Someone in the team must keep the CEO role.',
        'keep_your_own' => 'You would lose People and roles yourself. Ask another person with People and roles to do this.',
        'role_required' => 'Give everyone at least one role.',
        'system_role' => 'Arka\'s rules need this role. You can rename it, not remove it.',
        'role_in_use' => 'Take this role off the people who hold it first.',
        'role_has_steps' => 'This role does steps on every job. Give those steps to another role first.',
        'phone_taken' => 'This number already belongs to someone in the team.',
        'phone_invalid' => 'Enter a 10-digit mobile number.',
        'invalid_value' => 'One of the values is not one Arka accepts. Check it and try again.',
        'not_found' => 'This is no longer there. Refresh and try again.',
        'title_required' => 'Say what is done in the step.',
        'unknown_role' => 'That role is no longer there. Refresh and try again.',
        'not_staff' => 'That person is no longer in the team.',
        'built_in_step' => 'Arka\'s own steps keep their kind and stay on every job. You can change who does them, the days, or make them optional.',
        'locked_field' => 'Arka\'s rules need that proof as it is. It stays on the step and cannot be made easier.',
        'name_mismatch' => 'The name typed does not match. Type it as it shows on their page.',
        'has_history' => 'They have work on record, so they cannot be deleted. Archive them instead: their name stays on the history.',
        'handover_required' => 'They still have open leads or tasks. Pick who takes them.',
        'backup_self' => 'Someone cannot be their own backup. Pick another person.',
        _ => 'That did not go through. Try again.',
      };
    }
    return 'That did not go through. Check the network and try again.';
  }
}

final peopleRepositoryProvider = Provider<PeopleRepository>((ref) => PeopleRepository(Supabase.instance.client));

/// What the signed-in person may do: their roles' rights and the rights given to them alone. Live: a role
/// given or taken, or a switch on their page, reaches their screens at once.
final myRightsProvider = FutureProvider<Set<String>>((ref) async {
  String? mine;
  watchLive(ref, {'staff_roles', 'staff_rights'}, where: (c) => mine == null || c['staff_id'] == mine);
  final me = await ref.watch(meProvider.future);
  mine = me.id;
  return ref.watch(peopleRepositoryProvider).rightsOf(me.id);
});

/// Everyone, archived people too (People lists them apart; pickers use [teamOf]). Live.
final peopleProvider = FutureProvider<List<Person>>((ref) async {
  watchLive(ref, {'staff', 'staff_roles'});
  await ref.watch(meProvider.future);
  return ref.watch(peopleRepositoryProvider).all();
});

/// The rights given to one person alone (Watch the sales team's leads, and tasks), by staff id. Live.
final personRightsProvider = FutureProvider<Map<String, Set<String>>>((ref) async {
  watchLive(ref, {'staff_rights'});
  await ref.watch(meProvider.future);
  return ref.watch(peopleRepositoryProvider).personRights();
});

/// A person's open leads and tasks, for the hand-over when they are archived.
final openWorkProvider = FutureProvider.autoDispose.family<({int leads, int tasks}), String>((ref, staffId) async {
  watchLive(ref, {'leads', 'tasks'}, where: (c) => c['owner_id'] == staffId);
  return ref.watch(peopleRepositoryProvider).openWork(staffId);
});

/// The roles. `roles` is not in the live feed (liveTables), so a change on another device arrives with the
/// next resync (the app back in front, a reconnect, a pull).
final rolesProvider = FutureProvider<List<Role>>((ref) async {
  watchLive(ref, {'roles'});
  await ref.watch(meProvider.future);
  return ref.watch(peopleRepositoryProvider).roles();
});

final rightsCatalogueProvider = FutureProvider<List<RightInfo>>((ref) async {
  await ref.watch(meProvider.future);
  return ref.watch(peopleRepositoryProvider).rights();
});

/// The step recipe, with each step's proof. `job_step_recipe` is not in the live feed either: it reloads on a
/// resync.
final recipeStepsProvider = FutureProvider<List<RecipeStepInfo>>((ref) async {
  watchLive(ref, {'job_step_recipe'});
  await ref.watch(meProvider.future);
  return ref.watch(peopleRepositoryProvider).recipe();
});

final jobStagesProvider = FutureProvider<List<JobStage>>((ref) async {
  await ref.watch(meProvider.future);
  return ref.watch(peopleRepositoryProvider).stages();
});

/// The team's photos. Nobody with a photo means no call at all.
final staffPhotosProvider = FutureProvider<StaffPhotos>((ref) async {
  final people = await ref.watch(peopleProvider.future);
  if (people.every((p) => p.photoPath == null)) return StaffPhotos.none;
  return ref.watch(peopleRepositoryProvider).photos(people);
});

final passwordRequestsProvider = FutureProvider<List<PasswordRequest>>((ref) async {
  watchLive(ref, {'notifications'}, where: (c) => c['kind'] == 'password_reset');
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

/// Everything People and the roles editor show, read again after a change.
void refreshPeople(ProviderContainer container) {
  container.invalidate(peopleProvider);
  container.invalidate(rolesProvider);
  container.invalidate(staffPhotosProvider);
  container.invalidate(myRightsProvider);
  container.invalidate(recipeStepsProvider);
  container.invalidate(personRightsProvider);
}
