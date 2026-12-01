// Who sees what in the frame of the app and on the day's screens, from the person's rights (their roles'
// rights and the ones given to them alone). The database decides every rule; these only choose which
// tabs, cards and buttons to show, so nobody is offered what the database would refuse
// (docs/build-15.md, 2 and 5.4; testing notes 43, 44, 46 and "13 Nov 2026: roles and their powers").

/// The rights that open the Leads section. `customers.edit` sits in the leads area of the roles editor but
/// is a jobs right too (the Operations manager keeps it), so it does not open Leads.
const Set<String> leadRights = {
  'leads.all',
  'leads.new',
  'leads.watch',
  'leads.assigned',
  'leads.assign',
  'leads.sales_team',
};

/// View everything (read only): the Founder's right.
const String viewAllRight = 'view.all';

/// The rights that only let a person see, or decide attendance requests, never change a lead, a job or
/// money. Someone who holds View everything and nothing beyond these is read only everywhere else.
const Set<String> _lookOnlyRights = {
  viewAllRight,
  'attendance.view_all',
  'attendance.approve',
  'money.view',
  'documents.view',
  'tasks.watch',
};

/// The Leads tab and the lead pages of the sidebar: a lead right, or View everything (the Founder sees
/// every tab). The Operations manager has none (13 Nov 2026).
bool opensLeads(Set<String> rights) => rights.contains(viewAllRight) || rights.any(leadRights.contains);

/// A holder of View everything with no right that changes anything: every screen, no button that changes
/// a record (docs/build-15.md, 2).
bool readOnlyRights(Set<String> rights) => rights.contains(viewAllRight) && rights.difference(_lookOnlyRights).isEmpty;

/// The leads side of Needs attention (note 43): the CEO (Every lead), the Founder, and Anjali for the
/// sales team (Watch the sales team's leads).
bool seesLeadsAttention(Set<String> rights) =>
    rights.contains('leads.all') || rights.contains('leads.watch') || rights.contains(viewAllRight);

/// The jobs side of Needs attention (note 43, job_attention): Every job, View everything, or Give tasks and
/// plan trips (the CEO, the Founder, the Operations manager and the Document coordinator).
bool seesJobsAttention(Set<String> rights) =>
    rights.contains('jobs.all') || rights.contains(viewAllRight) || rights.contains('tasks.give');

/// Either side of Needs attention.
bool seesAttention(Set<String> rights) => seesLeadsAttention(rights) || seesJobsAttention(rights);

/// The Today feed (note 44, today_feed): View everything, and the CEO (the owner role).
bool seesTodayFeed(Set<String> rights, {Iterable<String> roleKeys = const []}) =>
    rights.contains(viewAllRight) || roleKeys.contains('owner');

/// Last seen and a person's day of stops (note 46, team_last_seen): Everyone's attendance or View everything;
/// since Build 20 also Live location.
bool seesLastSeen(Set<String> rights) => rights.contains('attendance.view_all') || rights.contains(viewAllRight) || seesLive(rights);

/// Live location (Build 20, piece G; R88): the map live, the office phones after check-out, and the switch. The
/// right location.live alone, which only the owner role has; View everything does not count for it.
bool seesLive(Set<String> rights) => rights.contains('location.live');
