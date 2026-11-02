import 'package:arka/modules/people/people_actions.dart';
import 'package:arka/modules/people/people_repository.dart';
import 'package:arka/modules/settings/settings_words.dart';
import 'package:flutter_test/flutter_test.dart';

// A staff row as the database sends it, with the roles nested inside.
void main() {
  test('a person is read with their roles and login', () {
    final p = Person.fromMap({
      'id': 's1',
      'name': 'Shravan (CEO)',
      'phone': '9000000001',
      'tracked': false,
      'active': true,
      'auth_user_id': 'u1',
      'staff_roles': [
        {'roles': {'name': 'Owner'}},
      ],
    });
    expect(p.roles, ['Owner']);
    expect(p.hasLogin, isTrue);
    expect(p.tracked, isFalse);
  });

  test('someone with no phone, no login and no roles yet', () {
    final p = Person.fromMap({'id': 's2', 'name': 'New Installer', 'phone': null, 'auth_user_id': null, 'staff_roles': []});
    expect(p.roles, isEmpty);
    expect(p.hasLogin, isFalse);
    expect(p.phone, isNull);
    expect(p.active, isTrue);
  });

  test('roles come with their ids and keys, in the roles\' order, with the photo and the site approval', () {
    final p = Person.fromMap({
      'id': 's3',
      'name': 'Shravan (CEO)',
      'phone': '9000000001',
      'tracked': false,
      'active': true,
      'auth_user_id': 'u3',
      'photo_path': 's3/p1.jpg',
      'away_preapproved': true,
      'staff_roles': [
        {'role_id': 'r2', 'roles': {'id': 'r2', 'key': 'manager', 'name': 'Manager', 'position': 2}},
        {'role_id': 'r1', 'roles': {'id': 'r1', 'key': 'owner', 'name': 'Owner', 'position': 1}},
      ],
    });
    expect(p.roles, ['Owner', 'Manager']);
    expect(p.roleIds, ['r1', 'r2']);
    expect(p.roleKeys, ['owner', 'manager']);
    expect(p.photoPath, 's3/p1.jpg');
    expect(p.awayPreapproved, isTrue);
  });

  test('a role and the words of the roles editor', () {
    final role = Role.fromMap({'id': 'r5', 'key': 'doc_coordinator', 'name': 'Document coordinator', 'rights': ['jobs.all', 'documents.view'], 'is_system': false, 'position': 5});
    const akansha = Person(id: 'a', name: 'Akansha', phone: null, roles: ['Document coordinator'], roleIds: ['r5'], tracked: true, active: true, hasLogin: true);
    const anjali = Person(id: 'b', name: 'Anjali', phone: null, roles: ['Telecaller'], roleIds: ['r3'], tracked: true, active: true, hasLogin: true);
    expect(holdersLine(role, const [akansha, anjali]), 'Akansha');
    expect(holdersLine(role, const [anjali]), 'Nobody yet');
    expect(namesList(['Anjali', 'Aryan', 'Gaurav']), 'Anjali, Aryan and Gaurav');
    expect(ticksWords(0), 'Nothing ticked');
    expect(ticksWords(1), '1 tick');
    expect(whyKept(role, const [akansha], const []), 'To remove it, take it off Akansha first.');
    expect(whyKept(role, const [], const []), isNull);
    const owner = Role(id: 'r1', key: 'owner', name: 'Owner', rights: [], isSystem: true, position: 1);
    expect(owner.isOwner, isTrue);
    expect(whyKept(owner, const [], const []), contains('rename it'));
    const catalogue = [
      RightInfo(key: 'jobs.all', area: 'jobs', position: 1, label: 'Every job', detail: ''),
      RightInfo(key: 'documents.view', area: 'jobs', position: 4, label: 'ID and bank documents', detail: ''),
    ];
    expect(rightsSummary(role, catalogue), 'Every job, ID and bank documents');
  });

  test('a mobile number however it is typed', () {
    expect(cleanMobile('+91 98370 12345'), '9837012345');
    expect(cleanMobile('09837012345'), '9837012345');
    expect(cleanMobile('12345'), isNull);
  });
}
