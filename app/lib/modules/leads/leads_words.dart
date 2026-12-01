/// The words the Leads screens show for the database's keys (supabase/SCHEMA.md), in the glossary's terms
/// (docs/build-14.md, section 1): Nurture for `later`, Disqualified for `not_a_fit`, Connected for
/// `talked`, Tentative for `pencilled`, Next action, Lead score, Booking amount. The app never shows a raw
/// database value: every value has its words here.
class LeadWords {
  static const stageOrder = ['new', 'contacted', 'survey_booked', 'survey_done', 'quote_sent', 'won'];

  static const stages = {
    'new': 'New',
    'contacted': 'Contacted',
    'survey_booked': 'Visit booked',
    'survey_done': 'Visit done',
    'quote_sent': 'Quote sent',
    'won': 'Won',
  };

  static const statuses = {'open': 'Open', 'later': 'Nurture', 'lost': 'Lost', 'not_a_fit': 'Disqualified', 'won': 'Won'};

  static const payWays = {
    'not_asked': 'Not asked yet',
    'own_funds': 'Own funds',
    'bank_loan': 'Bank loan',
    'not_decided': 'Not decided',
  };

  static const sources = {
    'call': 'Call',
    'walk_in': 'Walk-in',
    'whatsapp': 'WhatsApp',
    'website': 'Website form',
    'ivr': 'IVR call',
    'referral': 'Referral',
    'camp': 'Camp',
    'meta_form': 'Meta lead form',
    'indiamart': 'IndiaMART',
    'justdial': 'JustDial',
    'list': 'List',
    'old_crm': 'Old CRM',
    'other': 'Other',
  };

  /// The source in one word, for the "who" column of the activity ("Website").
  static const sourcesShort = {
    'call': 'Call',
    'walk_in': 'Walk-in',
    'whatsapp': 'WhatsApp',
    'website': 'Website',
    'ivr': 'IVR',
    'referral': 'Referral',
    'camp': 'Camp',
    'meta_form': 'Meta form',
    'indiamart': 'IndiaMART',
    'justdial': 'JustDial',
    'list': 'List',
    'old_crm': 'Old CRM',
    'other': 'Other',
  };

  /// The disposition of a call, one tap on the outcome sheet. `missed` is a call from the customer that
  /// nobody answered (written by the call log, never picked).
  static const callResults = {
    'talked': 'Connected',
    'no_answer': 'No answer',
    'busy': 'Busy',
    'switched_off': 'Switched off',
    'call_back': 'Call back requested',
    'wrong_number': 'Wrong number',
    'missed': 'Missed call',
  };

  /// The dispositions offered on the outcome sheet, in the board's order.
  static const pickableResults = ['talked', 'no_answer', 'busy', 'switched_off', 'call_back', 'wrong_number'];

  /// Results that mean nobody spoke: these tries fold into one line a day on the activity.
  static const unanswered = ['no_answer', 'busy', 'switched_off'];

  static const visitResults = {'met': 'Met', 'couldnt_meet': "Couldn't meet"};

  /// Picks under the box. Not answering, Price, Comparing quotes, Replied on WhatsApp and Asked for the
  /// quote or visit count in the lead score; the rest only save typing.
  static const tags = {
    'asked_quote_or_visit': 'Asked for the quote or visit',
    'not_answering': 'Not answering',
    'wants_time': 'Wants time',
    'price': 'Price',
    'loan': 'Loan',
    'family_decides': 'Decides with family',
    'comparing': 'Comparing quotes',
    'replied_whatsapp': 'Replied on WhatsApp',
    'wrong_number': 'Wrong number',
    'load_enhancement': 'Load enhancement',
    'subsidy': 'Subsidy',
    'saw_panels': 'Saw the panels',
    'ready_to_book': 'Ready to book',
    'family_money': 'Waiting on family or money',
    'agreement_copy': 'Agreement copy',
    'worry_answered': 'Answered the worry',
  };

  static const callTags = ['asked_quote_or_visit', 'price', 'family_decides', 'comparing', 'loan'];
  static const noteTags = ['not_answering', 'wants_time', 'price', 'loan', 'family_decides', 'comparing', 'replied_whatsapp', 'wrong_number'];

  /// The picks after a connected call, as the outcome sheet offers them.
  static const connectedPicks = ['comparing', 'family_decides', 'load_enhancement', 'price', 'subsidy', 'loan'];

  /// The picks after an office or site visit.
  static const visitPicks = ['saw_panels', 'load_enhancement', 'ready_to_book', 'price', 'agreement_copy'];

  static const helpAsks = {
    'try_office_number': 'Try from the office number',
    'remind_take_call': 'Remind them to take my call',
    'find_visit_time': 'Find a new visit time',
    'check_interest': 'Check if they are still interested',
    'other': 'Something else, in my note',
    // Build 19: Hand back, Try once
    'try_once': 'Try once',
  };

  static const checkWhat = {
    'roof_strength': 'Roof strength',
    'structure_height': 'Structure height',
    'shadow_area': 'Shadow and usable area',
    'cable_route': 'Cable route and inverter spot',
    'earthing': 'Earthing',
    'customer_request': "The customer's request",
    'other': 'Something else, in the note',
  };

  static const checkResults = {
    'feasible': 'Feasible',
    'feasible_with_changes': 'Feasible with changes',
    'not_feasible': 'Not feasible',
  };

  static const slots = {'morning': 'Morning', 'afternoon': 'Afternoon', 'evening': 'Evening'};

  static const visitStatuses = {
    'pencilled': 'Tentative',
    'confirmed': 'Confirmed',
    'met': 'Met',
    'couldnt_meet': "Couldn't meet",
    'done': 'Survey done',
    'cancelled': 'Called off',
  };

  static const temperatures = {'hot': 'Hot', 'warm': 'Warm', 'cold': 'Cold'};

  static const basis = {'before_survey': 'Before survey', 'measured': 'Measured at the survey'};
  static const madeHow = {'call': 'Call', 'visit': 'Visit', 'whatsapp': 'WhatsApp', 'office': 'Office'};

  static const discoms = ['Torrent Power', 'DVVNL'];

  /// The DISCOM in one word, as the office says it ("at Torrent").
  static const discomShort = {'Torrent Power': 'Torrent', 'DVVNL': 'DVVNL'};

  static const roofs = {'rcc': 'Flat RCC', 'tin_shed': 'Tin shed', 'tiled': 'Tiled'};

  /// The roof in a sentence of the activity: "Flat roof, about 420 sq ft without shade".
  static const roofsShort = {'rcc': 'Flat roof', 'tin_shed': 'Tin shed', 'tiled': 'Tiled roof'};
  static const phases = {'single': 'Single', 'three': 'Three'};
  static const systemTypes = {'on_grid': 'On-grid', 'hybrid': 'Hybrid', 'off_grid': 'Off-grid'};
  static const subsidies = {'central_and_state': 'Central and UP state', 'central_only': 'Central only', 'none': 'None'};
  static const panelCells = {'mono_perc': 'Mono PERC', 'topcon': 'TOPCon'};
  static const panelModules = {'glass_glass_bifacial': 'Glass-glass bifacial', 'glass_backsheet': 'Glass-backsheet'};
  static const inverterTypes = {'on_grid_string': 'On-grid string', 'hybrid': 'Hybrid', 'micro': 'Micro'};
  static const materials = {'hdg': 'Hot-dip galvanised (HDG)', 'gi': 'Pre-galvanised (GI), the normal one', 'zam': 'ZAM coated steel'};
  static const mountings = {'standard': 'Standard', 'elevated': 'Elevated, walkway under'};
  static const heights = {'4x6': '4x6 ft', '6x8': '6x8 ft', '8x10': '8x10 ft', 'custom': 'Custom'};
  static const batteryTypes = {'lfp': 'LFP lithium', 'tubular': 'Tubular lead-acid'};

  /// How the booking amount came in.
  static const tokenModes = {'upi': 'UPI QR', 'cash': 'Cash'};

  static const quoteStatuses = {'not_sent': 'Not sent', 'sent': 'Sent', 'booked': 'Booked', 'lost': 'Lost'};
  static const sentHow = {'quote_maker': 'from Quote Maker', 'whatsapp': 'on WhatsApp', 'by_hand': 'by hand'};

  static const firstTasks = {
    'understand_call': 'Call to understand what they want',
    'quote': 'Make the quote',
    'visit': 'Visit',
  };

  /// The reasons on the Lost list (Module 1); anything else is typed in.
  static const lostReasons = [
    'Price',
    'Went with a competitor',
    'Roof or shadow',
    'Low bill',
    'Family said no',
    'Loan rejected',
    'Not reachable',
    'Postponed',
  ];

  /// The reasons a lead is Disqualified (not a fit for rooftop solar under the scheme).
  static const notAFitReasons = ['Rented house', 'Roof cannot take the panels', 'Outside the area we serve', 'Wrong number'];

  // ------------------------------------------------------------------ Build 14: next action and logging

  /// What the next action is (tasks.action, lead_log's p_next type).
  static const actions = {
    'call': 'Call',
    'whatsapp': 'WhatsApp',
    'site_visit': 'Site visit',
    'office_meeting': 'Office meeting',
    'quote': 'Quote',
    'other': 'Other',
  };

  /// The next action types offered on the Next action sheet, with Nurture as the sixth.
  static const nextTypes = ['call', 'whatsapp', 'site_visit', 'office_meeting', 'quote', 'nurture'];

  /// The next action types offered on the Log sheet.
  static const logNextTypes = ['call', 'whatsapp', 'site_visit', 'office_meeting', 'quote'];

  /// The words for a next action type in a sentence: "Call on Fri 6 Nov".
  static const actionVerbs = {
    'call': 'Call',
    'whatsapp': 'WhatsApp',
    'site_visit': 'Site visit',
    'office_meeting': 'Office meeting',
    'quote': 'Quote',
    'other': 'To do',
    'nurture': 'Nurture',
    'collect_booking': 'Collect the booking',
  };

  /// What a task kind is, when its action is not known (older rows).
  static const kindActions = {
    'first_call': 'call',
    'understand_call': 'call',
    'follow_up': 'call',
    'call_back': 'call',
    'call_before_visit': 'call',
    'find_number': 'call',
    'whatsapp': 'whatsapp',
    'visit': 'site_visit',
    'assign_visit': 'site_visit',
    'meeting': 'office_meeting',
    'quote': 'quote',
  };

  /// The kinds of task, in words, for a line such as "counted on the follow-up".
  static const taskKinds = {
    'first_call': 'first call',
    'understand_call': 'call to understand',
    'follow_up': 'follow-up',
    'call_back': 'call back',
    'call_before_visit': 'call before the visit',
    'find_number': 'number to find',
    'whatsapp': 'WhatsApp',
    'meeting': 'office meeting',
    'visit': 'visit',
    'assign_visit': 'visit to assign',
    'quote': 'quote',
    'collect_booking': 'booking to collect',
    'visit_feedback': 'visit feedback',
  };

  /// Why a next action moves (task_move's reason, or the reason on lead_log's p_next). Build 18 (solution,
  /// section 21): three ways; not reachable is a try made from the phone, never a move.
  static const moveReasons = ['The customer asked', 'My day is full', 'Waiting on our side'];

  /// task_move's p_kind for a reason (the old phones' words too).
  static const moveKinds = {
    'The customer asked': 'customer',
    'Customer asked': 'customer',
    'My day is full': 'mine',
    'My schedule': 'mine',
    'Waiting on our side': 'waiting',
    'Waiting on a document': 'waiting',
  };

  /// The line under each way to move.
  static const moveLines = {
    'customer': 'Right after a talk with the customer: the day they gave, up to 30 days',
    'mine': 'Once for each follow-up, to the next working day; it stays late from its first day',
    'waiting': 'It waits for the quote or the technical check, and comes back when that is done',
  };

  /// What the Log sheet records, the type first.
  static const logKinds = {
    'call': 'Call',
    'whatsapp_call': 'WhatsApp call',
    'whatsapp': 'WhatsApp chat',
    'site_visit': 'Site visit',
    'office_visit': 'Office visit',
    'note': 'Note',
  };

  /// What went on WhatsApp (lead_log's p_details.sent), in words.
  static const sentItems = {
    'brochure': 'the brochure',
    'quote': 'the quote',
    'bill_ask': 'the bill ask',
    'documents_list': 'the documents list',
    'visit_confirm': 'the visit time',
    'nurture': 'a check-in',
    'referral_ask': 'the referral ask',
    'intro': 'the introduction',
  };

  /// The qualifying answers a connected call fills in when they are missing, in the order they are asked.
  static const answerLabels = {
    'monthly_bill': 'Monthly bill',
    'own_house': 'Own house',
    'discom': 'DISCOM',
    'sanctioned_kw': 'Sanctioned load',
    'pay_way': 'Payment',
    'decider': 'Who decides',
    'decides_by': 'Decides by',
    'worry': 'Main worry',
    'roof_type': 'Roof',
  };

  // ------------------------------------------------------------------ Build 15

  /// What the customer said after a connected call (note 24; lead_next_proposal's p_said and lead_log's
  /// p_details.said), in the order the outcome sheet offers them.
  // Build 16 (D2): the first call form (solution section 12); the system types are the requirement's (above)
  static const structures = {'hot_dip': 'Hot-dip galvanised', 'zam': 'ZAM coated', 'pre_galvanised': 'Pre-galvanised'};
  static const registries = {'own_name': 'Applicant\'s name', 'family_name': 'Family member', 'none': 'No registry'};
  static const decidesWhen = {'this_month': 'This month', 'one_to_three_months': '1 to 3 months', 'later': 'Later'};
  static const precheckVerdicts = {'fine': 'Loan looks fine', 'note': 'Loan possible, with a note', 'no': 'Loan will not work'};
  static const firstCallPayWays = {'own_funds': 'Own funds', 'bank_loan': 'Bank loan', 'not_decided': 'Not decided'};
  static const firstCallMusts = {'monthly_bill': 'the bill', 'own_house': 'own house', 'pay_way': 'how they pay', 'decides_by': 'when they decide'};

  // Build 16 (D3): closing a lead with a reason (solution section 13)
  static const closeGroups = {
    'price': 'Price',
    'competitor': 'Competitor',
    'timing': 'Timing',
    'interest': 'Interest',
    'finance': 'Finance',
    'eligibility': 'Eligibility',
    'site': 'Site',
    'contact': 'Contact',
    'our_side': 'Our side',
    'other': 'Other',
  };
  static const closesAs = {'lost': 'Lost', 'nurture': 'Nurture', 'disqualified': 'Disqualified'};
  static const whyBought = {'price': 'Price', 'brand': 'Brand', 'known_person': 'A known person', 'faster': 'Faster'};
  static const papersMissing = {'registry': 'Registry', 'itr': 'ITR', 'both': 'Both'};

  /// Where the customer stands after a Connected call (Build 18, solution section 21): a must, and it sets
  /// the next action.
  static const saidPicks = [
    'ready_to_book',
    'wants_visit',
    'wants_quote',
    'thinking',
    'family_money',
    'comparing',
    'call_later',
    'not_interested',
  ];

  static const said = {
    'ready_to_book': 'Ready to book',
    'wants_visit': 'Wants a visit',
    'wants_quote': 'Wants a quote or a new price',
    'thinking': 'Thinking it over',
    'family_money': 'Waiting on family or money',
    'comparing': 'Comparing other installers',
    'call_later': 'Call me on a day',
    'not_interested': 'Not interested',
  };

  /// The line under each pick: what it leads to.
  static const saidLines = {
    'ready_to_book': 'Collect the booking amount within 3 days',
    'wants_visit': 'Book the site visit now',
    'wants_quote': 'The quote, or a revised one',
    'thinking': 'A call on the day they will decide',
    'family_money': 'A call in 2 days; shown as a risk',
    'comparing': 'A call tomorrow; shown as a risk',
    'call_later': 'Pick the day they gave',
    'not_interested': 'Nurture for later, or Lost with the reason',
  };

  /// The reason a pick gives when its next follow-up is not the one the plan proposed.
  static const saidReasons = {
    'ready_to_book': 'Ready to book',
    'wants_visit': 'Wants a visit',
    'wants_quote': 'Wants a quote or a new price',
    'thinking': 'Decides that day',
    'family_money': 'Waiting on family or money',
    'comparing': 'Comparing other installers',
    'call_later': 'Customer asked to be called then',
    'not_interested': 'Not interested now',
  };

  /// The qualifying answers in a sentence (note 25): "Still to ask: the bill, the DISCOM and how they pay".
  static const missingWords = {
    'monthly_bill': 'the bill',
    'monthly_units': 'the units',
    'own_house': 'own house or rented',
    'discom': 'the DISCOM',
    'sanctioned_kw': 'the sanctioned load',
    'phase': 'the phase',
    'name_on_bill': 'the name on the bill',
    'consumer_no': 'the consumer number',
    'pay_way': 'how they pay',
    'decider': 'who decides',
    'decides_by': 'when they decide',
    'worry': 'the main worry',
    'roof_type': 'the roof',
  };

  /// The documents of a lead (note 36): only the bill before booking, the rest when the customer offers.
  static const documentKinds = {
    'bill': 'Electricity bill',
    'aadhaar_front': 'Aadhaar, front',
    'aadhaar_back': 'Aadhaar, back',
    'pan': 'PAN card',
    'passbook': 'Passbook or cancelled cheque',
    'photo': 'Photo',
  };

  /// The documents a customer may offer before booking, as Add one offers them.
  static const offeredKinds = ['aadhaar_front', 'aadhaar_back', 'pan', 'passbook'];

  /// The six groups of survey photos (surveys.photos), with what each shows and how many it wants.
  static const surveyGroups = ['house_front', 'roof_corners', 'shade_objects', 'meter_bill', 'board_inverter', 'earthing_cable'];

  static const surveyGroupNames = {
    'house_front': 'House front',
    'roof_corners': 'Roof, 4 corners',
    'shade_objects': 'Shade and objects',
    'meter_bill': 'Meter and bill',
    'board_inverter': 'Board and inverter spot',
    'earthing_cable': 'Earthing and cable',
  };

  static const surveyGroupLines = {
    'house_front': 'Becomes the job picture',
    'roof_corners': 'Surface and parapet',
    'shade_objects': 'Tank, stair room, trees',
    'meter_bill': 'Meter number must show',
    'board_inverter': 'Main board, inverter wall',
    'earthing_cable': 'Pit spot and cable route',
  };

  static const surveyGroupWants = {
    'house_front': 1,
    'roof_corners': 4,
    'shade_objects': 2,
    'meter_bill': 2,
    'board_inverter': 2,
    'earthing_cable': 2,
  };

  /// The survey's result and how keen the customer is, on "How did it go?".
  static const surveyResults = {'feasible': 'Feasible', 'feasible_with_fixes': 'Fixes needed', 'not_feasible': 'Not feasible'};
  static const keen = {'hot': 'Hot', 'warm': 'Warm', 'cold': 'Cold'};

  /// Who makes the quote after the survey (survey_record's p_quote_by).
  static const quoteBy = {'me': 'Me', 'office': 'Office queue', 'none': 'No quote'};

  /// How a quote went to the customer (quote_mark_sent's p_how).
  static const sendHow = {'whatsapp': 'On WhatsApp', 'by_hand': 'By hand'};

  /// Where a quote task stands (tasks.progress, note 32), for a key the database may write.
  static const quoteProgress = {
    'requirement': 'Requirement to confirm',
    'requirement_saved': 'Requirement saved, quote to send',
    'quote_made': 'Quote made, to send',
    'quote_saved': 'Quote made, to send',
    'quote_attached': 'Quote and its file in, to send',
    'sent': 'Quote sent',
    'revise': 'Revise the quote',
  };

  /// A line the database wrote, in the glossary's words (Later is Nurture, Not a fit is Disqualified,
  /// Talked is Connected, Pencilled in is Tentative, the token is the booking amount, the next step is the
  /// next action).
  static String glossary(String line) {
    var s = line;
    const swaps = [
      ('Back from Later', 'Back from Nurture'),
      ('Later until', 'Nurture until'),
      ('Later,', 'Nurture,'),
      ('Not a fit', 'Disqualified'),
      ('not a fit', 'disqualified'),
      (': Talked', ': Connected'),
      ('(pencilled in)', '(tentative)'),
      ('Pencilled in', 'Tentative'),
      ('pencilled in', 'tentative'),
      ('Token', 'Booking amount'),
      ('token', 'booking amount'),
      ('Next step', 'Next action'),
      ('next step', 'next action'),
    ];
    for (final (from, to) in swaps) {
      s = s.replaceAll(from, to);
    }
    return s;
  }

  /// The field names of a details line, in words.
  static const fieldWords = {
    'phones': 'number',
    'second_contact_name': 'second contact',
    'second_contact_phone': 'second number',
    'own_house': 'own house',
    'name_on_bill': 'name on the bill',
    'names_match': 'names match',
    'monthly_bill': 'monthly bill',
    'monthly_units': 'monthly units',
    'discom': 'DISCOM',
    'consumer_no': 'consumer number',
    'sanctioned_kw': 'sanctioned load',
    'roof_type': 'roof',
    'shadow_free_sqft': 'shade-free area',
    'pay_way': 'payment',
    'loan_bank': 'bank',
    'decider': 'who decides',
    'decides_by': 'decides by',
    'wanted_by': 'wanted by',
    'lat': 'pin',
    'lng': 'pin',
    'landmark': 'landmark',
    'best_time': 'best time to call',
  };

  /// The word for a key, or the key in plain words when the list does not have it.
  static String of(Map<String, String> words, String? key) {
    if (key == null || key.isEmpty) return '';
    return words[key] ?? plain(key);
  }

  static String plain(String key) {
    final t = key.replaceAll('_', ' ');
    return t.isEmpty ? t : t[0].toUpperCase() + t.substring(1);
  }
}

/// Build 16 (F2 and the quote desk): the words of End the meeting and of quote requests.
class MeetingWords {
  /// The photos a meeting must have (solution, section 15), by survey group, with how many.
  static const photoMusts = {'house_front': 1, 'roof_corners': 2, 'meter_bill': 1};

  static const photoMustNames = {
    'house_front': 'House front',
    'roof_corners': 'The roof, from two corners',
    'meter_bill': 'The meter with the main board',
  };

  /// The one way out: why the customer did not allow photos.
  static const noPhotos = {
    'price_first': 'Wants the price first',
    'roof_locked': 'The roof is locked or cannot be reached',
    'another_day': 'Asked us to come another day',
    'other': 'Other',
  };

  static const ready = {'ready': 'Ready to book', 'needs_time': 'Needs time', 'not_now': 'Not now'};

  /// When a customer who needs time decides.
  static const decides = {'week': 'This week', 'fortnight': 'In 15 days', 'pick': 'Pick a day'};

  /// Who makes the quote after the meeting.
  static const quoteBy = {
    'now': 'Make it now',
    'me': 'I finish it later',
    'office': 'The office makes it',
  };

  static const quoteByLines = {
    'now': 'The price, the PDF and WhatsApp, before you leave',
    'me': 'A task in your My Day',
    'office': 'Due in 24 hours, or urgent in 6 or 2, with a note',
  };

  /// Who sends the finished quote to the customer (quote_requests.send_by).
  static const sendBy = {'asker': 'Back to me, I send it', 'maker': 'The maker sends it'};

  /// When a quote request is due, in the words of quote_request_due (solution, section 7).
  static const requestDue = '24 hours is the same time the next working day. 6 or 2 office hours marks it urgent and rings the quote desk.';
  static const requestUrgent = 'Urgent: due in office hours.';

  /// A quote request's state.
  static const states = {
    'asked': 'Asked',
    'making': 'Being made',
    'ready': 'Ready to send',
    'sent': 'Sent',
    'cancelled': 'Called off',
  };
}

// Build 20 (docs/leads-visits-quotes.md, section 25): after the visit.

/// The kinds of concern, in their order on the sheet.
const concernWords = <String, String>{
  'price': 'Price',
  'trust': 'Trust',
  'money': 'Loan or money',
  'family': 'Family to decide',
  'technical': 'Technical',
  'other': 'Other',
};

/// Why an executive asks for a cover call.
const coverWhy = <String, String>{
  'at_site': 'At a site all day',
  'no_pickup': 'Does not pick up my calls',
  'asked_office': 'Asked for the office',
};

/// Why a lead is given up.
const giveUpWhy = <String, String>{
  'too_far': 'Too far',
  'wants_other': 'The customer wants someone else',
  'long_leave': 'On long leave',
  'other': 'Something else',
};

/// What to ask on a feedback call: three lines, shown only on a tap.
const feedbackAsk = [
  'Thank them for their time.',
  'Was the system and the price explained clearly?',
  'Is anything holding them back?',
];
