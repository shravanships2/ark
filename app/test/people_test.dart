import 'package:arka/modules/people/people_repository.dart';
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
}
