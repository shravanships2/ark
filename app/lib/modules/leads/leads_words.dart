/// The words the Leads screens show for the database's keys (supabase/SCHEMA.md), in the glossary's terms
/// (docs/build-14.md, section 1): Nurture for `later`, Disqualified for `not_a_fit`, Connected for
/// `talked`, Tentative for `pencilled`, Next action, Lead score, Booking amount. The app never shows a raw
/// database value: every value has its words here.
class LeadWords {
  static const stageOrder = ['new', 'contacted', 'survey_booked', 'survey_done', 'quote_sent', 'won'];

  static const stages = {
    'new': 'New',
    'contacted': 'Contacted',
    'survey_booked': 'Survey booked',
    'survey_done': 'Survey done',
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
  };

  /// Why a next action moves (task_move's reason, or the reason on lead_log's p_next).
  static const moveReasons = ['Customer asked', 'Not reachable', 'My schedule', 'Waiting on a document'];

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
