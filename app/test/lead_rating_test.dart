import 'package:arka/modules/home/home_attention.dart' as home;
import 'package:arka/modules/leads/lead_rating.dart';
import 'package:arka/modules/leads/leads_models.dart';
import 'package:arka/modules/leads/leads_queue_models.dart';
import 'package:arka/modules/leads/leads_queue_words.dart';
import 'package:arka/modules/settings/settings_models.dart';
import 'package:arka/modules/settings/settings_words.dart';
import 'package:flutter_test/flutter_test.dart';

// Build 16, part D1 (docs/leads-visits-quotes.md, section 2): the lead rating as the app reads it, the Hot
// queue, the order inside a day, the Hot lead with no touch on Needs attention and the numbers in Settings.

/// An office time in 2026 as the instant it is (India time, 5 h 30 min ahead of UTC).
DateTime ist(int month, int day, int hour, int minute) => DateTime.utc(2026, month, day, hour, minute).subtract(const Duration(hours: 5, minutes: 30));

/// Friday 30 October 2026, 10:05 am office time.
final now = ist(10, 30, 10, 5);

QueueLead lead(String name, {String? rating, bool rated = true, String stage = 'contacted', String status = 'open', String? kind = 'follow_up', DateTime? next, int score = 0}) => QueueLead(
      id: name.toLowerCase().replaceAll(' ', '-'),
      name: name,
      stage: stage,
      status: status,
      nextKind: kind,
      nextAction: kind == null ? null : 'call',
      nextAt: next,
      score: score,
      hasRating: rated,
      rating: rating,
    );

const telecaller = QueueRights({'leads.new', 'leads.assign'});
const executive = QueueRights({'leads.assigned'});
const anjali = QueueViewer(rights: telecaller, meId: 'anjali');

List<String> names(List<QueueLead> l) => [for (final x in l) x.name];

void main() {
  group('reading the rating', () {
    test('a lead_list row carries the rating, its reasons, risks, what to ask and the last talk', () {
      final l = LeadRow.fromMap({
        'id': 'r',
        'name': 'Ritu Agrawal',
        'dots': 4,
        'rating': 'hot',
        'rating_why': {
          'why': ['Own house', 'Bill ₹3,800 a month'],
          'risks': ['Comparing other installers'],
          'ask': ['decides_by'],
        },
        'last_talk_at': '2026-11-02T06:10:00Z',
      });
      expect(l.hasRating, isTrue);
      expect(l.rating, 'hot');
      expect(l.ratingWhy, ['Own house', 'Bill ₹3,800 a month']);
      expect(l.ratingRisks, ['Comparing other installers']);
      expect(l.ratingAsk, ['decides_by']);
      expect(l.lastTalkAt, DateTime.utc(2026, 11, 2, 6, 10));
      expect(l.dots, 4);
    });

    test('a database from before Build 16 sends no rating: the dots stay', () {
      final l = LeadRow.fromMap({'id': 'r', 'name': 'Old', 'dots': 3});
      expect(l.hasRating, isFalse);
      expect(l.rating, isNull);
      expect(l.ratingWhy, isEmpty);
      final q = QueueLead.fromMap({'id': 'q', 'name': 'Old', 'dots': 3});
      expect(q.hasRating, isFalse);
      expect(LeadScoreMark.shows(hasRating: false, rating: null), isTrue);
    });

    test('a new lead nobody talked to has the rating column, empty: nothing shows', () {
      final q = QueueLead.fromMap({'id': 'q', 'name': 'New', 'dots': 1, 'rating': null});
      expect(q.hasRating, isTrue);
      expect(q.rating, isNull);
      expect(LeadScoreMark.shows(hasRating: true, rating: null), isFalse);
      expect(LeadScoreMark.shows(hasRating: true, rating: 'cold'), isTrue);
    });

    test('the words and pictures', () {
      expect([for (final r in ['hot', 'warm', 'cold', 'not_fit', null]) ratingWord(r)], ['Hot', 'Warm', 'Cold', 'Not a fit', null]);
      expect([for (final r in ['hot', 'warm', 'cold', 'not_fit']) ratingPicture(r)], ['flame', 'sun', 'snow', null]);
      expect(askWords('own_house'), 'own house?');
      expect(askWords('decides_by'), 'when they decide?');
      expect(spokeWords(ist(10, 30, 9, 40), now), 'Spoke today');
      expect(spokeWords(ist(10, 29, 17, 0), now), 'Spoke yesterday');
      expect(spokeWords(ist(10, 27, 12, 0), now), 'Last spoke Tue');
      expect(spokeWords(ist(10, 12, 12, 0), now), 'Last spoke 12 Oct');
    });
  });

  group('the Hot queue', () {
    test('comes after New for the telecaller and first for an executive, once the leads carry the rating', () {
      expect(queuesFor(telecaller, rated: true), [LeadQueue.dueNow, LeadQueue.fresh, LeadQueue.hot, LeadQueue.followUps, LeadQueue.visits, LeadQueue.nurture, LeadQueue.all]);
      expect(queuesFor(executive, rated: true), [LeadQueue.dueNow, LeadQueue.hot, LeadQueue.visits, LeadQueue.followUps, LeadQueue.quotes, LeadQueue.nurture, LeadQueue.all]);
      expect(queuesFor(telecaller).contains(LeadQueue.hot), isFalse);
      expect(queueWords[LeadQueue.hot], 'Hot');
    });

    test('holds the open leads rated Hot', () {
      bool inq(QueueLead l) => inQueue(l, LeadQueue.hot, now: now, viewer: anjali);
      expect(inq(lead('Hot', rating: 'hot', next: ist(10, 31, 11, 0))), isTrue);
      expect(inq(lead('Warm', rating: 'warm', next: ist(10, 31, 11, 0))), isFalse);
      expect(inq(lead('Paused', rating: 'hot', status: 'later', next: ist(11, 10, 11, 0))), isFalse);
      final counts = queueCounts([lead('A', rating: 'hot'), lead('B', rating: 'hot'), lead('C', rating: 'cold')], [LeadQueue.hot], now: now, viewer: anjali);
      expect(counts[LeadQueue.hot], 2);
    });
  });

  group('the order inside a day: Hot first, Warm second, Cold last', () {
    test('on the same day the rating comes before the time', () {
      final list = [
        lead('Cold early', rating: 'cold', next: ist(10, 30, 10, 30)),
        lead('Warm', rating: 'warm', next: ist(10, 30, 11, 0)),
        lead('Hot evening', rating: 'hot', next: ist(10, 30, 18, 0)),
        lead('Not a fit', rating: 'not_fit', next: ist(10, 30, 10, 10)),
        lead('No talk yet', next: ist(10, 30, 10, 20)),
      ]..sort((a, b) => compareQueue(a, b, now));
      expect(names(list), ['Hot evening', 'Warm', 'No talk yet', 'Cold early', 'Not a fit']);
    });

    test('a new lead waiting for its first call goes with the Hot ones, by time', () {
      final list = [
        lead('Hot', rating: 'hot', next: ist(10, 30, 19, 0)),
        lead('First call', stage: 'new', kind: 'first_call', next: ist(10, 30, 10, 8)),
        lead('Warm', rating: 'warm', next: ist(10, 30, 10, 30)),
      ]..sort((a, b) => compareQueue(a, b, now));
      expect(names(list), ['First call', 'Hot', 'Warm']);
    });

    test('late still comes first, and an earlier day before a later one', () {
      final list = [
        lead('Hot tomorrow', rating: 'hot', next: ist(10, 31, 11, 0)),
        lead('Cold today', rating: 'cold', next: ist(10, 30, 16, 0)),
        lead('Cold late', rating: 'cold', next: ist(10, 30, 9, 0)),
        lead('Hot late', rating: 'hot', next: ist(10, 29, 16, 0)),
      ]..sort((a, b) => compareQueue(a, b, now));
      expect(names(list), ['Hot late', 'Cold late', 'Cold today', 'Hot tomorrow']);
    });

    test('visits, the rest of today and Nurture keep to the clock; the rating only breaks a tie', () {
      final visits = [
        lead('Hot at 4', rating: 'hot', kind: 'visit', next: ist(10, 30, 16, 0)),
        lead('Warm at 11', rating: 'warm', kind: 'visit', next: ist(10, 30, 11, 0)),
      ];
      expect(names(queueLeads([for (final v in visits) QueueLead(id: v.id, name: v.name, stage: 'survey_booked', nextKind: 'visit', nextAction: 'site_visit', nextAt: v.nextAt, hasRating: true, rating: v.rating)],
          LeadQueue.visits, now: now, viewer: anjali)), ['Warm at 11', 'Hot at 4']);
      final at = ist(10, 30, 15, 0);
      final tie = [lead('Cold', rating: 'cold', next: at), lead('Hot', rating: 'hot', next: at)]..sort((a, b) => compareQueue(a, b, now, byRating: false));
      expect(names(tie), ['Hot', 'Cold']);
      final sections = queueSections([
        lead('Now', rating: 'cold', next: ist(10, 30, 10, 30)),
        lead('Evening hot', rating: 'hot', next: ist(10, 30, 18, 0)),
        lead('Noon cold', rating: 'cold', next: ist(10, 30, 12, 0)),
      ], LeadQueue.dueNow, now: now, viewer: anjali);
      expect(names(sections[1].leads), ['Noon cold', 'Evening hot']);
    });

    test('before Build 16 the order is as it was: time, then the lead score', () {
      final at = ist(10, 30, 11, 0);
      final list = [
        lead('Later', rated: false, next: ist(10, 30, 12, 0), score: 5),
        lead('Weak', rated: false, next: at, score: 1),
        lead('Strong', rated: false, next: at, score: 4),
      ]..sort((a, b) => compareQueue(a, b, now));
      expect(names(list), ['Strong', 'Weak', 'Later']);
    });
  });

  group('a Hot lead nobody touched, on Needs attention', () {
    test('comes right after the late first calls, and says since when', () {
      final items = [
        const AttentionItem(kind: 'attempt_overdue', leadName: 'F', lateMinutes: 30),
        AttentionItem(kind: 'hot_quiet', leadName: 'H', ownerName: 'Aryan', lateMinutes: 60, detail: {'touched_at': ist(10, 28, 11, 0).toIso8601String()}),
        const AttentionItem(kind: 'first_call_late', leadName: 'A', lateMinutes: 10),
      ];
      expect(attentionGroups(items).map((g) => g.key), ['first_call_late', 'hot_quiet', 'attempt_overdue']);
      expect(attentionTitle('hot_quiet'), 'Hot leads not touched');
      expect(attentionLine(items[1], now), 'with Aryan · no touch since Wed');
      expect(home.attentionTitle('hot_quiet', 2), '2 Hot leads not touched');
    });
  });

  group('the numbers in Settings, Sales', () {
    test('the rating group reads the defaults and words the bill in rupees', () {
      final s = SalesSettings(const {});
      expect(s.number(const ['rating', 'bill_min']), 2500);
      expect(s.number(const ['rating', 'hot_quiet_minutes']), 540);
      expect(unitWords(2500, 'rupees'), '₹2,500');
      expect(unitWords(150000, 'rupees'), '₹1,50,000');
      final group = salesGroups.firstWhere((g) => g.title == 'Lead rating');
      expect(group.items.map((i) => i.title), ['Fit', 'Hot', 'Cold']);
      expect(group.items.first.summary(s), 'Own house and a bill of ₹2,500 a month or more');
      final quiet = salesGroups.expand((g) => g.items).firstWhere((i) => i.title == 'A Hot lead not touched');
      expect(quiet.summary(s), 'After 1 working day with no touch');
    });

    test('a rating edit sends the whole rating with its defaults', () {
      final s = SalesSettings(const {});
      final patch = s.patch({const ['rating', 'cold_quiet_days']: 30});
      expect((patch['rating'] as Map)['cold_quiet_days'], 30);
      expect((patch['rating'] as Map)['bill_min'], 2500);
      expect(patch.keys, ['rating']);
    });
  });
}
