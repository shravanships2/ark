import 'package:arka/core/contact.dart';
import 'package:arka/modules/attendance/attendance_place.dart';
import 'package:arka/modules/attendance/attendance_rules.dart';
import 'package:arka/modules/people/people_archive.dart';
import 'package:arka/modules/people/people_repository.dart';
import 'package:arka/modules/settings/proof_rules.dart';
import 'package:arka/modules/settings/settings_models.dart';
import 'package:arka/modules/settings/settings_words.dart';
import 'package:flutter_test/flutter_test.dart';

// Build 14, settings-people: the proof field editor's rules, the WhatsApp message filling, the place words of a
// check-in, the settings patches and the people rules (archive, cover, the owner's locks).
void main() {
  group('proof fields', () {
    test('a new field gets a key from its words, its own on the step', () {
      expect(proofKeyFor('Receipt photo', const []), 'receipt_photo');
      expect(proofKeyFor('Receipt photo', const ['receipt_photo']), 'receipt_photo_2');
      expect(proofKeyFor('Receipt photo', const ['receipt_photo', 'receipt_photo_2']), 'receipt_photo_3');
      expect(proofKeyFor('Amount (₹)', const []), 'amount');
      expect(proofKeyFor('₹', const []), 'field');
    });

    test('a field is read and written as the database keeps it, with keys Arka adds kept', () {
      final m = {
        'key': 'installed_kw',
        'label': 'Installed kW',
        'type': 'number',
        'required': true,
        'min': null,
        'unit': 'kW',
        'options': null,
        'pattern': null,
        'locked': true,
        'check': 'capacity',
      };
      final f = ProofField.fromMap(m);
      expect(f.locked, isTrue);
      expect(f.isRequired, isTrue);
      expect(f.unit, 'kW');
      expect(f.extra, {'check': 'capacity'});
      expect(f.toJson(), m);
      expect(proofFrom([m, 'not a field']).length, 1);
      expect(proofFrom(null), isEmpty);
    });

    test('what a field needs before it saves', () {
      expect(proofFieldProblem(const ProofField(key: 'a', label: ' ', type: 'text')), 'Say what to ask for.');
      expect(proofFieldProblem(const ProofField(key: 'a', label: 'Photos', type: 'photo', min: 0)), isNotNull);
      expect(proofFieldProblem(const ProofField(key: 'a', label: 'Photos', type: 'photo', min: 21)), isNotNull);
      expect(proofFieldProblem(const ProofField(key: 'a', label: 'Photos', type: 'photo', min: 5)), isNull);
      expect(proofFieldProblem(const ProofField(key: 'a', label: 'Paid how', type: 'choice', options: ['Cash'])), isNotNull);
      expect(proofFieldProblem(const ProofField(key: 'a', label: 'Paid how', type: 'choice', options: ['Cash', 'Cash'])), isNotNull);
      expect(proofFieldProblem(const ProofField(key: 'a', label: 'Paid how', type: 'choice', options: ['Cash', 'Online'])), isNull);
      expect(proofFieldProblem(const ProofField(key: 'a', label: 'Serial', type: 'text', pattern: '([')), isNotNull);
      expect(proofFieldProblem(ProofField(key: 'a', label: 'DCR number', type: 'text', pattern: digitsPattern(16))), isNull);
    });

    test('a locked field keeps its kind, stays required, keeps its photos and its check', () {
      const photo = ProofField(key: 'meter_photo', label: 'Meter photo', type: 'photo', min: 2, locked: true);
      expect(proofFieldProblem(photo.copyWith(label: 'Net meter photo'), before: photo), isNull);
      expect(proofFieldProblem(photo.copyWith(min: 4), before: photo), isNull);
      expect(proofFieldProblem(photo.copyWith(min: 1), before: photo), contains('at least 2 photos'));
      expect(proofFieldProblem(photo.copyWith(isRequired: false), before: photo), contains('stays required'));
      expect(proofFieldProblem(photo.withType('text'), before: photo), contains('as photos'));
      final dcr = ProofField(key: 'dcr', label: 'DCR number', type: 'text', pattern: digitsPattern(16), locked: true);
      expect(proofFieldProblem(dcr.copyWith(pattern: ''), before: dcr), contains('check'));
      // the same change on a field Arka does not need is fine
      const own = ProofField(key: 'own', label: 'Own photo', type: 'photo', min: 2);
      expect(proofFieldProblem(own.copyWith(min: 1, isRequired: false), before: own), isNull);
    });

    test('the list: a locked field stays, two fields never read the same', () {
      const locked = ProofField(key: 'installed_kw', label: 'Installed kW', type: 'number', unit: 'kW', locked: true);
      const photos = ProofField(key: 'after_photos', label: 'After photos', type: 'photo', min: 5);
      expect(proofListProblem(const [photos], const [locked, photos]), contains('It stays on the step'));
      expect(proofListProblem(const [locked], const [locked, photos]), isNull);
      expect(proofListProblem([photos, photos.copyWith(label: ' after photos ')], const []), contains('Two fields are called'));
      expect(proofListProblem(const [locked, photos], const [locked]), isNull);
      expect(canRemoveProof(locked), isFalse);
      expect(canRemoveProof(photos), isTrue);
    });

    test('the check on a text, in words and as a pattern', () {
      expect(patternWords(null), 'Any text');
      expect(patternWords(digitsOnlyPattern), 'Digits only');
      expect(patternWords(digitsPattern(16)), '16 digits');
      expect(patternWords(r'^\d{10}$'), '10 digits');
      expect(patternWords(r'^[A-Z]{2}[0-9]{6}$'), 'A set pattern');
      expect(exactDigits(digitsPattern(16)), 16);
      expect(checkOf(''), TextCheck.any);
      expect(checkOf(digitsOnlyPattern), TextCheck.digits);
      expect(checkOf(digitsPattern(16)), TextCheck.exact);
      expect(checkOf(r'^[A-Z]+$'), TextCheck.pattern);
      expect(patternFor(TextCheck.exact, digits: '16'), digitsPattern(16));
      expect(patternFor(TextCheck.exact, digits: 'sixteen'), isNull);
      expect(patternFor(TextCheck.exact, digits: '40'), isNull);
      expect(patternFor(TextCheck.any), '');
      expect(patternFor(TextCheck.pattern, pattern: r' ^[A-Z]+$ '), r'^[A-Z]+$');
      expect(RegExp(digitsPattern(16)).hasMatch('1234567890123456'), isTrue);
      expect(RegExp(digitsPattern(16)).hasMatch('123456789012345'), isFalse);
    });

    test('options typed one on each line', () {
      expect(optionsFrom('Paid in cash\n\n  Paid online \nPaid in cash'), ['Paid in cash', 'Paid online']);
    });

    test('a field in a line, and a step\'s proof in a few words', () {
      expect(proofLine(const ProofField(key: 'p', label: 'After photos', type: 'photo', min: 5)), 'Photos, at least 5 · required');
      expect(proofLine(const ProofField(key: 'p', label: 'Receipt photo', type: 'photo', min: 1)), 'Photo · required');
      expect(proofLine(const ProofField(key: 'k', label: 'Installed kW', type: 'number', unit: 'kW')), 'Number in kW · required');
      expect(proofLine(ProofField(key: 'd', label: 'DCR', type: 'text', pattern: digitsPattern(16), isRequired: false)), 'Text, 16 digits · optional');
      expect(proofLine(const ProofField(key: 'y', label: 'Earthing done', type: 'yesno')), 'Yes or no · required');
      expect(proofSummary(const []), isNull);
      expect(proofSummary(const [ProofField(key: 'r', label: 'Receipt photo', type: 'photo')]), 'Proof: Receipt photo');
      expect(
        proofSummary(const [
          ProofField(key: 'r', label: 'Receipt photo', type: 'photo'),
          ProofField(key: 'e', label: 'Estimate number', type: 'text'),
          ProofField(key: 'a', label: 'Amount', type: 'number'),
          ProofField(key: 'd', label: 'Date paid', type: 'date'),
        ]),
        'Proof: Receipt photo and 3 more',
      );
    });

    test('another kind drops what only the old kind used; the same proof saves nothing', () {
      const f = ProofField(key: 'x', label: 'Meter', type: 'number', unit: 'kW');
      final asPhoto = f.withType('photo');
      expect(asPhoto.unit, isNull);
      expect(asPhoto.min, 1);
      expect(f.withType('choice').options, isEmpty);
      const list = [f, ProofField(key: 'y', label: 'Photo', type: 'photo', min: 2)];
      expect(sameProof(list, proofFrom(proofJson(list))), isTrue);
      expect(sameProof(list, list.reversed.toList()), isFalse);
    });
  });

  group('WhatsApp messages', () {
    test('a message filled in with the example', () {
      const t = 'Hello {name}, your site visit is confirmed for {visit}. {staff} from {company} will call you before coming.';
      expect(
        templatePreview(t, templateExample()),
        'Hello Rakesh Sharma, your site visit is confirmed for Sat 31 Oct, 11:00 am. Aryan from ST Green Energy will call you before coming.',
      );
      expect(templatePreview('Quote {quote_no} is valid until {valid_until}.', templateExample()), 'Quote R-118 is valid until 15 Nov.');
    });

    test('a field without a value goes, with the space before it', () {
      expect(fillTemplate('Thank you {name}.', {'name': null}), 'Thank you.');
      expect(fillTemplate('Thank you {name}.', {'name': ''}), 'Thank you.');
    });

    test('the fields a message uses, and those Arka cannot fill in', () {
      expect(placeholdersIn('Hello {name}, {name} and {staff}'), ['name', 'staff']);
      expect(unknownPlaceholders('Hello {name} from {branch} and {Company}'), ['branch', 'Company']);
      expect(unknownPlaceholders('Hello {name}, {staff}, {company}, {visit}, {quote_no}, {valid_until}'), isEmpty);
      expect(whatsappTemplates.length, 7);
    });
  });

  group('the place of a check-in', () {
    const pin = OfficePin(lat: 27.19930, lng: 78.00550, radiusM: 150, name: 'Office, Sanjay Place');

    test('at the office the place is the office name, and no area is sent', () {
      final here = PlaceHere.of(pin, 27.19940, 78.00560);
      expect(here.meters, lessThan(150));
      expect(here.atOffice, isTrue);
      expect(here.away, isFalse);
      expect(here.words, 'Office, Sanjay Place');
      expect(here.placeToSend, isNull);
      expect(PlaceHere(pin: pin, meters: 150, area: 'Sanjay Place').atOffice, isTrue);
    });

    test('away it names the area and how far, and sends the area', () {
      const here = PlaceHere(pin: pin, meters: 2380, area: 'Sikandra');
      expect(here.away, isTrue);
      expect(here.words, 'Away, Sikandra, 2.4 km from the office');
      expect(here.placeToSend, 'Sikandra');
    });

    test('away without an area it names the distance alone', () {
      const here = PlaceHere(pin: pin, meters: 2380);
      expect(here.words, 'Away, 2.4 km from the office');
      expect(here.placeToSend, isNull);
      expect(const PlaceHere(pin: pin, meters: 151).words, 'Away, 0.2 km from the office');
    });

    test('before the pin is set nobody counts as away', () {
      final here = PlaceHere.of(const OfficePin(), 27.2, 78.0, area: 'Sikandra');
      expect(here.meters, isNull);
      expect(here.away, isFalse);
      expect(here.atOffice, isFalse);
      expect(here.words, 'Sikandra');
      expect(here.placeToSend, 'Sikandra');
      expect(PlaceHere.of(const OfficePin(), 27.2, 78.0).words, 'Phone location');
    });

    test('the area is the sub-locality, else the locality', () {
      expect(areaName(subLocality: 'Sikandra', locality: 'Agra'), 'Sikandra');
      expect(areaName(subLocality: '  ', locality: 'Agra'), 'Agra');
      expect(areaName(subLocality: null, locality: null), isNull);
    });

    test('the distance is the database sum', () {
      // one degree of latitude on a 6,371 km earth
      expect(distanceMeters(27, 78, 28, 78), closeTo(111194.9, 0.5));
      expect(distanceMeters(27.1993, 78.0055, 27.1993, 78.0055), 0);
    });

    test('the office pin comes from the attendance settings', () {
      final rules = AttendanceRules.fromSettings({
        'office': {'name': 'Office, Sanjay Place', 'lat': 27.1993, 'lng': 78.0055, 'radius_m': 200},
      });
      expect(rules.office.isSet, isTrue);
      expect(rules.office.radiusM, 200);
      expect(rules.office.name, 'Office, Sanjay Place');
      expect(rules.office.pinWords, '27.19930, 78.00550');
      final unset = AttendanceRules.fromSettings({
        'office': {'name': 'Office, Sanjay Place', 'lat': null, 'lng': null, 'radius_m': 150},
      });
      expect(unset.office.isSet, isFalse);
      expect(AttendanceRules.fromSettings(const {}).office.radiusM, 150);
    });
  });

  group('settings', () {
    test('a patch carries the whole top-level key and keeps the rest of it', () {
      final current = <String, dynamic>{
        'first_call_minutes': 5,
        'cadences': {
          'proposal': {
            'days': [1, 3, 7, 15],
          },
          'nurture': {'whatsapp_days_before': 2},
        },
      };
      final patch = patchAt(current, const ['cadences', 'proposal', 'days'], const [1, 3, 7, 14], defaults: crmDefaults);
      expect(patch.keys, ['cadences']);
      expect(valueAt(patch, const ['cadences', 'proposal', 'days']), [1, 3, 7, 14]);
      expect(valueAt(patch, const ['cadences', 'nurture', 'whatsapp_days_before']), 2);
      expect(valueAt(patch, const ['cadences', 'speed_to_lead', 'days']), [1, 3, 7]);
      expect(valueAt(current, const ['cadences', 'proposal', 'days']), [1, 3, 7, 15]);
      final two = patchWith(current, {const ['limits', 'attempts_per_day']: 4, const ['limits', 'whatsapp_quiet_from']: '22:00'}, defaults: crmDefaults);
      expect(two.keys, ['limits']);
      expect(two['limits'], {'attempts_per_day': 4, 'min_gap_minutes': 60, 'whatsapp_quiet_from': '22:00', 'whatsapp_quiet_to': '08:00'});
      expect(patchAt(current, const ['default_telecaller'], null), {'default_telecaller': null});
    });

    test('what a setting lacks comes from the defaults', () {
      final s = SalesSettings(const {
        'calls': {'min_talk_seconds': 30},
      });
      expect(s.number(const ['calls', 'min_talk_seconds']), 30);
      expect(s.number(const ['calls', 'redial_minutes']), 15);
      expect(s.numbers(const ['cadences', 'qualification', 'days']), [2, 5, 10]);
      expect(s.clock(const ['limits', 'whatsapp_quiet_to']), '08:00');
      expect(s.defaultTelecaller, isNull);
      expect(s.template('intro'), '');
      expect(SalesSettings(const {'default_telecaller': 'anjali'}).defaultTelecaller, 'anjali');
    });

    test('every line of the sales settings reads in words', () {
      final s = SalesSettings(const {});
      expect(salesGroups.first.items.first.summary(s), 'Connected from 20 seconds of talk');
      for (final g in salesGroups) {
        for (final item in g.items) {
          final line = item.summary(s);
          expect(line, isNotEmpty);
          expect(line.contains('null'), isFalse, reason: item.title);
          expect(RegExp('[${String.fromCharCodes(const [0x2013, 0x2014])}]').hasMatch(line + item.help + item.title), isFalse);
        }
      }
    });

    test('Build 16: the follow-ups after a quote go by the rating, and the far-away distance has its line', () {
      final s = SalesSettings(const {});
      expect(s.numbers(const ['rating', 'hot_quote_days']), [1, 2, 4, 7]);
      expect(s.numbers(const ['rating', 'cold_quote_days']), [3, 10]);
      expect(s.number(const ['location', 'far_km']), 60);
      final after = salesGroups.expand((g) => g.items).firstWhere((i) => i.title == 'After the quote');
      expect(after.summary(s), 'Hot day 1, 2, 4 and 7; Warm day 1, 3, 7 and 15; Cold day 3 and 10, then Nurture');
      final far = salesGroups.expand((g) => g.items).firstWhere((i) => i.title == 'Far from the office');
      expect(far.summary(s), 'A warning beyond 60 km');
      // a change to one list sends the whole rating, the other numbers kept
      final patch = s.patch({const ['rating', 'cold_quote_days']: const [4, 12]});
      expect(patch.keys, ['rating']);
      expect(valueAt(patch, const ['rating', 'cold_quote_days']), [4, 12]);
      expect(valueAt(patch, const ['rating', 'hot_quote_days']), [1, 2, 4, 7]);
      expect(valueAt(patch, const ['rating', 'bill_min']), 2500);
    });

    test('the words of the numbers', () {
      expect(minutesWords(30), '30 minutes');
      expect(minutesWords(60), '1 hour');
      expect(minutesWords(120), '2 hours');
      expect(minutesWords(90), '1 h 30 min');
      expect(clockWords('21:00'), '9:00 pm');
      expect(clockWords('08:30'), '8:30 am');
      expect(listWords(const [1, 3, 7]), '1, 3 and 7');
      expect(unitWords(1, 'tries'), '1 try');
      expect(unitWords(3, 'tries'), '3 tries');
      expect(unitWords(1, 'days'), '1 day');
    });

    test('a pin typed or pasted from Maps', () {
      final pin = parseLatLng('27.19930, 78.00550')!;
      expect(pin.lat, closeTo(27.1993, 1e-9));
      expect(pin.lng, closeTo(78.0055, 1e-9));
      expect(parseLatLng('27.1993 78.0055'), isNotNull);
      expect(parseLatLng('Sanjay Place, Agra'), isNull);
      expect(parseLatLng('127.5, 78.0'), isNull);
      expect(parseLatLng('27.5, 278.0'), isNull);
    });

    test('company details: only what is given, checked when given', () {
      expect(companyProblem(const CompanyDetails(name: ' ')), isNotNull);
      expect(companyProblem(const CompanyDetails()), isNull);
      expect(companyProblem(const CompanyDetails(gstin: '09abcde1234f1z5')), isNull);
      expect(companyProblem(const CompanyDetails(gstin: '09ABCDE1234')), isNotNull);
      expect(companyProblem(const CompanyDetails(email: 'office@stgreen')), isNotNull);
      expect(companyProblem(const CompanyDetails(email: 'office@stgreen.in', phone: '+91 98370 12345')), isNull);
      expect(companyProblem(const CompanyDetails(phone: '1234')), isNotNull);
      expect(const CompanyDetails(gstin: '09abcde1234f1z5').toJson()['gstin'], '09ABCDE1234F1Z5');
      expect(CompanyDetails.fromSettings(const {}).name, 'ST Green Energy');
      expect(CompanyDetails.fromSettings(const {}).address, '');
    });
  });

  group('people', () {
    Person person(String id, String name, List<String> roleIds, {bool active = true, DateTime? archivedAt}) =>
        Person(id: id, name: name, phone: null, roles: const [], roleIds: roleIds, tracked: true, active: active, hasLogin: true, archivedAt: archivedAt);

    test('an archived person with a backup, as the database sends them', () {
      final p = Person.fromMap({
        'id': 'deepak',
        'name': 'Deepak',
        'active': false,
        'auth_user_id': 'u9',
        'backup_id': 'saurav',
        'archived_at': '2026-10-20T07:00:00Z',
        'archived_by': 'shravan',
        'staff_roles': [],
      });
      expect(p.archived, isTrue);
      expect(p.inTeam, isFalse);
      expect(p.backupId, 'saurav');
      expect(p.archivedBy, 'shravan');
      expect(Person.fromMap({'id': 'a', 'name': 'Aryan', 'staff_roles': []}).inTeam, isTrue);
    });

    test('every picker offers the team only', () {
      final people = [
        person('aryan', 'Aryan', const ['r-sales']),
        person('gaurav', 'Gaurav', const ['r-sales']),
        person('pankaj', 'Pankaj', const ['r-inventory'], active: false),
        person('deepak', 'Deepak', const ['r-sales'], active: false, archivedAt: DateTime(2026, 10, 20)),
        person('akansha', 'Akansha', const ['r-doc']),
      ];
      expect([for (final p in teamOf(people)) p.id], ['aryan', 'gaurav', 'akansha']);
      expect([for (final p in teamOf(people, except: 'aryan')) p.id], ['gaurav', 'akansha']);
      // the hand-over offers those sharing a role first, then by name
      expect([for (final p in handOverChoices(people.first, people)) p.id], ['gaurav', 'akansha']);
    });

    test('open work in words', () {
      expect(openWorkWords(12, 30), '12 open leads and 30 open tasks');
      expect(openWorkWords(0, 1), '1 open task');
      expect(openWorkWords(1, 0), '1 open lead');
      expect(openWorkWords(0, 0), isNull);
    });

    test('the owner role keeps five rights, locked on that role only', () {
      const owner = Role(id: 'r1', key: 'owner', name: 'Owner', rights: [], isSystem: true, position: 1);
      const manager = Role(id: 'r2', key: 'manager', name: 'Manager', rights: [], isSystem: true, position: 2);
      const every = RightInfo(key: 'leads.all', area: 'leads', position: 1, label: 'Every lead', detail: '');
      const quotes = RightInfo(key: 'quotes.make', area: 'leads', position: 5, label: 'Quotes', detail: '');
      const marked = RightInfo(key: 'something.new', area: 'team', position: 9, label: 'New', detail: '', ownerLocked: true);
      expect(lockedOn(owner, every), isTrue);
      expect(lockedOn(owner, marked), isTrue);
      expect(lockedOn(owner, quotes), isFalse);
      expect(lockedOn(manager, every), isFalse);
      expect(lockedOn(null, every), isFalse);
      expect(ownerKeeps, {'leads.all', 'jobs.all', 'money.all', 'people.manage', 'settings.edit'});
    });

    test('a right for one person is switched on their page, not ticked on a role', () {
      final watch = RightInfo.fromMap({'key': 'leads.watch', 'area': 'leads', 'position': 3, 'label': 'Watch the sales team\'s leads', 'detail': '', 'scope': 'person'});
      final assign = RightInfo.fromMap({'key': 'leads.assign', 'area': 'leads', 'position': 5, 'label': 'Give leads', 'detail': ''});
      expect(watch.forPerson, isTrue);
      expect(assign.forPerson, isFalse);
      expect(RightInfo.fromMap({'key': 'leads.all', 'area': 'leads', 'label': 'Every lead', 'owner_locked': true}).ownerLocked, isTrue);
    });

    test('dates of the archive, and the archived tag', () {
      expect(shortDate(DateTime(2026, 10, 20), now: DateTime(2026, 11, 2)), '20 Oct');
      expect(shortDate(DateTime(2025, 10, 20), now: DateTime(2026, 11, 2)), '20 Oct 2025');
      expect(kindWords('ask'), 'Ask');
      expect(kindHelp('check'), startsWith('Check:'));
    });
  });
}
