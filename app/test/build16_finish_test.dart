import 'package:arka/modules/leads/lead_location_ui.dart' show leadsForLocation;
import 'package:arka/modules/leads/lead_progress.dart';
import 'package:arka/modules/leads/lead_rules.dart';
import 'package:arka/modules/leads/leads_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screenshots/leads_page_fakes.dart';

// Build 16, finishing (request R41): the last rules of docs/leads-visits-quotes.md built into the app.

VisitBooking _visit(String id, String at, String status, {String? missed}) => VisitBooking.fromMap({
      'id': id,
      'lead_id': rituId,
      'day': at.substring(0, 10),
      'slot': 'morning',
      'visit_at': at,
      'status': status,
      if (missed != null) 'missed_reason': missed,
    });

SurveyFacts _survey(String at, {String? noPhotos}) => SurveyFacts.fromMap({
      'id': 's-$at',
      'lead_id': rituId,
      'done_at': at,
      'done_by': 'aryan',
      'photos': const {},
      'eligibility': const {},
      if (noPhotos != null) 'no_photos_reason': noPhotos,
    });

LeadPage _page({List<VisitBooking>? visits, List<SurveyFacts>? surveys}) {
  final p = rituPage();
  return LeadPage(
    lead: p.lead,
    tasks: p.tasks,
    visits: visits ?? p.visits,
    checks: p.checks,
    lines: p.lines,
    quotes: p.quotes,
    timeline: p.timeline,
    help: p.help,
    helperIds: p.helperIds,
    jobs: p.jobs,
    surveys: surveys ?? p.surveys,
  );
}

LeadRow _row(String id, String name, {String? area, double? lat, String? phone}) => LeadRow.fromMap({
      'id': id,
      'name': name,
      'stage': 'new',
      'status': 'open',
      'source': 'call',
      if (area != null) 'area': area,
      if (lat != null) 'lat': lat,
      if (lat != null) 'lng': 78.0,
      'phones': [if (phone != null) phone],
    });

void main() {
  test('a visit that was not done is the one to book again, while no other visit is open', () {
    final missed = _visit('v2', '2026-11-20T06:30:00Z', 'couldnt_meet', missed: 'not_there');
    final earlier = _visit('v1', '2026-11-10T06:30:00Z', 'cancelled');
    expect(missedVisit([earlier, missed])?.id, 'v2');
    expect(missedVisitWords(missed!), 'the customer was not there');
    expect(missedVisitWords(_visit('v3', '2026-11-20T06:30:00Z', 'couldnt_meet', missed: 'not_reachable')), 'the customer could not be reached');
    // booked again: nothing to offer
    expect(missedVisit([missed, _visit('v4', '2026-11-25T06:30:00Z', 'confirmed')]), isNull);
    // met after the missed one: nothing to offer
    expect(missedVisit([missed, _visit('v5', '2026-11-22T06:30:00Z', 'met')]), isNull);
    expect(missedVisit(const []), isNull);
  });

  test('a meeting without photos shows in Progress, and the quote after it is an estimate with the roof not seen', () {
    final page = _page(visits: [_visit('v1', '2026-11-20T06:30:00Z', 'met')], surveys: [_survey('2026-11-20T07:30:00Z', noPhotos: 'price_first')]);
    final line = progressLines(page, now: DateTime.utc(2026, 11, 26, 6), name: (id) => id == 'aryan' ? 'Aryan' : 'someone').firstWhere((l) => l.name == 'Site visit');
    expect(line.text, endsWith(', no photos, customer did not allow'));
    final after = QuoteRow.fromMap({'id': 'q1', 'status': 'sent', 'is_estimate': true, 'made_at': '2026-11-20T09:00:00Z'});
    final before = QuoteRow.fromMap({'id': 'q0', 'status': 'sent', 'is_estimate': true, 'made_at': '2026-11-18T09:00:00Z'});
    expect(roofNotSeen(page, after), isTrue);
    expect(roofNotSeen(page, before), isFalse);
    final withPhotos = _page(visits: [_visit('v1', '2026-11-20T06:30:00Z', 'met')], surveys: [_survey('2026-11-20T07:30:00Z')]);
    expect(roofNotSeen(withPhotos, after), isFalse);
    expect(progressLines(withPhotos, now: DateTime.utc(2026, 11, 26, 6), name: (_) => 'Aryan').firstWhere((l) => l.name == 'Site visit').text,
        isNot(contains('no photos')));
  });

  test('Share to Arka with no lead open: the leads to pick from, the ones with no location first', () {
    final leads = [
      _row('a', 'Ritu Agrawal', area: 'Sikandra', lat: 27.2),
      _row('b', 'Komal Sinha', area: 'Kamla Nagar', phone: '+91 98111 70101'),
      _row('c', 'Anil Verma', area: 'Sikandra'),
    ];
    expect([for (final l in leadsForLocation(leads, '')) l.id], ['c', 'b', 'a']);
    expect([for (final l in leadsForLocation(leads, 'sikandra')) l.id], ['c', 'a']);
    expect([for (final l in leadsForLocation(leads, '70101')) l.id], ['b']);
    expect(leadsForLocation(leads, 'nobody'), isEmpty);
  });
}
