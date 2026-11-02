/// The words the Leads screens show for the database's keys (supabase/SCHEMA.md), in the draft's terms.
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

  static const statuses = {'open': 'Open', 'later': 'Later', 'lost': 'Lost', 'not_a_fit': 'Not a fit', 'won': 'Won'};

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

  static const callResults = {
    'talked': 'Talked',
    'no_answer': 'No answer',
    'busy': 'Busy',
    'switched_off': 'Switched off',
    'call_back': 'Asked to call back',
    'wrong_number': 'Wrong number',
  };

  static const visitResults = {'met': 'Met', 'couldnt_meet': "Couldn't meet"};

  /// Picks under the box. Not answering, Price, Comparing, Replied on WhatsApp and Asked for the quote or
  /// visit count in the interest dots; the rest only save typing.
  static const tags = {
    'asked_quote_or_visit': 'Asked for the quote or visit',
    'not_answering': 'Not answering',
    'wants_time': 'Wants time',
    'price': 'Price',
    'loan': 'Loan',
    'family_decides': 'Family decides',
    'comparing': 'Comparing',
    'replied_whatsapp': 'Replied on WhatsApp',
    'wrong_number': 'Wrong number',
  };

  static const callTags = ['asked_quote_or_visit', 'price', 'family_decides', 'comparing', 'loan'];
  static const noteTags = ['not_answering', 'wants_time', 'price', 'loan', 'family_decides', 'comparing', 'replied_whatsapp', 'wrong_number'];

  static const helpAsks = {
    'try_office_number': 'Try from the office number',
    'remind_take_call': 'Remind them to take my call',
    'find_visit_time': 'Find a new visit time',
    'check_interest': 'Check if they are still interested',
    'other': 'Something else, type it',
  };

  static const checkWhat = {
    'roof_strength': 'Roof strength',
    'structure_height': 'Structure height',
    'shadow_area': 'Shadow and usable area',
    'cable_route': 'Cable route and inverter spot',
    'earthing': 'Earthing',
    'customer_request': 'Their request',
    'other': 'Type it in',
  };

  /// "How did it go?" after the survey.
  static const surveyResults = {'feasible': 'Feasible', 'feasible_with_fixes': 'Fixes needed', 'not_feasible': 'Not feasible'};

  /// What the customer said on the call before the visit.
  static const beforeVisit = {
    'confirmed': ('Confirmed, I am on my way', 'Saved on the visit; nothing is sent by itself'),
    'new_time': ('Asked for another time', 'Pick the new time below'),
    'not_today': ('Not today, call me later', 'A call-back at the time they gave'),
    'no_answer': ('No answer, try again in 10 min', 'On your way anyway? Go, and call from the gate'),
    'other': ('Something else', 'Type it, then pick the next step'),
  };

  /// Couldn't meet: the picks for what happened at the door.
  static const doorReasons = ['Not at home', 'Asked to come later', 'Left before we finished', 'Wrong address', 'Said no at the door'];

  /// The six photo groups of the survey: the key in surveys.photos, the words, and how many shots.
  static const photoGroups = [
    ('house_front', 'House front', 'Becomes the job picture', 1),
    ('roof_corners', 'Roof, 4 corners', 'Surface and parapet', 4),
    ('shade_objects', 'Shade and objects', 'Tank, stair room, trees', 2),
    ('meter_bill', 'Meter and bill', 'Meter number must show', 2),
    ('board_inverter', 'Board and inverter spot', 'Main board, inverter wall', 2),
    ('earthing_cable', 'Earthing and cable', 'Pit spot and cable route', 2),
  ];

  /// The eligibility checks the survey asks, in words.
  static const eligibility = {
    'names_match': 'Same name on Aadhaar, bill and bank',
    'own_name': "Connection in the buyer's own name",
    'no_dues': 'No pending dues',
    'load_ok': 'Sanctioned load covers the inverter',
    'phase_ok': 'Phase matches the inverter',
    'domestic': 'Domestic category',
    'no_earlier_subsidy': 'No earlier subsidy on this connection',
    'aadhaar_seeded': 'Bank account Aadhaar-seeded',
    'loan_ready': 'Loan ready',
  };

  /// Ideas for each stage, until Shravan writes his own in Settings.
  static const ideas = {
    'new': ['Call within 5 minutes; a lead answers best in the first half hour.', 'Ask how they heard of us and what made them look at solar now.'],
    'contacted': ['Ask the 8 questions in order; the bill and the roof decide the size.', 'Offer the survey slot while you are on the call.'],
    'survey_booked': [
      'Meet everyone who decides; ask for the survey when they are all at home.',
      'Carry the EMI sheet for each line; loan customers decide on the EMI.',
      'Show photos of a running system of the same size nearby.',
    ],
    'survey_done': ['Send the quote the same day, while the visit is fresh.', 'Name the kW that fits and why, from the measurements.'],
    'quote_sent': [
      'Call the next day and ask what they thought of the price.',
      'Send the EMI sheet to a loan customer.',
      'Offer to show a running system nearby.',
    ],
  };

  /// The roles on a job, in words.
  static const jobRoles = {
    'telecaller': 'telecaller',
    'sales_executive': 'sales, loan work',
    'surveyor': 'survey',
    'documents': 'documents, portal',
    'installation_lead': 'installation',
    'installer': 'installation',
    'checker': 'check, Torrent, net meter',
    'approver': 'approval',
    'discom': 'DISCOM',
    'bank': 'bank',
    'closer': 'closing',
  };

  static const checkResults = {
    'feasible': 'Feasible',
    'feasible_with_changes': 'Feasible with changes',
    'not_feasible': 'Not feasible',
  };

  static const slots = {'morning': 'Morning', 'afternoon': 'Afternoon', 'evening': 'Evening'};

  static const visitStatuses = {
    'pencilled': 'Pencilled in',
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
  static const roofs = {'rcc': 'RCC slab', 'tin_shed': 'Tin shed', 'tiled': 'Tiled'};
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

  static const notAFitReasons = ['Rented house', 'Roof cannot take the panels', 'Outside the area we serve'];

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
