-- Arka sprints 3b and 3c: the Sales CRM (leads) and Operations (jobs after booking), with money,
-- the bank loan lane basics, cancellation and service tickets.
-- Rules come from the product draft v2: Module 1 (Sales CRM), Module 2 (Operations), Module 3 (only what
-- the data needs), Module 4 (Money and bank loans), Module 6 (Service) and Module 7 (who sees what).
-- Where the draft is silent the simplest reasonable rule is used, marked "Simplest rule" in a comment.
--
-- The pattern is the foundation's: staff read tables through row security and never write them; every
-- change is a function in private that takes the person and the time, reached through a public function
-- that passes public.current_staff_id() and now() and checks the right keys.
-- Stage and status values are lower-case keys made from the draft's own words ('Survey booked' is
-- 'survey_booked'); public.stage_names holds the words and the order. supabase/SCHEMA.md is the contract.

-- ============================================================ settings (all editable in Settings)
insert into public.settings (key, value) values
 ('crm', '{
    "first_call_minutes": 5, "first_task_minutes": 60, "follow_up_time": "11:00", "quote_due_time": "19:00",
    "slots": {"morning": ["10:00", "13:00"], "afternoon": ["13:00", "16:00"], "evening": ["16:00", "19:00"]},
    "visits_per_slot": 2, "assign_morning_by": "19:00", "assign_later_by": "13:00", "call_before_visit_minutes": 60,
    "not_reachable_days": 30, "units_per_kw_day": 4.2, "sqft_per_kw": 100,
    "dots": {"bill_min": 2500, "decides_within_days": 30, "no_answer_tries": 3, "decides_after_days": 60},
    "discount_limits": {"telecaller": 0, "sales_exec": 2000, "manager": 5000}
  }'::jsonb),
 ('operations', '{
    "cash_plan": {"booking": 35, "before_dispatch": 50, "after_installation": 15}, "bank_first_percent": 70,
    "capacity_tolerance_percent": 10, "portal_age_amber_days": 45, "portal_age_red_days": 60,
    "ticket_days": {"complaint": 2, "portal_complaint": 8, "inspection_defect": 15, "amc_visit": 7, "first_bill_check": 45}
  }'::jsonb)
on conflict (key) do nothing;

-- ============================================================ reference: the words and order of every stage
create table public.stage_names (
  pipeline  text not null check (pipeline in ('lead', 'lead_status', 'job', 'loan')),
  key       text not null,
  label     text not null,
  position  int  not null,
  primary key (pipeline, key)
);
insert into public.stage_names (pipeline, key, label, position) values
 ('lead', 'new', 'New', 1), ('lead', 'contacted', 'Contacted', 2), ('lead', 'survey_booked', 'Survey booked', 3),
 ('lead', 'survey_done', 'Survey done', 4), ('lead', 'quote_sent', 'Quote sent', 5), ('lead', 'won', 'Won', 6),
 ('lead_status', 'open', 'Open', 1), ('lead_status', 'later', 'Later', 2), ('lead_status', 'lost', 'Lost', 3),
 ('lead_status', 'not_a_fit', 'Not a fit', 4), ('lead_status', 'won', 'Won', 5),
 ('job', 'booking', 'Booking', 1), ('job', 'registration', 'Registration', 2), ('job', 'discom_approval', 'DISCOM approval', 3),
 ('job', 'payment', 'Payment', 4), ('job', 'installation', 'Installation', 5), ('job', 'net_meter', 'Net meter', 6),
 ('job', 'solar_on', 'Solar ON', 7), ('job', 'subsidy', 'Subsidy', 8), ('job', 'service', 'Service', 9),
 ('loan', 'pre_check', 'Pre-check', 1), ('loan', 'jan_samarth', 'Apply on Jan Samarth', 2), ('loan', 'branch_visit', 'Branch visit', 3),
 ('loan', 'sanction', 'Sanction and bank check', 4), ('loan', 'wcr_bank_visit', 'WCR and bank visit', 5),
 ('loan', 'bank_payments', 'Bank payments', 6), ('loan', 'done', 'Loan complete', 7);

-- The steps inside each job stage (Module 2), copied onto each job when it is created. A step is Do
-- (someone acts), Check (waiting on a DISCOM, bank or portal, looked at again on a date) or Ask (waiting
-- on the customer). role_key names who does it by default; staff_id gives it to one named person instead.
create table public.job_step_recipe (
  key         text primary key,
  pipeline    text not null default 'job' check (pipeline = 'job'),
  stage       text not null,
  position    int  not null,
  kind        text not null check (kind in ('do', 'check', 'ask')),
  title       text not null,
  role_key    text not null,          -- sales_exec means the job's own sales executive
  staff_id    uuid references public.staff(id),
  applies_to  text not null default 'all' check (applies_to in ('all', 'own_funds', 'bank_loan', 'dvvnl', 'no_survey')),
  optional    boolean not null default false,   -- "if needed", "if any": the stage moves on without it
  due_days    int not null default 1,           -- Do: days to do it; Check: the normal window; Ask: 0
  skip_for    text[] not null default '{}',     -- give_it_up and commercial skip the subsidy stage
  unique (stage, position),
  foreign key (pipeline, stage) references public.stage_names (pipeline, key)
);

insert into public.job_step_recipe (key, stage, position, kind, title, role_key, applies_to, optional, due_days, skip_for) values
 ('site_survey',          'booking',         0, 'do',    'Site survey (the token came on an estimate)', 'sales_exec', 'no_survey', false, 2, '{}'),
 ('token',                'booking',         1, 'do',    'Token with receipt photo', 'sales_exec', 'all', false, 0, '{}'),
 ('scan_documents',       'booking',         2, 'do',    'Scan Aadhaar, PAN, bill and passbook', 'sales_exec', 'all', false, 1, '{}'),
 ('updates_number',       'booking',         3, 'ask',   'The customer saves our updates number', 'sales_exec', 'all', false, 0, '{}'),
 ('verify_documents',     'booking',         4, 'do',    'Documents verified by the document coordinator', 'doc_coordinator', 'all', false, 2, '{}'),
 ('portal_register',      'registration',    1, 'do',    'Register on PM Surya Ghar', 'doc_coordinator', 'all', false, 1, '{}'),
 ('feasibility_report',   'registration',    2, 'do',    'Feasibility report with the quotation and house photos (bank quotation on loan jobs)', 'doc_coordinator', 'all', false, 1, '{}'),
 ('agreement_sent',       'registration',    3, 'do',    'Agreement uploaded and sent to Torrent or DVVNL', 'doc_coordinator', 'all', false, 1, '{}'),
 ('agreement_approved',   'registration',    4, 'do',    'Approve the agreement from the consumer login, with the customer''s one-time code', 'doc_coordinator', 'all', false, 1, '{}'),
 ('discom_feasibility',   'discom_approval', 1, 'check', 'Feasibility approval from Torrent or DVVNL', 'doc_coordinator', 'all', false, 15, '{}'),
 ('discom_fixes',         'discom_approval', 2, 'do',    'Fix tasks if needed, such as a name change or load enhancement', 'doc_coordinator', 'all', true, 1, '{}'),
 ('cash_before_dispatch', 'payment',         1, 'ask',   '50% before dispatch', 'sales_exec', 'own_funds', false, 0, '{}'),
 ('loan_sanctioned',      'payment',         2, 'check', 'The loan sanctioned and checked by the bank', 'sales_exec', 'bank_loan', false, 7, '{}'),
 ('loan_balance',         'payment',         3, 'ask',   'The customer''s balance, if any', 'sales_exec', 'bank_loan', true, 0, '{}'),
 ('dispatch',             'installation',    1, 'do',    'Dispatch list ticked, with a loading photo', 'inventory', 'all', false, 1, '{}'),
 ('serials',              'installation',    2, 'do',    'Scan panel and inverter serials', 'installation_lead', 'all', false, 1, '{}'),
 ('install',              'installation',    3, 'do',    'Install, after photos and stickers', 'installation_lead', 'all', false, 2, '{}'),
 ('install_check',        'installation',    4, 'do',    'Checked by the inventory manager', 'inventory', 'all', false, 1, '{}'),
 ('install_approve',      'installation',    5, 'do',    'Approved by the manager or owner', 'manager', 'all', false, 1, '{}'),
 ('wcr_signed',           'installation',    6, 'do',    'WCR signed', 'installation_lead', 'bank_loan', false, 0, '{}'),
 ('dcr_number',           'net_meter',       1, 'do',    'DCR certificate number', 'doc_coordinator', 'all', false, 1, '{give_it_up}'),
 ('portal_upload',        'net_meter',       2, 'do',    'Upload the installation on the portal', 'doc_coordinator', 'all', false, 1, '{}'),
 ('dvvnl_file',           'net_meter',       3, 'do',    'DVVNL: the file by hand (Torrent gets it automatically)', 'inventory', 'dvvnl', false, 2, '{}'),
 ('estimate_paid',        'net_meter',       4, 'do',    'Estimate paid', 'inventory', 'all', false, 2, '{}'),
 ('net_meter',            'net_meter',       5, 'check', 'Inspection and net meter', 'inventory', 'all', false, 15, '{}'),
 ('switch_on',            'solar_on',        1, 'do',    'Switch on after the DISCOM survey', 'inventory', 'all', false, 1, '{}'),
 ('handover',             'solar_on',        2, 'do',    'Handover, the customer signs', 'installation_lead', 'all', false, 1, '{}'),
 ('cash_last_15',         'solar_on',        3, 'ask',   'The last 15% if still due', 'sales_exec', 'own_funds', true, 0, '{}'),
 ('jcr_submitted',        'subsidy',         1, 'do',    'JCR submitted', 'doc_coordinator', 'all', false, 2, '{give_it_up,commercial}'),
 ('central_subsidy',      'subsidy',         2, 'check', 'Central subsidy credited', 'doc_coordinator', 'all', false, 45, '{give_it_up,commercial}'),
 ('state_subsidy',        'subsidy',         3, 'check', 'UP subsidy credited', 'doc_coordinator', 'all', false, 90, '{give_it_up,commercial}'),
 ('closure',              'service',         1, 'do',    'Closure: money and the first bill checked', 'inventory', 'all', false, 45, '{}');

-- ============================================================ leads ("What a lead holds")
-- A lead keeps its own contact and connection details, so row security on leads protects them; the
-- customers row is linked when the phone is already a customer, and made from the lead at Won.
create table public.leads (
  id                    uuid primary key default gen_random_uuid(),
  customer_id           uuid references public.customers(id),
  name                  text not null check (length(btrim(name)) > 0),
  phones                text[] not null check (array_to_string(phones, ',') ~ '^[6-9][0-9]{9}(,[6-9][0-9]{9})*$'),
  second_contact_name   text,
  second_contact_phone  text check (second_contact_phone ~ '^[6-9][0-9]{9}$'),
  address               text,
  area                  text,
  lat                   double precision,
  lng                   double precision,
  source                text not null check (source in ('website', 'ivr', 'whatsapp', 'call', 'walk_in', 'camp', 'referral',
                                                         'meta_form', 'indiamart', 'justdial', 'list', 'old_crm', 'other')),
  campaign              text,
  ad                    text,
  utm                   jsonb not null default '{}',     -- every tag on the link
  referrer_customer_id  uuid references public.customers(id),
  referrer_name         text,
  form_answers          jsonb not null default '{}',
  own_house             boolean,                         -- false: rented, Not a fit for now
  name_on_bill          text,
  names_match           boolean,                         -- the same name on Aadhaar, the bill and the bank account
  monthly_bill          numeric(10, 2),
  monthly_units         int,
  discom                text check (discom in ('Torrent Power', 'DVVNL')),
  consumer_no           text,
  connection_type       text,                            -- as on the bill, for example domestic or commercial
  sanctioned_kw         numeric(6, 2),
  phase                 text check (phase in ('single', 'three')),
  roof_type             text check (roof_type in ('rcc', 'tin_shed', 'tiled')),
  shadow_free_sqft      int,
  floors                int,
  pay_way               text not null default 'not_asked' check (pay_way in ('not_asked', 'own_funds', 'bank_loan', 'not_decided')),
  loan_bank             text,
  customer_age          int,
  aadhaar_mobile_linked boolean,
  running_emis          boolean,
  loan_precheck_done    boolean not null default false,
  decider               text,
  decides_by            date,
  wanted_by             date,
  wants                 text,
  fit                   text check (fit in ('fit', 'fit_with_fixes', 'not_a_fit')),
  suggested_kw          numeric(6, 2),
  owner_id              uuid references public.staff(id),     -- the one person working it now
  telecaller_id         uuid references public.staff(id),
  stage                 text not null default 'new'
                        check (stage in ('new', 'contacted', 'survey_booked', 'survey_done', 'quote_sent', 'won')),
  status                text not null default 'open' check (status in ('open', 'later', 'lost', 'not_a_fit', 'won')),
  temperature           text check (temperature in ('hot', 'warm', 'cold')),
  dots                  smallint not null default 0 check (dots between 0 and 5),
  dots_why              jsonb not null default '{"adds": [], "takes": [], "grey": false}',
  dots_word             text generated always as (case dots when 5 then 'Very strong' when 4 then 'Strong' when 3 then 'Good'
                                                    when 2 then 'Unsure' when 1 then 'Weak' else 'Cold' end) stored,
  next_step             text,                            -- the earliest open task on the lead, kept by the database
  next_step_at          timestamptz,
  next_step_owner       uuid references public.staff(id),
  close_reason          text,                            -- Lost or Not a fit: the reason; Later: why
  competitor            text,
  competitor_price      numeric(12, 2),
  revive_on             date,                            -- Later: the call-back date
  won_at                timestamptz,
  created_at            timestamptz not null default now(),
  created_by            uuid references public.staff(id),
  updated_at            timestamptz not null default now()
);
create index leads_phones_idx on public.leads using gin (phones);
create index leads_owner_idx on public.leads (owner_id, status);
create index leads_next_idx on public.leads (next_step_at);

-- Helpers on a lead (Ask Anjali to help, or anyone asked for help): they see it and can act on it.
create table public.lead_helpers (
  lead_id   uuid not null references public.leads(id) on delete cascade,
  staff_id  uuid not null references public.staff(id),
  added_by  uuid references public.staff(id),
  added_at  timestamptz not null default now(),
  primary key (lead_id, staff_id)
);

-- ============================================================ survey booking board and the site survey
create table public.survey_bookings (
  id            uuid primary key default gen_random_uuid(),
  lead_id       uuid not null references public.leads(id) on delete cascade,
  day           date not null,
  slot          text not null check (slot in ('morning', 'afternoon', 'evening')),
  exact_time    time,
  visit_at      timestamptz not null,            -- the exact time, or the start of the slot
  executive_id  uuid references public.staff(id), -- null: booked, executive not picked yet
  status        text not null default 'pencilled'
                check (status in ('pencilled', 'confirmed', 'met', 'couldnt_meet', 'done', 'cancelled')),
  over_cap      boolean not null default false,  -- more than the comfortable visits in the slot: he accepts it himself
  assign_by     timestamptz not null,            -- morning: 7 pm the day before; afternoon and evening: 1 pm that day
  area          text,
  booked_by     uuid not null references public.staff(id),
  booked_at     timestamptz not null,
  confirmed_by  uuid references public.staff(id),
  confirmed_at  timestamptz,
  reached_at    timestamptz,
  reached_lat   double precision,
  reached_lng   double precision,
  outcome_note  text,                            -- Couldn't meet: the reason in his words; Cancelled: why
  updated_at    timestamptz not null
);
create index survey_bookings_board_idx on public.survey_bookings (day, executive_id);
create index survey_bookings_lead_idx on public.survey_bookings (lead_id);

create table public.surveys (
  id                 uuid primary key default gen_random_uuid(),
  lead_id            uuid not null references public.leads(id) on delete cascade,
  booking_id         uuid unique references public.survey_bookings(id) on delete set null,
  done_by            uuid not null references public.staff(id),
  done_at            timestamptz not null,
  plot_sqft          numeric(8, 1),
  roof_length_ft     numeric(6, 1),
  roof_width_ft      numeric(6, 1),
  shadow_free_sqft   numeric(8, 1),
  floors             int,
  building_height_ft numeric(6, 1),
  parapet_height_ft  numeric(4, 1),
  roof_objects       jsonb not null default '[]',   -- [{"object": "Water tank", "spot": "North-east corner"}]
  sketch_path        text,                          -- photo of the hand sketch with dimensions
  bill_photo_path    text,
  consumer_no        text,
  name_on_bill       text,
  sanctioned_kw      numeric(6, 2),
  phase              text check (phase in ('single', 'three')),
  category           text,
  inverter_spot      text,
  cable_route_m      numeric(6, 1),
  earthing_spot      text,
  meter_distance_m   numeric(6, 1),
  main_board         text,                          -- main board condition
  stairs             text,
  lifting_path       text,
  eligibility        jsonb not null default '{}',   -- each check true, false or left out (see SCHEMA.md)
  photos             jsonb not null default '{}',   -- the 6 groups, each an array of paths
  recommended_kw     numeric(6, 2),
  panel_count        int,
  structure          text,
  result             text not null check (result in ('feasible', 'feasible_with_fixes', 'not_feasible')),
  keen               text check (keen in ('hot', 'warm', 'cold')),
  said               text[] not null default '{}',  -- quick picks from "How did it go?"
  notes              text,
  roof_design_wanted boolean
);
create index surveys_lead_idx on public.surveys (lead_id, done_at desc);

-- Technical site check by the installation team, asked by the executive.
create table public.site_checks (
  id             uuid primary key default gen_random_uuid(),
  lead_id        uuid not null references public.leads(id) on delete cascade,
  booking_id     uuid references public.survey_bookings(id) on delete set null,
  asked_by       uuid not null references public.staff(id),
  asked_at       timestamptz not null,
  installer_id   uuid not null references public.staff(id),
  check_at       timestamptz not null,
  what           text[] not null default '{}' check (what <@ array['roof_strength', 'structure_height', 'shadow_area',
                   'cable_route', 'earthing', 'customer_request', 'other']),
  note           text,
  photos         text[] not null default '{}',   -- survey photos sent with the ask
  status         text not null default 'asked' check (status in ('asked', 'done', 'cancelled')),
  result         text check (result in ('feasible', 'feasible_with_changes', 'not_feasible')),
  changes        text,                           -- Feasible with changes: what has to change, in his words
  result_note    text,
  result_photos  text[] not null default '{}',
  reached_at     timestamptz,
  reached_lat    double precision,
  reached_lng    double precision,
  done_at        timestamptz
);
create index site_checks_installer_idx on public.site_checks (installer_id, status);

-- ============================================================ the requirement form and quotes
create table public.requirement_lines (
  id                       uuid primary key default gen_random_uuid(),
  lead_id                  uuid not null references public.leads(id) on delete cascade,
  version                  int not null default 1,
  name                     text not null,
  name_custom              boolean not null default false,   -- false: the name is made from the fields on each save
  basis                    text not null check (basis in ('before_survey', 'measured')),
  made_by                  uuid not null references public.staff(id),
  made_how                 text not null check (made_how in ('call', 'visit', 'whatsapp', 'office')),
  made_at                  timestamptz not null,
  updated_by               uuid not null references public.staff(id),
  updated_at               timestamptz not null,
  active                   boolean not null default true,
  discom                   text check (discom in ('Torrent Power', 'DVVNL')),
  roof_type                text check (roof_type in ('rcc', 'tin_shed', 'tiled')),
  sanctioned_kw            numeric(6, 2),
  phase                    text check (phase in ('single', 'three')),
  monthly_units            int,
  monthly_bill             numeric(10, 2),
  load_enhancement         boolean,
  load_enhancement_kw      numeric(6, 2),
  system_type              text check (system_type in ('on_grid', 'hybrid', 'off_grid')),
  system_kw                numeric(6, 2),
  subsidy                  text check (subsidy in ('central_and_state', 'central_only', 'none')),
  panel_brand              text,
  panel_watt               text,                    -- picked from the brand's list, or typed in
  panel_cell               text check (panel_cell in ('mono_perc', 'topcon')),
  panel_module             text check (panel_module in ('glass_glass_bifacial', 'glass_backsheet')),
  panel_dcr                boolean,
  panel_count              int,
  panel_kwp                numeric(6, 2) generated always as (case when panel_watt ~ '^[0-9]{2,4}(\.[0-9]+)?$'
                             then round(panel_count * panel_watt::numeric / 1000, 2) end) stored,
  panel_in_list            boolean,                 -- false or null: typed in, Not in our list
  panel_note               text,
  inverter_brand           text,
  inverter_model           text,
  inverter_kw              numeric(6, 2),
  inverter_type            text check (inverter_type in ('on_grid_string', 'hybrid', 'micro')),
  inverter_in_list         boolean,
  inverter_note            text,
  structure_material       text check (structure_material in ('hdg', 'gi', 'zam')),
  structure_mounting       text check (structure_mounting in ('standard', 'elevated')),
  structure_height         text check (structure_height in ('4x6', '6x8', '8x10', 'custom')),
  structure_legs           int,                     -- custom: how many legs a frame has
  structure_leg_heights_ft numeric(4, 1)[],         -- custom: the approximate height of each leg
  structure_note           text,
  battery_brand            text,
  battery_model            text,
  battery_type             text check (battery_type in ('lfp', 'tubular')),
  battery_kwh              numeric(6, 2),
  battery_in_list          boolean,
  battery_note             text,
  pay_way                  text check (pay_way in ('own_funds', 'bank_loan')),
  loan_bank                text,
  token_mode               text check (token_mode in ('upi', 'cash')),
  roof_design_wanted       boolean,
  decides_by               date,
  notes                    text,
  site_check_id            uuid references public.site_checks(id) on delete set null,  -- the installer's note beside the line
  check (system_type in ('hybrid', 'off_grid')
         or (battery_brand is null and battery_model is null and battery_type is null and battery_kwh is null))
);
create index requirement_lines_lead_idx on public.requirement_lines (lead_id);

-- Every saved version of a line, with what changed from the one before.
create table public.requirement_versions (
  id        bigint generated always as identity primary key,
  line_id   uuid not null references public.requirement_lines(id) on delete cascade,
  lead_id   uuid not null references public.leads(id) on delete cascade,
  version   int not null,
  data      jsonb not null,                  -- the line as saved
  changes   jsonb not null default '{}',     -- {"panel_count": [6, 8]}: old and new value of each changed field
  made_by   uuid not null references public.staff(id),
  made_at   timestamptz not null,
  made_how  text,
  unique (line_id, version)
);

-- Quotes as records: the Quote Maker calculation stays in its module.
create table public.quotes (
  id                   uuid primary key default gen_random_uuid(),
  lead_id              uuid not null references public.leads(id) on delete cascade,
  line_id              uuid references public.requirement_lines(id) on delete set null,
  line_version         int,                       -- the version of the line it was made from
  version              int not null,              -- 1, 2, 3 on this lead; the highest is the newest
  quote_no             text,
  status               text not null default 'sent' check (status in ('not_sent', 'sent', 'booked', 'lost')),
  is_estimate          boolean not null default false,   -- made before the survey: Estimate, before survey
  system_kw            numeric(6, 2),
  kit                  text,
  price                numeric(12, 2),
  discount             numeric(12, 2) not null default 0 check (discount >= 0),
  discount_by          uuid references public.staff(id),
  net_cost             numeric(12, 2),
  sent_at              timestamptz,
  sent_by              uuid references public.staff(id),
  sent_how             text check (sent_how in ('quote_maker', 'whatsapp', 'by_hand')),
  link_url             text,
  file_path            text,
  note                 text,
  requirement_changed  boolean not null default false,  -- the line changed after this quote: Revise
  made_by              uuid not null references public.staff(id),
  made_at              timestamptz not null,
  unique (lead_id, version)
);

-- ============================================================ jobs (after booking)
create table public.jobs (
  id                   uuid primary key default gen_random_uuid(),
  job_no               text not null unique,       -- STG_2026_045, as portal file names use it
  job_year             int not null,
  job_seq              int not null,
  lead_id              uuid not null unique references public.leads(id),
  customer_id          uuid not null references public.customers(id),
  quote_id             uuid references public.quotes(id),
  segment              text not null default 'residential' check (segment in ('residential', 'commercial')),
  variant              text not null default 'standard' check (variant in ('standard', 'give_it_up')),
  pay_way              text not null check (pay_way in ('own_funds', 'bank_loan')),
  discom               text check (discom in ('Torrent Power', 'DVVNL')),
  system_kw            numeric(6, 2),              -- applied capacity
  system_type          text check (system_type in ('on_grid', 'hybrid', 'off_grid')),
  installed_kw         numeric(6, 2),
  stage                text not null default 'booking' check (stage in ('booking', 'registration', 'discom_approval', 'payment',
                         'installation', 'net_meter', 'solar_on', 'subsidy', 'service')),
  stage_since          timestamptz not null,
  state                text not null default 'active' check (state in ('active', 'cancel_asked', 'cancelled')),
  portal_app_no        text,
  portal_registered_on date,                       -- starts the portal age clock
  discom_approved_on   date,
  dcr_cert_no          text check (dcr_cert_no ~ '^[0-9]{16}$'),
  net_meter_no         text,
  solar_on_at          timestamptz,
  handover_at          timestamptz,
  central_subsidy_on   date,
  state_subsidy_on     date,
  second_contact_name  text,
  second_contact_phone text,
  tracking_code        text not null unique,       -- the customer's page link; long and random
  booked_by            uuid not null references public.staff(id),
  booked_at            timestamptz not null,
  unique (job_year, job_seq)
);

create table public.job_stage_history (
  id          bigint generated always as identity primary key,
  job_id      uuid not null references public.jobs(id) on delete cascade,
  stage       text not null,
  entered_at  timestamptz not null,
  entered_by  uuid references public.staff(id),
  left_at     timestamptz,
  note        text
);
create index job_stage_history_job_idx on public.job_stage_history (job_id, entered_at);

-- People on the job: who did what, at a glance.
create table public.job_people (
  job_id    uuid not null references public.jobs(id) on delete cascade,
  staff_id  uuid not null references public.staff(id),
  role      text not null check (role in ('telecaller', 'sales_executive', 'surveyor', 'documents', 'installation_lead',
                                          'installer', 'checker', 'approver', 'discom', 'bank', 'closer')),
  added_by  uuid references public.staff(id),
  added_at  timestamptz not null default now(),
  primary key (job_id, staff_id, role)
);
create index job_people_staff_idx on public.job_people (staff_id);

create table public.job_steps (
  id             uuid primary key default gen_random_uuid(),
  job_id         uuid not null references public.jobs(id) on delete cascade,
  recipe_key     text not null references public.job_step_recipe(key),
  stage          text not null,
  position       int not null,
  kind           text not null check (kind in ('do', 'check', 'ask')),
  title          text not null,
  optional       boolean not null default false,
  owner_id       uuid references public.staff(id),
  status         text not null default 'todo' check (status in ('todo', 'done', 'skipped')),
  next_check_on  date,                 -- Check steps: the date someone looks again
  value          text,                 -- what the step recorded: application number, DCR number, meter number, kW
  proof_path     text,
  note           text,
  done_by        uuid references public.staff(id),
  done_at        timestamptz,
  unique (job_id, recipe_key)
);
create index job_steps_owner_idx on public.job_steps (owner_id, status);

-- ============================================================ tasks: everything on My Day
create table public.tasks (
  id            uuid primary key default gen_random_uuid(),
  kind          text not null check (kind in ('first_call', 'understand_call', 'follow_up', 'call_back', 'call_before_visit',
                  'visit', 'assign_visit', 'quote', 'help_request', 'site_check', 'collection', 'cheque_bounced', 'job_step',
                  'document', 'fix', 'cancel_paperwork', 'stock_return', 'refund', 'service', 'other')),
  filter_group  text generated always as (case
                  when kind in ('first_call', 'understand_call', 'follow_up', 'call_back', 'call_before_visit', 'help_request') then 'calls'
                  when kind in ('visit', 'assign_visit', 'site_check') then 'visits'
                  when kind = 'quote' then 'quotes'
                  when kind in ('collection', 'cheque_bounced', 'refund') then 'money'
                  else 'other' end) stored,
  title         text not null,
  reason        text,                                  -- why it is due
  lead_id       uuid references public.leads(id) on delete cascade,
  job_id        uuid references public.jobs(id) on delete cascade,
  ref_table     text,                                  -- the record it is about: survey_bookings, site_checks, job_steps ...
  ref_id        uuid,
  owner_id      uuid references public.staff(id),      -- null only for a quote task waiting in the office queue
  due_at        timestamptz not null,
  status        text not null default 'open' check (status in ('open', 'done', 'cancelled')),
  outcome       text,
  done_by       uuid references public.staff(id),
  done_at       timestamptz,
  created_by    uuid references public.staff(id),
  created_at    timestamptz not null default now(),
  check (lead_id is not null or job_id is not null),
  check (owner_id is not null or kind = 'quote')
);
create index tasks_owner_idx on public.tasks (owner_id, status, due_at);
create index tasks_lead_idx on public.tasks (lead_id, status);
create index tasks_job_idx on public.tasks (job_id, status);

create table public.task_helpers (
  task_id   uuid not null references public.tasks(id) on delete cascade,
  staff_id  uuid not null references public.staff(id),
  added_by  uuid references public.staff(id),
  added_at  timestamptz not null default now(),
  primary key (task_id, staff_id)
);

-- Ask Anjali to help (or anyone, on a lead or a job). The lead stays with the person who asked.
create table public.help_requests (
  id            uuid primary key default gen_random_uuid(),
  lead_id       uuid references public.leads(id) on delete cascade,
  job_id        uuid references public.jobs(id) on delete cascade,
  from_staff    uuid not null references public.staff(id),
  to_staff      uuid not null references public.staff(id),
  message       text not null check (length(btrim(message)) > 0),   -- what happened, in his words
  asks          text[] not null default '{}' check (asks <@ array['try_office_number', 'remind_take_call', 'find_visit_time',
                  'check_interest', 'other']),
  status        text not null default 'open' check (status in ('open', 'closed')),
  outcome       text check (outcome in ('back_to_owner', 'taken', 'reassigned', 'later', 'lost', 'not_reachable', 'done')),
  outcome_note  text,
  task_id       uuid references public.tasks(id) on delete set null,
  created_at    timestamptz not null,
  closed_by     uuid references public.staff(id),
  closed_at     timestamptz,
  check (lead_id is not null or job_id is not null)
);

-- ============================================================ the timeline: one line per thing that happened
create table public.timeline (
  id            bigint generated always as identity primary key,
  at            timestamptz not null,
  by_staff      uuid references public.staff(id),
  lead_id       uuid references public.leads(id) on delete cascade,
  job_id        uuid references public.jobs(id) on delete cascade,
  kind          text not null check (kind in ('created', 'details', 'call', 'visit', 'note', 'stage', 'status', 'assigned',
                  'help', 'survey', 'site_check', 'requirement', 'quote', 'task', 'won', 'step', 'person', 'document',
                  'payment', 'loan', 'cancel', 'ticket')),
  summary       text not null,                       -- in plain words, with the names: "Assigned to Aryan by Anjali"
  note          text,                                -- what happened, in the person's own words
  result        text,                                -- calls and visits: the outcome
  tags          text[] not null default '{}',        -- picks under the note
  next_step_at  timestamptz,
  verified      boolean,                             -- calls: true only once the call is found in a call log
  ref_table     text,
  ref_id        uuid,
  detail        jsonb not null default '{}',
  check (lead_id is not null or job_id is not null)
);
create index timeline_lead_idx on public.timeline (lead_id, at desc);
create index timeline_job_idx on public.timeline (job_id, at desc);

-- ============================================================ documents checklist
-- file_path points at the file (Google Drive later); opening ID and bank files is checked where files are served.
create table public.documents (
  id             uuid primary key default gen_random_uuid(),
  job_id         uuid not null references public.jobs(id) on delete cascade,
  kind           text not null check (kind in ('aadhaar_front', 'aadhaar_back', 'pan', 'bill', 'passbook', 'bank_stamp_page',
                   'photo', 'ownership_proof', 'loan_papers', 'income_proof', 'co_borrower_kyc', 'jan_samarth_etoken',
                   'sanction_letter', 'loan_agreement', 'quotation', 'feasibility_report', 'agreement', 'wcr',
                   'satisfaction_letter', 'dcr_certificate', 'handover_sheet')),
  label          text not null,
  folder         text not null default 'documents' check (folder in ('documents', 'bank')),
  required       boolean not null default true,
  status         text not null default 'missing' check (status in ('missing', 'received', 'verified', 'rejected')),
  reject_reason  text,
  file_path      text,
  received_by    uuid references public.staff(id),
  received_at    timestamptz,
  verified_by    uuid references public.staff(id),
  verified_at    timestamptz,
  unique (job_id, kind)
);

-- ============================================================ money: the payment plan and what came in
create table public.payment_steps (
  id               uuid primary key default gen_random_uuid(),
  job_id           uuid not null references public.jobs(id) on delete cascade,
  position         int not null,
  kind             text not null check (kind in ('token', 'booking', 'before_dispatch', 'after_installation', 'balance',
                                                  'bank_first', 'bank_last')),
  label            text not null,
  payer            text not null check (payer in ('customer', 'bank')),
  amount_due       numeric(12, 2) not null check (amount_due >= 0),
  due_stage        text,                          -- the job stage at which it falls due
  is_due           boolean not null default false,
  collect_at       timestamptz,                   -- the date and time agreed for the collection
  collector_id     uuid references public.staff(id),
  promised_reason  text,                          -- a promise or a slip: the new date is collect_at
  on_hold          boolean not null default false,
  hold_reason      text,
  amount_paid      numeric(12, 2) not null default 0,   -- worked out from collections, step by step in order
  amount_verified  numeric(12, 2) not null default 0,
  status           text not null default 'not_due' check (status in ('not_due', 'due', 'collection_set', 'promised',
                     'collected', 'cheque_clearing', 'verified', 'on_hold')),
  unique (job_id, position)
);

create table public.collections (
  id                 uuid primary key default gen_random_uuid(),
  receipt_no         int generated always as identity unique,   -- numbered by the app
  job_id             uuid not null references public.jobs(id) on delete cascade,
  step_id            uuid not null references public.payment_steps(id) on delete cascade,
  payer              text not null check (payer in ('customer', 'bank')),
  amount             numeric(12, 2) not null check (amount > 0),
  mode               text not null check (mode in ('cash', 'cheque', 'upi', 'bank_transfer')),
  reference          text,                        -- UPI or bank reference; UTR for a bank payment
  receipt_path       text,
  cheque_no          text,
  cheque_bank        text,
  cheque_date        date,
  cheque_photo_path  text,
  state              text not null check (state in ('collected', 'verified', 'with_executive', 'at_office', 'deposited',
                       'cleared', 'bounced')),
  held_by            uuid references public.staff(id),   -- cheques: who has it now
  state_at           timestamptz not null,               -- since when
  deposit_bank       text,
  deposit_on         date,
  deposit_slip_path  text,
  collected_by       uuid not null references public.staff(id),
  collected_at       timestamptz not null,
  lat                double precision,
  lng                double precision,
  verified_by        uuid references public.staff(id),
  verified_at        timestamptz,
  note               text,
  check (mode <> 'cheque' or (cheque_no is not null and cheque_bank is not null and cheque_date is not null
                              and cheque_photo_path is not null))
);
create index collections_job_idx on public.collections (job_id);

-- The 6-step loan track beside the stages, on loan jobs.
create table public.loans (
  job_id               uuid primary key references public.jobs(id) on delete cascade,
  step                 text not null default 'pre_check' check (step in ('pre_check', 'jan_samarth', 'branch_visit',
                         'sanction', 'wcr_bank_visit', 'bank_payments', 'done')),
  bank                 text,
  branch               text,
  officer_name         text,
  officer_phone        text,
  pre_check            jsonb not null default '{}',
  e_token              text,
  sanction_amount      numeric(12, 2),
  loan_account_no      text,
  sanctioned_on        date,
  bank_checked_on      date,
  wcr_sent_on          date,
  bank_visit_asked_on  date,
  next_check_on        date,
  updated_by           uuid references public.staff(id),
  updated_at           timestamptz not null
);

-- When a booked customer cancels: staff flag it, the owner decides.
create table public.job_cancellations (
  id               uuid primary key default gen_random_uuid(),
  job_id           uuid not null references public.jobs(id) on delete cascade,
  reason           text not null check (length(btrim(reason)) > 0),
  note             text,
  stage_reached    text not null,
  asked_by         uuid not null references public.staff(id),
  asked_at         timestamptz not null,
  status           text not null default 'asked' check (status in ('asked', 'cancelled', 'kept')),
  decided_by       uuid references public.staff(id),
  decided_at       timestamptz,
  decision_note    text,
  paid_amount      numeric(12, 2),       -- what the customer had paid when the owner decided
  refund_amount    numeric(12, 2),
  refund_how       text,
  refund_paid_on   date,                 -- null with a refund amount: still to pay, shown on Money
  kept_amount      numeric(12, 2)
);
create unique index job_cancellations_open_idx on public.job_cancellations (job_id) where status = 'asked';

-- ============================================================ service (Module 6)
create table public.service_tickets (
  id                  uuid primary key default gen_random_uuid(),
  ticket_no           int generated always as identity unique,
  job_id              uuid not null references public.jobs(id) on delete cascade,
  kind                text not null check (kind in ('complaint', 'amc_visit', 'portal_complaint', 'inspection_defect', 'first_bill_check')),
  category            text check (category in ('no_generation', 'low_generation', 'inverter_error', 'bill_not_reduced', 'panel_damage',
                        'leakage', 'loose_wire', 'app_offline', 'meter', 'structure', 'other')),
  source              text not null default 'call' check (source in ('call', 'whatsapp', 'page', 'portal', 'inspection', 'schedule', 'staff')),
  description         text not null check (length(btrim(description)) > 0),
  owner_id            uuid not null references public.staff(id),
  status              text not null default 'open' check (status in ('open', 'closed')),
  reply_by            timestamptz,        -- complaints: answered the same day
  due_at              timestamptz not null,   -- the clock: visit in 48 hours, 8 days for a portal complaint, 15 for a defect
  opened_by           uuid not null references public.staff(id),
  opened_at           timestamptz not null,
  closed_by           uuid references public.staff(id),
  closed_at           timestamptz,
  resolution          text,
  customer_confirmed  boolean,
  rating              smallint check (rating between 1 and 5),
  inverter_reading    text,
  photos              text[] not null default '{}',
  task_id             uuid references public.tasks(id) on delete set null
);

-- ============================================================ helpers
-- The actions take the person as a parameter (like private.check_in), so these check rights by staff id;
-- public.has_right answers the same for the signed-in login.
create or replace function private.can(p_staff uuid, p_right text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.staff s join public.staff_roles sr on sr.staff_id = s.id
                   join public.roles r on r.id = sr.role_id
                  where s.id = p_staff and s.active and p_right = any (r.rights))
$$;

create or replace function private.has_role(p_staff uuid, p_roles text[]) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.staff s join public.staff_roles sr on sr.staff_id = s.id
                   join public.roles r on r.id = sr.role_id
                  where s.id = p_staff and s.active and r.key = any (p_roles))
$$;

-- Stops with the code unless the condition is true.
create or replace function private.need(p_ok boolean, p_code text) returns void
language plpgsql as $$
begin
  if p_ok is not true then raise exception '%', p_code; end if;
end $$;

create or replace function private.crm() returns jsonb
language sql stable set search_path = public as $$
  select coalesce((select value from public.settings where key = 'crm'), '{}'::jsonb)
$$;

create or replace function private.ops() returns jsonb
language sql stable set search_path = public as $$
  select coalesce((select value from public.settings where key = 'operations'), '{}'::jsonb)
$$;

-- A day and a clock time in the office timezone (Settings, attendance), and the office day of a moment.
create or replace function private.local_at(p_day date, p_time time) returns timestamptz
language sql stable as $$ select (p_day + p_time) at time zone private.att_tz(private.att_settings()) $$;

create or replace function private.local_day(p_at timestamptz) returns date
language sql stable as $$ select private.att_today(private.att_settings(), p_at) $$;

-- Due in so many minutes of office time: inside office hours on a working day it is simply later; outside
-- them it counts from the next opening (a lead at 10 pm gets its first call due at 10:05 the next working day).
create or replace function private.office_due(p_from timestamptz, p_minutes int) returns timestamptz
language plpgsql stable set search_path = public as $$
declare
  s        jsonb := private.att_settings();
  v_start  time := coalesce((s->>'office_start')::time, '10:00');
  v_end    time := coalesce((s->>'office_end')::time, '19:00');
  v_local  timestamp := p_from at time zone private.att_tz(s);
  v_day    date := v_local::date;
  guard    int := 0;
begin
  if private.is_working_day(v_day, s) and v_local::time >= v_start and v_local::time < v_end then
    return p_from + make_interval(mins => p_minutes);
  end if;
  if v_local::time >= v_start then v_day := v_day + 1; end if;
  while not private.is_working_day(v_day, s) and guard < 30 loop v_day := v_day + 1; guard := guard + 1; end loop;
  return private.local_at(v_day, v_start) + make_interval(mins => p_minutes);
end $$;

create or replace function private.staff_name(p_staff uuid) returns text
language sql stable security definer set search_path = public as $$
  select coalesce((select name from public.staff where id = p_staff), 'Nobody yet')
$$;

-- Who does a step by default: the first active person holding the role, by name.
create or replace function private.first_with_role(p_role text) returns uuid
language sql stable security definer set search_path = public as $$
  select s.id from public.staff s join public.staff_roles sr on sr.staff_id = s.id join public.roles r on r.id = sr.role_id
   where s.active and r.key = p_role order by s.name limit 1
$$;

create or replace function private.first_with_right(p_right text) returns uuid
language sql stable security definer set search_path = public as $$
  select s.id from public.staff s join public.staff_roles sr on sr.staff_id = s.id join public.roles r on r.id = sr.role_id
   where s.active and p_right = any (r.rights) order by s.name limit 1
$$;

-- A 10-digit Indian mobile number from whatever was typed (+91, spaces, a leading 0).
create or replace function private.clean_phone(p_phone text) returns text
language plpgsql immutable as $$
declare v text := regexp_replace(coalesce(p_phone, ''), '\D', '', 'g');
begin
  if length(v) = 12 and left(v, 2) = '91' then v := substr(v, 3); end if;
  if length(v) = 11 and left(v, 1) = '0' then v := substr(v, 2); end if;
  if v !~ '^[6-9][0-9]{9}$' then raise exception 'phone_invalid'; end if;
  return v;
end $$;

-- A push for the person who must act; never to yourself.
create or replace function private.notify(p_from uuid, p_to uuid, p_kind text, p_title text, p_body text,
                                          p_ref_table text, p_ref_id uuid) returns void
language sql security definer set search_path = public as $$
  insert into public.notifications (to_staff, kind, title, body, ref_table, ref_id)
  select p_to, p_kind, p_title, coalesce(p_body, ''), p_ref_table, p_ref_id
   where p_to is not null and p_to is distinct from p_from
$$;

create or replace function private.log_event(p_by uuid, p_at timestamptz, p_kind text, p_summary text,
  p_lead uuid default null, p_job uuid default null, p_note text default null, p_result text default null,
  p_tags text[] default null, p_next_at timestamptz default null, p_ref_table text default null,
  p_ref_id uuid default null, p_detail jsonb default null, p_verified boolean default null) returns bigint
language sql security definer set search_path = public as $$
  insert into public.timeline (at, by_staff, lead_id, job_id, kind, summary, note, result, tags, next_step_at, verified,
                               ref_table, ref_id, detail)
  values (p_at, p_by, p_lead, p_job, p_kind, p_summary, nullif(btrim(p_note), ''), p_result, coalesce(p_tags, '{}'),
          p_next_at, p_verified, p_ref_table, p_ref_id, coalesce(p_detail, '{}'))
  returning id
$$;

create or replace function private.task_new(p_by uuid, p_at timestamptz, p_kind text, p_title text, p_due timestamptz,
  p_owner uuid, p_lead uuid default null, p_job uuid default null, p_reason text default null,
  p_ref_table text default null, p_ref_id uuid default null) returns uuid
language plpgsql security definer set search_path = public as $$
declare v uuid;
begin
  insert into public.tasks (kind, title, reason, lead_id, job_id, ref_table, ref_id, owner_id, due_at, created_by, created_at)
  values (p_kind, p_title, p_reason, p_lead, p_job, p_ref_table, p_ref_id, p_owner, p_due, p_by, p_at)
  returning id into v;
  perform private.notify(p_by, p_owner, 'task', p_title, p_reason, 'tasks', v);
  return v;
end $$;

create or replace function private.task_close(p_by uuid, p_at timestamptz, p_task uuid, p_status text, p_outcome text)
returns void language sql security definer set search_path = public as $$
  update public.tasks set status = p_status, outcome = coalesce(nullif(btrim(p_outcome), ''), outcome), done_by = p_by, done_at = p_at
   where id = p_task and status = 'open'
$$;

-- Cancels open tasks on a lead or a job (of the given kinds, or all), or about one record.
create or replace function private.tasks_cancel(p_by uuid, p_at timestamptz, p_why text, p_lead uuid default null,
  p_job uuid default null, p_kinds text[] default null, p_ref_id uuid default null) returns void
language sql security definer set search_path = public as $$
  update public.tasks set status = 'cancelled', outcome = p_why, done_by = p_by, done_at = p_at
   where status = 'open' and (lead_id = p_lead or job_id = p_job or ref_id = p_ref_id)
     and (p_kinds is null or kind = any (p_kinds))
$$;

create or replace function private.stage_pos(p_pipeline text, p_key text) returns int
language sql stable set search_path = public as $$
  select position from public.stage_names where pipeline = p_pipeline and key = p_key
$$;

create or replace function private.stage_label(p_pipeline text, p_key text) returns text
language sql stable set search_path = public as $$
  select coalesce((select label from public.stage_names where pipeline = p_pipeline and key = p_key), p_key)
$$;

-- ============================================================ who sees what (Module 7)
-- Leads: 'full' for sales work, 'site' for an installer with a technical check on it (he needs the address),
-- or null. leads.all sees all; an executive the leads he owns, helps on or has a task on; the telecaller
-- (leads.sales_team) her own, unassigned and the sales team's.
create or replace function private.lead_access(p_staff uuid, p_lead uuid) returns text
language sql stable security definer set search_path = public as $$
  select case
    when p_staff is null or l.id is null then null
    when private.can(p_staff, 'leads.all') then 'full'
    when l.owner_id = p_staff or l.telecaller_id = p_staff then 'full'
    when exists (select 1 from public.lead_helpers h where h.lead_id = l.id and h.staff_id = p_staff) then 'full'
    when exists (select 1 from public.tasks t left join public.task_helpers th on th.task_id = t.id
                  where t.lead_id = l.id and t.kind <> 'site_check' and (t.owner_id = p_staff or th.staff_id = p_staff)) then 'full'
    when private.can(p_staff, 'leads.sales_team')
         and (l.owner_id is null or private.can(l.owner_id, 'leads.assigned') or private.can(l.owner_id, 'leads.sales_team')) then 'full'
    when private.can(p_staff, 'site_checks.do') and exists (select 1 from public.site_checks c
          where c.lead_id = l.id and c.installer_id = p_staff and c.status <> 'cancelled') then 'site'
  end
  from (select p_lead as want) w left join public.leads l on l.id = w.want
$$;

-- Jobs: jobs.all sees all; the bank coordinator (jobs.loans) loan jobs; everyone else the jobs they are on
-- (people on the job, a step, a task or a ticket of theirs).
create or replace function private.job_access(p_staff uuid, p_job uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select p_staff is not null and exists (select 1 from public.jobs j where j.id = p_job and (
       private.can(p_staff, 'jobs.all')
    or (private.can(p_staff, 'jobs.loans') and j.pay_way = 'bank_loan')
    or exists (select 1 from public.job_people p where p.job_id = j.id and p.staff_id = p_staff)
    or exists (select 1 from public.job_steps s where s.job_id = j.id and s.owner_id = p_staff)
    or exists (select 1 from public.tasks t left join public.task_helpers th on th.task_id = t.id
                where t.job_id = j.id and (t.owner_id = p_staff or th.staff_id = p_staff))
    or exists (select 1 from public.service_tickets k where k.job_id = j.id and k.owner_id = p_staff)))
$$;

create or replace function private.on_job_as(p_staff uuid, p_job uuid, p_role text) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.job_people p where p.job_id = p_job and p.staff_id = p_staff and p.role = p_role)
$$;

-- Money on a job: money.all, money.view, the office (jobs.all), the bank coordinator on loan jobs, and the
-- job's own sales executive or collector. Installers and the inventory manager see no money.
create or replace function private.money_access(p_staff uuid, p_job uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select private.job_access(p_staff, p_job) and (
       private.can(p_staff, 'money.all') or private.can(p_staff, 'money.view') or private.can(p_staff, 'jobs.all')
    or private.can(p_staff, 'jobs.loans')
    or (private.can(p_staff, 'money.collect') and private.on_job_as(p_staff, p_job, 'sales_executive'))
    or exists (select 1 from public.payment_steps ps where ps.job_id = p_job and ps.collector_id = p_staff))
$$;

-- ID and bank documents: the office (jobs.all), documents.view, the bank coordinator for the Bank folder,
-- and the job's sales executive, who captures them.
create or replace function private.documents_access(p_staff uuid, p_job uuid, p_folder text) returns boolean
language sql stable security definer set search_path = public as $$
  select private.job_access(p_staff, p_job) and (
       private.can(p_staff, 'jobs.all') or private.can(p_staff, 'documents.view')
    or (p_folder = 'bank' and (private.can(p_staff, 'loans.files') or private.can(p_staff, 'jobs.loans')))
    or private.on_job_as(p_staff, p_job, 'sales_executive'))
$$;

-- Tasks: your own, ones you help on or made; every lead task for those who follow the sales team; the
-- tasks of a lead or job you can see (money tasks only with money rights).
create or replace function private.task_access(p_staff uuid, p_task uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select p_staff is not null and exists (select 1 from public.tasks t where t.id = p_task and (
       t.owner_id = p_staff or t.created_by = p_staff
    or exists (select 1 from public.task_helpers h where h.task_id = t.id and h.staff_id = p_staff)
    or (t.lead_id is not null and (private.can(p_staff, 'team.follow') or private.lead_access(p_staff, t.lead_id) = 'full'))
    or (t.job_id is not null and private.job_access(p_staff, t.job_id)
        and (t.filter_group <> 'money' or private.money_access(p_staff, t.job_id)))))
$$;

-- The same rules for the signed-in login, for row security.
create or replace function public.can_see_task(p_task uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select private.task_access(public.current_staff_id(), p_task)
$$;

create or replace function public.can_see_lead(p_lead uuid, p_full boolean default false) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(private.lead_access(public.current_staff_id(), p_lead) in ('full', case when p_full then 'full' else 'site' end), false)
$$;

create or replace function public.can_see_job(p_job uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select private.job_access(public.current_staff_id(), p_job)
$$;

create or replace function public.can_see_money(p_job uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select private.money_access(public.current_staff_id(), p_job)
$$;

create or replace function public.can_see_documents(p_job uuid, p_folder text) returns boolean
language sql stable security definer set search_path = public as $$
  select private.documents_access(public.current_staff_id(), p_job, p_folder)
$$;

-- A lead to act on: locked, visible for sales work, and (by default) still open.
create or replace function private.lead_for_work(p_by uuid, p_lead uuid, p_open_only boolean default true)
returns public.leads language plpgsql security definer set search_path = public as $$
declare l public.leads%rowtype;
begin
  select * into l from public.leads where id = p_lead for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(private.lead_access(p_by, p_lead) = 'full', 'not_allowed');
  if p_open_only and l.status in ('lost', 'not_a_fit', 'won') then raise exception 'lead_closed'; end if;
  return l;
end $$;

-- Moves a lead forward to a stage (never back), and writes it on the timeline.
create or replace function private.lead_to_stage(p_by uuid, p_at timestamptz, p_lead uuid, p_stage text) returns void
language plpgsql security definer set search_path = public as $$
declare v_old text := (select stage from public.leads where id = p_lead);
begin
  if private.stage_pos('lead', p_stage) <= private.stage_pos('lead', v_old) then return; end if;
  update public.leads set stage = p_stage, updated_at = p_at where id = p_lead;
  perform private.log_event(p_by, p_at, 'stage', 'Stage: ' || private.stage_label('lead', p_stage),
                            p_lead => p_lead, p_detail => jsonb_build_object('from', v_old, 'to', p_stage));
end $$;

-- A Later lead comes back to follow-up when someone books, quotes or wins it.
create or replace function private.lead_reopen(p_by uuid, p_at timestamptz, p_lead uuid, p_why text) returns void
language plpgsql security definer set search_path = public as $$
begin
  update public.leads set status = 'open', revive_on = null, updated_at = p_at where id = p_lead and status = 'later';
  if found then
    perform private.log_event(p_by, p_at, 'status', 'Back from Later: ' || p_why, p_lead => p_lead);
  end if;
end $$;

-- ============================================================ interest dots and the next step
-- The dots are a plain count (Module 1, Interest): each line adds or takes one; the sum stops at 0 and 5;
-- a lead that is not a fit has 0 and a grey tag. The numbers sit in Settings (crm.dots). The lines are kept
-- on the lead in words (dots_why) so the lead page can list them.
create or replace function private.lead_refresh(p_lead uuid) returns void
language plpgsql security definer set search_path = public as $$
declare
  c        jsonb := coalesce(private.crm()->'dots', '{}');
  v_bill   numeric := coalesce((c->>'bill_min')::numeric, 2500);
  v_tries  int := coalesce((c->>'no_answer_tries')::int, 3);
  v_soon   int := coalesce((c->>'decides_within_days')::int, 30);
  v_late   int := coalesce((c->>'decides_after_days')::int, 60);
  v_today  date := private.local_day(now());
  l        public.leads%rowtype;
  v_survey text;
  v_calls  text[];
  v_tags   text[];
  v_talked timestamptz;
  v_grey   boolean;
  adds     text[] := '{}';
  takes    text[] := '{}';
begin
  select * into l from public.leads where id = p_lead;
  if not found then return; end if;
  select result into v_survey from public.surveys where lead_id = p_lead order by done_at desc limit 1;
  v_grey := l.status = 'not_a_fit' or l.fit is not distinct from 'not_a_fit' or l.own_house is false
            or v_survey is not distinct from 'not_feasible';
  select coalesce(array_agg(result order by at desc), '{}') into v_calls
    from (select result, at from public.timeline where lead_id = p_lead and kind = 'call' order by at desc limit v_tries) x;
  select max(at) into v_talked from public.timeline where lead_id = p_lead and kind = 'call' and result = 'talked';
  select coalesce(array_agg(distinct tg), '{}') into v_tags from public.timeline, unnest(tags) tg where lead_id = p_lead;

  if not v_grey then
    if l.own_house then adds := adds || 'Own house'::text; end if;
    if l.monthly_bill >= v_bill then adds := adds || ('Bill of ₹' || to_char(v_bill, 'FM999,999') || ' a month or more'); end if;
    if l.decides_by <= v_today + v_soon then adds := adds || ('Decides within ' || v_soon || ' days'); end if;
    if v_calls[1] = 'talked' then adds := adds || 'Answered the last call'::text; end if;
    if 'replied_whatsapp' = any (v_tags) then adds := adds || 'Replied on WhatsApp'::text; end if;
    if 'asked_quote_or_visit' = any (v_tags) then adds := adds || 'Asked for the quote or the visit'::text; end if;
    if l.source = 'referral' or l.referrer_customer_id is not null or l.referrer_name is not null then
      adds := adds || 'Came by referral'::text;
    end if;
    if v_survey in ('feasible', 'feasible_with_fixes') then adds := adds || 'Roof feasible'::text; end if;
    if l.temperature = 'hot' and v_survey is not null then adds := adds || 'Marked Hot after the visit'::text; end if;

    if (cardinality(v_calls) >= v_tries and v_calls <@ array['no_answer', 'busy', 'switched_off'])
       or exists (select 1 from public.timeline where lead_id = p_lead and 'not_answering' = any (tags)
                   and at > coalesce(v_talked, '-infinity')) then
      takes := takes || ('No answer on ' || v_tries || ' tries in a row');
    end if;
    if 'price' = any (v_tags) then takes := takes || 'Said the price is too high'::text; end if;
    if 'comparing' = any (v_tags) then takes := takes || 'Comparing 3 vendors'::text; end if;
    if l.pay_way = 'bank_loan' and not l.loan_precheck_done then takes := takes || 'Wants a loan, pre-check not done'::text; end if;
    if l.decides_by >= v_today + v_late then takes := takes || ('Decides after ' || v_late || ' days or more'); end if;
  end if;

  update public.leads set
    dots = case when v_grey then 0 else greatest(0, least(5, cardinality(adds) - cardinality(takes))) end,
    dots_why = jsonb_build_object('adds', to_jsonb(adds), 'takes', to_jsonb(takes), 'grey', v_grey)
  where id = p_lead;
end $$;

-- The lead's next step is its earliest open task, kept up to date whenever a task changes.
create or replace function private.lead_next_step(p_lead uuid) returns void
language sql security definer set search_path = public as $$
  update public.leads l set (next_step, next_step_at, next_step_owner) =
    (select t.title, t.due_at, t.owner_id from public.tasks t where t.lead_id = l.id and t.status = 'open'
      order by t.due_at limit 1)
   where l.id = p_lead
$$;

create or replace function private.tasks_after_change() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op in ('UPDATE', 'DELETE') and old.lead_id is not null then perform private.lead_next_step(old.lead_id); end if;
  if tg_op in ('INSERT', 'UPDATE') and new.lead_id is not null then perform private.lead_next_step(new.lead_id); end if;
  return null;
end $$;

create trigger tasks_next_step after insert or update or delete on public.tasks
  for each row execute function private.tasks_after_change();

-- The words for keys, for timeline lines and pushes.
create or replace function private.word(p text) returns text
language sql immutable as $$
  select case p
    when 'talked' then 'Talked' when 'no_answer' then 'No answer' when 'busy' then 'Busy' when 'switched_off' then 'Switched off'
    when 'call_back' then 'Asked to call back' when 'wrong_number' then 'Wrong number' when 'met' then 'Met'
    when 'couldnt_meet' then 'Couldn''t meet' when 'fit' then 'Fit' when 'fit_with_fixes' then 'Fit with fixes'
    when 'not_a_fit' then 'Not a fit' when 'feasible' then 'Feasible' when 'feasible_with_fixes' then 'Feasible with fixes'
    when 'feasible_with_changes' then 'Feasible with changes' when 'not_feasible' then 'Not feasible'
    when 'couldnt_check' then 'Couldn''t check' when 'back_to_owner' then 'Reached, back to the owner'
    when 'taken' then 'Reached, kept by the helper' when 'reassigned' then 'Reached, given to another executive'
    when 'later' then 'Decides later' when 'lost' then 'Not interested' when 'not_reachable' then 'Not reachable'
    when 'website' then 'Website form' when 'ivr' then 'IVR call' when 'whatsapp' then 'WhatsApp' when 'call' then 'Call'
    when 'walk_in' then 'Walk-in' when 'camp' then 'Camp' when 'referral' then 'Referral' when 'meta_form' then 'Meta lead form'
    when 'indiamart' then 'IndiaMART' when 'justdial' then 'JustDial' when 'list' then 'List' when 'old_crm' then 'Old CRM'
    when 'morning' then 'Morning' when 'afternoon' then 'Afternoon' when 'evening' then 'Evening'
    when 'amc_visit' then 'AMC visit'
    else upper(left(p, 1)) || replace(substr(p, 2), '_', ' ') end
$$;

-- The fields staff may type on a lead: quick add, the qualifying questions, corrections. One list, used by
-- lead_create, lead_update and lead_qualify. Returns the names of the fields that changed.
create or replace function private.lead_apply(p_lead uuid, p_at timestamptz, p_details jsonb) returns text[]
language plpgsql security definer set search_path = public as $$
declare
  v_keys text[] := array['name', 'phones', 'second_contact_name', 'second_contact_phone', 'address', 'area', 'lat', 'lng',
    'own_house', 'name_on_bill', 'names_match', 'monthly_bill', 'monthly_units', 'discom', 'consumer_no', 'connection_type',
    'sanctioned_kw', 'phase', 'roof_type', 'shadow_free_sqft', 'floors', 'pay_way', 'loan_bank', 'customer_age',
    'aadhaar_mobile_linked', 'running_emis', 'loan_precheck_done', 'decider', 'decides_by', 'wanted_by', 'wants', 'temperature'];
  v_in   jsonb;
  v_old  jsonb := (select to_jsonb(l) from public.leads l where l.id = p_lead);
  v_new  jsonb;
begin
  select coalesce(jsonb_object_agg(key, value), '{}') into v_in
    from jsonb_each(coalesce(p_details, '{}')) where key = any (v_keys);
  if v_in ? 'phones' then
    v_in := jsonb_set(v_in, '{phones}', (select to_jsonb(array_agg(distinct private.clean_phone(p)))
                                          from jsonb_array_elements_text(v_in->'phones') p));
  end if;
  if nullif(v_in->>'second_contact_phone', '') is not null then
    v_in := jsonb_set(v_in, '{second_contact_phone}', to_jsonb(private.clean_phone(v_in->>'second_contact_phone')));
  end if;
  if v_in = '{}' then return '{}'; end if;
  execute format('update public.leads l set (%s) = (select %s from jsonb_populate_record(l, $1) r), updated_at = $2 where l.id = $3',
                 array_to_string(v_keys, ', '), (select string_agg('r.' || k, ', ') from unnest(v_keys) k))
    using v_in, p_at, p_lead;
  v_new := (select to_jsonb(l) from public.leads l where l.id = p_lead);
  return (select coalesce(array_agg(k order by k), '{}') from unnest(v_keys) k where v_old->k is distinct from v_new->k);
end $$;

-- ============================================================ lead actions
-- New lead: from Quick add, a call, a walk-in or the website function. A number that already has an open
-- lead stops with duplicate_phone (the detail is that lead's id). The person who adds it owns it, unless
-- someone who assigns leads gives it to another person; the first call is due in 5 minutes of office time.
create or replace function private.lead_create(p_by uuid, p_at timestamptz, p_name text, p_phone text, p_area text,
  p_source text default 'walk_in', p_details jsonb default '{}', p_owner uuid default null) returns public.leads
language plpgsql security definer set search_path = public as $$
declare
  v_phone text := private.clean_phone(p_phone);
  v_dup   uuid := (select id from public.leads where v_phone = any (phones) and status in ('open', 'later') limit 1);
  v_owner uuid := coalesce(p_owner, p_by);
  v       public.leads%rowtype;
begin
  if v_dup is not null then raise exception 'duplicate_phone' using detail = v_dup::text; end if;
  perform private.need(v_owner = p_by or private.can(p_by, 'leads.assign'), 'not_allowed');
  perform private.need(exists (select 1 from public.staff where id = v_owner and active), 'not_staff');
  insert into public.leads (name, phones, area, source, campaign, ad, utm, referrer_customer_id, referrer_name, form_answers,
                            owner_id, telecaller_id, customer_id, created_by, created_at, updated_at)
  values (btrim(p_name), array[v_phone], nullif(btrim(p_area), ''), coalesce(p_source, 'walk_in'),
          p_details->>'campaign', p_details->>'ad', coalesce(p_details->'utm', '{}'),
          (p_details->>'referrer_customer_id')::uuid, p_details->>'referrer_name', coalesce(p_details->'form_answers', '{}'),
          v_owner,
          case when private.can(v_owner, 'leads.sales_team') then v_owner else private.first_with_right('leads.sales_team') end,
          (select c.id from public.customers c where v_phone = any (c.phones) order by c.created_at limit 1),
          p_by, p_at, p_at)
  returning * into v;
  perform private.lead_apply(v.id, p_at, coalesce(p_details, '{}') - 'phones' - 'name');
  perform private.log_event(p_by, p_at, 'created', 'New lead from ' || private.word(v.source) || ', added by '
            || private.staff_name(p_by) || case when v_owner <> p_by then ', given to ' || private.staff_name(v_owner) else '' end,
            p_lead => v.id);
  perform private.task_new(p_by, p_at, 'first_call', 'First call: ' || v.name,
            private.office_due(p_at, coalesce((private.crm()->>'first_call_minutes')::int, 5)), v_owner,
            p_lead => v.id, p_reason => 'New lead from ' || private.word(v.source));
  perform private.lead_refresh(v.id);
  select * into v from public.leads where id = v.id;
  return v;
end $$;

create or replace function private.lead_update(p_by uuid, p_at timestamptz, p_lead uuid, p_details jsonb) returns public.leads
language plpgsql security definer set search_path = public as $$
declare
  v_changed text[];
  v public.leads%rowtype := private.lead_for_work(p_by, p_lead, false);
begin
  v_changed := private.lead_apply(p_lead, p_at, p_details);
  if cardinality(v_changed) > 0 then
    perform private.log_event(p_by, p_at, 'details', 'Details updated by ' || private.staff_name(p_by) || ': '
              || replace(array_to_string(v_changed, ', '), '_', ' '), p_lead => p_lead,
              p_detail => jsonb_build_object('fields', v_changed));
  end if;
  perform private.lead_refresh(p_lead);
  select * into v from public.leads where id = p_lead;
  return v;
end $$;

-- The qualifying questions on the first call: answers, then Fit, Fit with fixes or Not a fit (reason
-- required, and it closes the lead). The size suggestion uses Quote Maker's figures from Settings.
create or replace function private.lead_qualify(p_by uuid, p_at timestamptz, p_lead uuid, p_answers jsonb, p_fit text,
  p_reason text default null) returns public.leads
language plpgsql security definer set search_path = public as $$
declare
  c    jsonb := private.crm();
  v    public.leads%rowtype := private.lead_for_work(p_by, p_lead);
  v_kw numeric;
begin
  perform private.need(p_fit in ('fit', 'fit_with_fixes', 'not_a_fit'), 'invalid_value');
  perform private.lead_apply(p_lead, p_at, p_answers);
  select * into v from public.leads where id = p_lead;
  v_kw := round(v.monthly_units / (coalesce((c->>'units_per_kw_day')::numeric, 4.2) * 30), 1);
  if v.shadow_free_sqft is not null then
    v_kw := least(coalesce(v_kw, 999), floor(v.shadow_free_sqft / coalesce((c->>'sqft_per_kw')::numeric, 100) * 10) / 10);
  end if;
  update public.leads set fit = p_fit, suggested_kw = v_kw, updated_at = p_at where id = p_lead;
  perform private.log_event(p_by, p_at, 'details', 'Qualifying questions answered by ' || private.staff_name(p_by) || ': '
            || private.word(p_fit), p_lead => p_lead, p_detail => jsonb_build_object('fit', p_fit, 'suggested_kw', v_kw));
  perform private.lead_to_stage(p_by, p_at, p_lead, 'contacted');
  if p_fit = 'not_a_fit' then
    perform private.lead_mark_lost(p_by, p_at, p_lead, p_reason, null, null, null, true);
  end if;
  perform private.lead_refresh(p_lead);
  select * into v from public.leads where id = p_lead;
  return v;
end $$;

-- Only Anjali and Shravan give a lead to someone (leads.assign, checked by the public function). The calls
-- waiting on it are cancelled and the new owner gets the first task picked: call to understand what the
-- customer wants, make the quote, or visit, due within the hour of office time (Settings). Booked visits
-- keep their executive. The old owner is told.
create or replace function private.lead_assign(p_by uuid, p_at timestamptz, p_lead uuid, p_to uuid,
  p_first_task text default 'understand_call', p_note text default null) returns public.leads
language plpgsql security definer set search_path = public as $$
declare
  v     public.leads%rowtype := private.lead_for_work(p_by, p_lead);
  v_old uuid := v.owner_id;
  v_due timestamptz := private.office_due(p_at, coalesce((private.crm()->>'first_task_minutes')::int, 60));
begin
  perform private.need(exists (select 1 from public.staff where id = p_to and active), 'not_staff');
  perform private.need(p_first_task is null or p_first_task in ('understand_call', 'quote', 'visit'), 'invalid_value');
  if v_old is not distinct from p_to then return v; end if;
  update public.leads set owner_id = p_to, updated_at = p_at where id = p_lead;
  perform private.tasks_cancel(p_by, p_at, 'Lead given to ' || private.staff_name(p_to), p_lead => p_lead,
            p_kinds => array['first_call', 'understand_call', 'follow_up', 'call_back']);
  if p_first_task = 'quote' then
    perform private.quote_task(p_by, p_at, p_lead, p_to, v_due);
  elsif p_first_task is not null then
    perform private.task_new(p_by, p_at, p_first_task,
              case p_first_task when 'visit' then 'Visit: ' else 'Call to understand what the customer wants: ' end || v.name,
              v_due, p_to, p_lead => p_lead, p_reason => coalesce(p_note, 'Lead given by ' || private.staff_name(p_by)));
  end if;
  perform private.log_event(p_by, p_at, 'assigned', 'Given to ' || private.staff_name(p_to) || ' by ' || private.staff_name(p_by),
            p_lead => p_lead, p_note => p_note, p_detail => jsonb_build_object('from', v_old, 'to', p_to));
  perform private.notify(p_by, v_old, 'lead_moved', 'Lead moved: ' || v.name, 'Given to ' || private.staff_name(p_to)
            || coalesce('. ' || p_note, ''), 'leads', p_lead);
  select * into v from public.leads where id = p_lead;
  return v;
end $$;

-- Who a next step belongs to: the person writing it when they own or help on the lead, else the owner.
create or replace function private.next_step_owner(p_by uuid, p_lead uuid) returns uuid
language sql stable security definer set search_path = public as $$
  select case when l.owner_id = p_by or exists (select 1 from public.lead_helpers h where h.lead_id = l.id and h.staff_id = p_by)
              then p_by else l.owner_id end
    from public.leads l where l.id = p_lead
$$;

-- The outcome sheet after a call. The result, what happened, tags, and the next step: a new call at
-- p_next_at, or a step made just before (a visit, a help request, Later, Lost or Won). It cannot end empty
-- on an open lead. A call on a closed lead is kept as history and does not reopen it. Results are typed
-- by hand until the IVR log is connected, so verified stays false.
create or replace function private.lead_log_call(p_by uuid, p_at timestamptz, p_lead uuid, p_result text,
  p_note text default null, p_tags text[] default '{}', p_next_at timestamptz default null, p_task uuid default null)
returns public.timeline
language plpgsql security definer set search_path = public as $$
declare
  v    public.leads%rowtype := private.lead_for_work(p_by, p_lead, false);
  v_id bigint;
  r    public.timeline%rowtype;
begin
  perform private.need(p_result in ('talked', 'no_answer', 'busy', 'switched_off', 'call_back', 'wrong_number'), 'invalid_value');
  perform private.need(p_next_at is null or p_next_at > p_at, 'next_step_in_past');
  v_id := private.log_event(p_by, p_at, 'call', 'Call by ' || private.staff_name(p_by) || ': ' || private.word(p_result),
            p_lead => p_lead, p_note => p_note, p_result => p_result, p_tags => p_tags, p_next_at => p_next_at,
            p_verified => false, p_ref_table => case when p_task is not null then 'tasks' end, p_ref_id => p_task);
  if p_task is not null then
    perform private.need(exists (select 1 from public.tasks where id = p_task and lead_id = p_lead), 'not_found');
    perform private.task_close(p_by, p_at, p_task, 'done', private.word(p_result) || coalesce(': ' || nullif(btrim(p_note), ''), ''));
  end if;
  if p_next_at is not null then
    perform private.task_new(p_by, p_at, case when p_result = 'call_back' then 'call_back' else 'follow_up' end,
              'Call ' || v.name, p_next_at, private.next_step_owner(p_by, p_lead), p_lead => p_lead,
              p_reason => coalesce(nullif(btrim(p_note), ''), private.word(p_result)));
  end if;
  if v.status = 'open' and p_result = 'talked' then perform private.lead_to_stage(p_by, p_at, p_lead, 'contacted'); end if;
  if v.status = 'later' and private.local_day(p_at) >= v.revive_on then
    perform private.lead_reopen(p_by, p_at, p_lead, 'the call on the call-back date');
  end if;
  select * into v from public.leads where id = p_lead;
  perform private.need(v.status <> 'open' or exists (select 1 from public.tasks where lead_id = p_lead and status = 'open'),
                       'next_step_required');
  perform private.lead_refresh(p_lead);
  select * into r from public.timeline where id = v_id;
  return r;
end $$;

-- Add a note: anyone on the lead, at any time, in their own words; tags are the picks under the box; the
-- next step is optional ("No next step").
create or replace function private.lead_add_note(p_by uuid, p_at timestamptz, p_lead uuid, p_note text,
  p_tags text[] default '{}', p_next_at timestamptz default null) returns public.timeline
language plpgsql security definer set search_path = public as $$
declare
  v    public.leads%rowtype := private.lead_for_work(p_by, p_lead, false);
  v_id bigint;
  r    public.timeline%rowtype;
begin
  perform private.need(length(btrim(coalesce(p_note, ''))) > 0 or cardinality(p_tags) > 0, 'note_required');
  perform private.need(p_next_at is null or p_next_at > p_at, 'next_step_in_past');
  v_id := private.log_event(p_by, p_at, 'note', 'Note by ' || private.staff_name(p_by), p_lead => p_lead, p_note => p_note,
            p_tags => p_tags, p_next_at => p_next_at);
  if p_next_at is not null then
    perform private.task_new(p_by, p_at, 'follow_up', 'Call ' || v.name, p_next_at, private.next_step_owner(p_by, p_lead),
              p_lead => p_lead, p_reason => coalesce(nullif(btrim(p_note), ''), array_to_string(p_tags, ', ')));
  end if;
  perform private.lead_refresh(p_lead);
  select * into r from public.timeline where id = v_id;
  return r;
end $$;

-- Ask Anjali to help: the lead stays with the person asking; she becomes a helper and gets a Help request
-- at the top of her My Day. One open request per lead, so the customer is not called by two people.
create or replace function private.help_ask(p_by uuid, p_at timestamptz, p_lead uuid, p_message text,
  p_asks text[] default '{}', p_to uuid default null) returns public.help_requests
language plpgsql security definer set search_path = public as $$
declare
  v    public.leads%rowtype := private.lead_for_work(p_by, p_lead);
  v_to uuid := coalesce(p_to, v.telecaller_id, private.first_with_right('leads.sales_team'));
  r    public.help_requests%rowtype;
begin
  perform private.need(v_to is not null and v_to <> p_by, 'not_allowed');
  perform private.need(exists (select 1 from public.staff where id = v_to and active), 'not_staff');
  perform private.need(not exists (select 1 from public.help_requests where lead_id = p_lead and status = 'open'), 'help_already_open');
  insert into public.help_requests (lead_id, from_staff, to_staff, message, asks, created_at)
  values (p_lead, p_by, v_to, btrim(p_message), coalesce(p_asks, '{}'), p_at) returning * into r;
  insert into public.lead_helpers (lead_id, staff_id, added_by, added_at) values (p_lead, v_to, p_by, p_at) on conflict do nothing;
  update public.help_requests set task_id = private.task_new(p_by, p_at, 'help_request',
           'Help request from ' || private.staff_name(p_by) || ': ' || v.name, p_at, v_to, p_lead => p_lead,
           p_reason => btrim(p_message), p_ref_table => 'help_requests', p_ref_id => r.id)
   where id = r.id returning * into r;
  perform private.log_event(p_by, p_at, 'help', private.staff_name(p_by) || ' asked ' || private.staff_name(v_to) || ' to help',
            p_lead => p_lead, p_note => p_message, p_ref_table => 'help_requests', p_ref_id => r.id,
            p_detail => jsonb_build_object('asks', r.asks));
  return r;
end $$;

-- How the helper closes it (Module 1): back to the owner with his next step; she keeps it or gives it to
-- another executive (the only way a lead leaves him); Later or Lost; or Not reachable, which makes it hers
-- to nurture, Later with a call-back in 30 days (Settings).
create or replace function private.help_close(p_by uuid, p_at timestamptz, p_request uuid, p_outcome text,
  p_note text default null, p_next_at timestamptz default null, p_to uuid default null, p_until date default null)
returns public.help_requests
language plpgsql security definer set search_path = public as $$
declare
  r public.help_requests%rowtype;
  v public.leads%rowtype;
begin
  select * into r from public.help_requests where id = p_request for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(r.to_staff = p_by or private.can(p_by, 'leads.assign'), 'not_allowed');
  perform private.need(r.status = 'open', 'help_not_open');
  perform private.need(p_outcome in ('back_to_owner', 'taken', 'reassigned', 'later', 'lost', 'not_reachable')
                       and r.lead_id is not null or p_outcome = 'done', 'invalid_value');
  if r.lead_id is not null then v := private.lead_for_work(p_by, r.lead_id); end if;
  if p_outcome = 'back_to_owner' then
    perform private.need(length(btrim(coalesce(p_note, ''))) > 0 and p_next_at > p_at, 'next_step_required');
    perform private.task_new(p_by, p_at, 'follow_up', 'Call ' || v.name || ' (from ' || private.staff_name(p_by) || ')',
              p_next_at, v.owner_id, p_lead => v.id, p_reason => btrim(p_note));
  elsif p_outcome = 'taken' then
    perform private.lead_assign(p_by, p_at, v.id, p_by, null, p_note);
  elsif p_outcome = 'reassigned' then
    perform private.need(p_to is not null and p_to <> v.owner_id, 'invalid_value');
    perform private.lead_assign(p_by, p_at, v.id, p_to, 'understand_call', p_note);
  elsif p_outcome = 'later' then
    perform private.lead_mark_later(p_by, p_at, v.id, p_until, p_note);
  elsif p_outcome = 'lost' then
    perform private.lead_mark_lost(p_by, p_at, v.id, coalesce(nullif(btrim(p_note), ''), 'Not interested'));
  elsif p_outcome = 'not_reachable' then
    perform private.lead_assign(p_by, p_at, v.id, r.to_staff, null, 'Not reachable');
    perform private.lead_mark_later(p_by, p_at, v.id,
              private.local_day(p_at) + coalesce((private.crm()->>'not_reachable_days')::int, 30), 'Not reachable');
  end if;
  update public.help_requests set status = 'closed', outcome = p_outcome, outcome_note = nullif(btrim(p_note), ''),
         closed_by = p_by, closed_at = p_at where id = r.id returning * into r;
  perform private.task_close(p_by, p_at, r.task_id, 'done', private.word(p_outcome));
  perform private.log_event(p_by, p_at, 'help', 'Help request closed by ' || private.staff_name(p_by) || ': ' || private.word(p_outcome),
            p_lead => r.lead_id, p_job => r.job_id, p_note => p_note, p_ref_table => 'help_requests', p_ref_id => r.id);
  if p_outcome in ('later', 'lost', 'not_reachable', 'done') then
    perform private.notify(p_by, r.from_staff, 'help_answer', private.staff_name(p_by) || ': ' || private.word(p_outcome),
              p_note, 'help_requests', r.id);
  end if;
  return r;
end $$;

-- Lost (reason required), or Not a fit (reason required): open tasks, visits and checks are cancelled
-- and sent quotes are marked Lost.
create or replace function private.lead_mark_lost(p_by uuid, p_at timestamptz, p_lead uuid, p_reason text,
  p_note text default null, p_competitor text default null, p_competitor_price numeric default null,
  p_not_a_fit boolean default false) returns public.leads
language plpgsql security definer set search_path = public as $$
declare v public.leads%rowtype := private.lead_for_work(p_by, p_lead);
begin
  perform private.need(length(btrim(coalesce(p_reason, ''))) > 0, 'reason_required');
  update public.leads set status = case when p_not_a_fit then 'not_a_fit' else 'lost' end, close_reason = btrim(p_reason),
         competitor = coalesce(p_competitor, competitor), competitor_price = coalesce(p_competitor_price, competitor_price),
         revive_on = null, updated_at = p_at
   where id = p_lead;
  perform private.tasks_cancel(p_by, p_at, 'Lead closed', p_lead => p_lead);
  update public.survey_bookings set status = 'cancelled', outcome_note = 'Lead closed', updated_at = p_at
   where lead_id = p_lead and status in ('pencilled', 'confirmed');
  update public.site_checks set status = 'cancelled' where lead_id = p_lead and status = 'asked';
  update public.help_requests set status = 'closed', outcome = 'lost', closed_by = p_by, closed_at = p_at
   where lead_id = p_lead and status = 'open';
  update public.quotes set status = 'lost' where lead_id = p_lead and status = 'sent';
  perform private.log_event(p_by, p_at, 'status', case when p_not_a_fit then 'Not a fit: ' else 'Lost: ' end || btrim(p_reason),
            p_lead => p_lead, p_note => p_note,
            p_detail => jsonb_build_object('competitor', p_competitor, 'competitor_price', p_competitor_price));
  perform private.lead_refresh(p_lead);
  select * into v from public.leads where id = p_lead;
  return v;
end $$;

-- Later until a date: no calls until then; the calls waiting are cancelled and one call is due on the date,
-- for whoever has the lead. Booked visits are left as they are (Simplest rule: the executive moves or
-- cancels them).
create or replace function private.lead_mark_later(p_by uuid, p_at timestamptz, p_lead uuid, p_until date,
  p_reason text default null) returns public.leads
language plpgsql security definer set search_path = public as $$
declare v public.leads%rowtype := private.lead_for_work(p_by, p_lead);
begin
  perform private.need(p_until > private.local_day(p_at), 'date_required');
  update public.leads set status = 'later', revive_on = p_until, close_reason = nullif(btrim(p_reason), ''), updated_at = p_at
   where id = p_lead;
  perform private.tasks_cancel(p_by, p_at, 'Later until ' || to_char(p_until, 'FMDD Mon'), p_lead => p_lead,
            p_kinds => array['first_call', 'understand_call', 'follow_up', 'call_back']);
  perform private.task_new(p_by, p_at, 'call_back', 'Call back: ' || v.name,
            private.local_at(p_until, coalesce((private.crm()->>'follow_up_time')::time, '11:00')), v.owner_id,
            p_lead => p_lead, p_reason => coalesce(nullif(btrim(p_reason), ''), 'Later until today'));
  perform private.log_event(p_by, p_at, 'status', 'Later until ' || to_char(p_until, 'FMDD Mon YYYY')
            || coalesce(': ' || nullif(btrim(p_reason), ''), ''), p_lead => p_lead);
  perform private.lead_refresh(p_lead);
  select * into v from public.leads where id = p_lead;
  return v;
end $$;

-- ============================================================ the survey booking board
create or replace function private.slot_start(p_slot text) returns time
language sql stable as $$
  select coalesce((private.crm()->'slots'->p_slot->>0)::time,
                  case p_slot when 'morning' then '10:00'::time when 'afternoon' then '13:00'::time else '16:00'::time end)
$$;

-- When a visit must have its executive: morning visits by 7 pm the day before, afternoon and evening
-- visits by 1 pm the same day (Settings).
create or replace function private.assign_deadline(p_day date, p_slot text) returns timestamptz
language sql stable as $$
  select case when p_slot = 'morning'
    then private.local_at(p_day - 1, coalesce((private.crm()->>'assign_morning_by')::time, '19:00'))
    else private.local_at(p_day, coalesce((private.crm()->>'assign_later_by')::time, '13:00')) end
$$;

-- The visits an executive already has in a slot, this one left out.
create or replace function private.slot_load(p_exec uuid, p_day date, p_slot text, p_except uuid) returns int
language sql stable security definer set search_path = public as $$
  select count(*)::int from public.survey_bookings
   where executive_id = p_exec and day = p_day and slot = p_slot and id is distinct from p_except
     and status in ('pencilled', 'confirmed', 'met', 'done')
$$;

create or replace function private.visit_when(b public.survey_bookings) returns text
language sql stable as $$
  select to_char(b.day, 'Dy FMDD Mon') || ', ' || lower(private.word(b.slot))
         || coalesce(' at ' || to_char(b.exact_time, 'FMHH12:MI am'), '')
$$;

-- The tasks a booking makes: for its executive the call before he leaves (60 minutes before, Settings) and
-- the visit; with no executive yet, Assign the visit for the person who booked it, due by the deadline.
create or replace function private.visit_tasks(p_by uuid, p_at timestamptz, p_booking uuid) returns void
language plpgsql security definer set search_path = public as $$
declare
  b      public.survey_bookings%rowtype;
  v_name text;
begin
  select * into b from public.survey_bookings where id = p_booking;
  select name into v_name from public.leads where id = b.lead_id;
  perform private.tasks_cancel(p_by, p_at, 'Visit changed', p_ref_id => p_booking,
            p_kinds => array['call_before_visit', 'visit', 'assign_visit']);
  if b.status not in ('pencilled', 'confirmed') then return; end if;
  if b.executive_id is null then
    perform private.task_new(p_by, p_at, 'assign_visit', 'Assign the visit: ' || v_name, greatest(p_at, b.assign_by), b.booked_by,
              p_lead => b.lead_id, p_reason => private.visit_when(b), p_ref_table => 'survey_bookings', p_ref_id => b.id);
  else
    perform private.task_new(p_by, p_at, 'call_before_visit', 'Call before you leave: ' || v_name,
              greatest(p_at, b.visit_at - make_interval(mins => coalesce((private.crm()->>'call_before_visit_minutes')::int, 60))),
              b.executive_id, p_lead => b.lead_id, p_reason => private.visit_when(b), p_ref_table => 'survey_bookings', p_ref_id => b.id);
    perform private.task_new(p_by, p_at, 'visit', 'Visit: ' || v_name || coalesce(', ' || b.area, ''), b.visit_at, b.executive_id,
              p_lead => b.lead_id, p_reason => private.visit_when(b), p_ref_table => 'survey_bookings', p_ref_id => b.id);
  end if;
end $$;

-- Book a visit: the day, the slot, the exact time if the customer gave one, and the executive (or later).
-- Those who assign book for anyone; an executive books only for himself. Over the comfortable number in the
-- slot (2, Settings) it stays pencilled until the executive accepts it himself.
create or replace function private.survey_book(p_by uuid, p_at timestamptz, p_lead uuid, p_day date, p_slot text,
  p_time time default null, p_executive uuid default null, p_confirm boolean default true) returns public.survey_bookings
language plpgsql security definer set search_path = public as $$
declare
  v        public.leads%rowtype := private.lead_for_work(p_by, p_lead);
  b        public.survey_bookings%rowtype;
  v_cap    boolean;
  v_status text;
begin
  perform private.need(p_slot in ('morning', 'afternoon', 'evening'), 'invalid_value');
  perform private.need(p_day >= private.local_day(p_at), 'date_in_past');
  perform private.need(private.can(p_by, 'leads.assign') or p_executive = p_by, 'not_allowed');
  perform private.need(p_executive is null or exists (select 1 from public.staff where id = p_executive and active), 'not_staff');
  perform private.need(not exists (select 1 from public.survey_bookings where lead_id = p_lead
                                    and status in ('pencilled', 'confirmed', 'met')), 'visit_already_booked');
  v_cap := p_executive is not null
           and private.slot_load(p_executive, p_day, p_slot, null) >= coalesce((private.crm()->>'visits_per_slot')::int, 2);
  v_status := case when p_executive is not null and p_confirm and (not v_cap or p_executive = p_by) then 'confirmed' else 'pencilled' end;
  insert into public.survey_bookings (lead_id, day, slot, exact_time, visit_at, executive_id, status, over_cap, assign_by, area,
                                      booked_by, booked_at, confirmed_by, confirmed_at, updated_at)
  values (p_lead, p_day, p_slot, p_time, private.local_at(p_day, coalesce(p_time, private.slot_start(p_slot))), p_executive,
          v_status, v_cap, private.assign_deadline(p_day, p_slot), v.area, p_by, p_at,
          case when v_status = 'confirmed' then p_by end, case when v_status = 'confirmed' then p_at end, p_at)
  returning * into b;
  update public.tasks set status = 'done', outcome = 'Visit booked', done_by = p_by, done_at = p_at
   where lead_id = p_lead and kind = 'visit' and ref_id is null and status = 'open';
  perform private.visit_tasks(p_by, p_at, b.id);
  perform private.lead_reopen(p_by, p_at, p_lead, 'a visit was booked');
  perform private.lead_to_stage(p_by, p_at, p_lead, 'survey_booked');
  perform private.log_event(p_by, p_at, 'survey', 'Visit booked for ' || private.visit_when(b) || ' with '
            || coalesce(private.staff_name(b.executive_id), 'no executive yet') || ' by ' || private.staff_name(p_by)
            || case when v_status = 'pencilled' then ' (pencilled in)' else '' end,
            p_lead => p_lead, p_ref_table => 'survey_bookings', p_ref_id => b.id);
  return b;
end $$;

-- Move a visit (a new time from the call before the visit, or a new executive). Those who assign move any
-- visit; the executive moves his own but cannot give it to someone else.
create or replace function private.survey_move(p_by uuid, p_at timestamptz, p_booking uuid, p_day date, p_slot text,
  p_time time default null, p_executive uuid default null, p_reason text default null) returns public.survey_bookings
language plpgsql security definer set search_path = public as $$
declare
  b     public.survey_bookings%rowtype;
  v_old public.survey_bookings%rowtype;
  v_cap boolean;
begin
  select * into b from public.survey_bookings where id = p_booking for update;
  if not found then raise exception 'not_found'; end if;
  perform private.lead_for_work(p_by, b.lead_id);
  perform private.need(b.status in ('pencilled', 'confirmed'), 'visit_not_open');
  perform private.need(private.can(p_by, 'leads.assign') or (b.executive_id = p_by and p_executive = p_by), 'not_allowed');
  perform private.need(p_slot in ('morning', 'afternoon', 'evening'), 'invalid_value');
  perform private.need(p_day >= private.local_day(p_at), 'date_in_past');
  v_old := b;
  v_cap := p_executive is not null
           and private.slot_load(p_executive, p_day, p_slot, b.id) >= coalesce((private.crm()->>'visits_per_slot')::int, 2);
  update public.survey_bookings set day = p_day, slot = p_slot, exact_time = p_time, executive_id = p_executive,
         visit_at = private.local_at(p_day, coalesce(p_time, private.slot_start(p_slot))),
         status = case when p_executive is null or (v_cap and p_executive <> p_by) then 'pencilled' else status end,
         over_cap = v_cap, assign_by = private.assign_deadline(p_day, p_slot), updated_at = p_at
   where id = b.id returning * into b;
  perform private.visit_tasks(p_by, p_at, b.id);
  perform private.log_event(p_by, p_at, 'survey', 'Visit moved to ' || private.visit_when(b) || ' with '
            || coalesce(private.staff_name(b.executive_id), 'no executive yet') || ' by ' || private.staff_name(p_by),
            p_lead => b.lead_id, p_note => p_reason, p_ref_table => 'survey_bookings', p_ref_id => b.id,
            p_detail => jsonb_build_object('from', jsonb_build_object('day', v_old.day, 'slot', v_old.slot, 'time', v_old.exact_time,
                                                                      'executive', v_old.executive_id)));
  if v_old.executive_id is distinct from b.executive_id then
    perform private.notify(p_by, v_old.executive_id, 'visit_moved', 'Visit moved to someone else',
              (select name from public.leads where id = b.lead_id), 'survey_bookings', b.id);
  end if;
  return b;
end $$;

-- A pencilled visit is confirmed with the executive; one over the slot's number only by the executive himself.
create or replace function private.survey_confirm(p_by uuid, p_at timestamptz, p_booking uuid) returns public.survey_bookings
language plpgsql security definer set search_path = public as $$
declare b public.survey_bookings%rowtype;
begin
  select * into b from public.survey_bookings where id = p_booking for update;
  if not found then raise exception 'not_found'; end if;
  perform private.lead_for_work(p_by, b.lead_id);
  perform private.need(b.status = 'pencilled' and b.executive_id is not null, 'visit_not_open');
  perform private.need(b.executive_id = p_by or (not b.over_cap and private.can(p_by, 'leads.assign')), 'not_allowed');
  update public.survey_bookings set status = 'confirmed', confirmed_by = p_by, confirmed_at = p_at, updated_at = p_at
   where id = b.id returning * into b;
  perform private.log_event(p_by, p_at, 'survey', 'Visit confirmed by ' || private.staff_name(p_by), p_lead => b.lead_id,
            p_ref_table => 'survey_bookings', p_ref_id => b.id);
  return b;
end $$;

create or replace function private.survey_cancel(p_by uuid, p_at timestamptz, p_booking uuid, p_reason text) returns public.survey_bookings
language plpgsql security definer set search_path = public as $$
declare b public.survey_bookings%rowtype;
begin
  select * into b from public.survey_bookings where id = p_booking for update;
  if not found then raise exception 'not_found'; end if;
  perform private.lead_for_work(p_by, b.lead_id);
  perform private.need(b.status in ('pencilled', 'confirmed'), 'visit_not_open');
  perform private.need(private.can(p_by, 'leads.assign') or b.executive_id = p_by, 'not_allowed');
  perform private.need(length(btrim(coalesce(p_reason, ''))) > 0, 'reason_required');
  update public.survey_bookings set status = 'cancelled', outcome_note = btrim(p_reason), updated_at = p_at
   where id = b.id returning * into b;
  perform private.visit_tasks(p_by, p_at, b.id);
  perform private.log_event(p_by, p_at, 'survey', 'Visit called off by ' || private.staff_name(p_by), p_lead => b.lead_id,
            p_note => p_reason, p_ref_table => 'survey_bookings', p_ref_id => b.id);
  return b;
end $$;

-- At the visit: Met (the survey starts) or Couldn't meet, with the reason in his words and a next step.
-- The lead stays with him; the place is saved on his trail.
create or replace function private.visit_log(p_by uuid, p_at timestamptz, p_booking uuid, p_result text, p_note text default null,
  p_tags text[] default '{}', p_next_at timestamptz default null, p_lat double precision default null,
  p_lng double precision default null) returns public.survey_bookings
language plpgsql security definer set search_path = public as $$
declare
  b public.survey_bookings%rowtype;
  v public.leads%rowtype;
begin
  select * into b from public.survey_bookings where id = p_booking for update;
  if not found then raise exception 'not_found'; end if;
  v := private.lead_for_work(p_by, b.lead_id);
  perform private.need(b.status in ('pencilled', 'confirmed'), 'visit_not_open');
  perform private.need(b.executive_id = p_by or private.can(p_by, 'leads.all'), 'not_allowed');
  perform private.need(p_result in ('met', 'couldnt_meet'), 'invalid_value');
  if p_result = 'couldnt_meet' then
    perform private.need(length(btrim(coalesce(p_note, ''))) > 0, 'reason_required');
  end if;
  update public.survey_bookings set status = p_result, reached_at = p_at, reached_lat = p_lat, reached_lng = p_lng,
         outcome_note = nullif(btrim(p_note), ''), updated_at = p_at
   where id = b.id returning * into b;
  update public.tasks set status = case when kind = 'visit' then 'done' else 'cancelled' end,
         outcome = private.word(p_result), done_by = p_by, done_at = p_at
   where ref_id = b.id and status = 'open';
  if p_lat is not null and p_lng is not null then
    insert into public.location_points (staff_id, at, lat, lng, kind)
    values (p_by, p_at, p_lat, p_lng, case when p_result = 'met' then 'visit' else 'not_at_home' end);
  end if;
  perform private.log_event(p_by, p_at, 'visit', 'Visit by ' || private.staff_name(p_by) || ': ' || private.word(p_result),
            p_lead => b.lead_id, p_note => p_note, p_result => p_result, p_tags => p_tags, p_next_at => p_next_at,
            p_ref_table => 'survey_bookings', p_ref_id => b.id);
  if p_next_at is not null then
    perform private.task_new(p_by, p_at, 'follow_up', 'Call ' || v.name, p_next_at, private.next_step_owner(p_by, b.lead_id),
              p_lead => b.lead_id, p_reason => coalesce(nullif(btrim(p_note), ''), private.word(p_result)));
  end if;
  if p_result = 'couldnt_meet' then
    perform private.need(exists (select 1 from public.tasks where lead_id = b.lead_id and status = 'open')
                         or (select status from public.leads where id = b.lead_id) <> 'open', 'next_step_required');
  end if;
  perform private.lead_refresh(b.lead_id);
  return b;
end $$;

-- The quotation task of a lead: one open at a time, for a person or the office queue (no owner), due the
-- same day by 7 pm (Settings), or the next day's 7 pm when made after it.
create or replace function private.quote_due(p_at timestamptz) returns timestamptz
language sql stable as $$
  select case when x > p_at then x else x + interval '1 day' end
    from (select private.local_at(private.local_day(p_at), coalesce((private.crm()->>'quote_due_time')::time, '19:00')) as x) d
$$;

create or replace function private.quote_task(p_by uuid, p_at timestamptz, p_lead uuid, p_owner uuid,
  p_due timestamptz default null) returns uuid
language plpgsql security definer set search_path = public as $$
declare v_id uuid := (select id from public.tasks where lead_id = p_lead and kind = 'quote' and status = 'open' limit 1);
begin
  if v_id is not null then
    update public.tasks set owner_id = coalesce(p_owner, owner_id), due_at = coalesce(p_due, due_at) where id = v_id;
    return v_id;
  end if;
  return private.task_new(p_by, p_at, 'quote', 'Make the quote: ' || (select name from public.leads where id = p_lead),
           coalesce(p_due, private.quote_due(p_at)), p_owner, p_lead => p_lead,
           p_reason => case when p_owner is null then 'Office queue' else 'Asked by ' || private.staff_name(p_by) end);
end $$;

-- "How did it go?": the survey with its measurements and result. The lead moves to Survey done, takes the
-- connection details found on site, and gets its quotation task (me, the office queue, or no quote).
-- Every visit ends with a next step.
create or replace function private.survey_record(p_by uuid, p_at timestamptz, p_booking uuid, p_data jsonb,
  p_quote_by text default 'me', p_next_at timestamptz default null) returns public.surveys
language plpgsql security definer set search_path = public as $$
declare
  b public.survey_bookings%rowtype;
  v public.leads%rowtype;
  s public.surveys%rowtype;
begin
  select * into b from public.survey_bookings where id = p_booking for update;
  if not found then raise exception 'not_found'; end if;
  v := private.lead_for_work(p_by, b.lead_id);
  perform private.need(b.executive_id = p_by or private.can(p_by, 'leads.all'), 'not_allowed');
  perform private.need(b.status in ('pencilled', 'confirmed', 'met'), 'visit_not_open');
  perform private.need(p_data->>'result' in ('feasible', 'feasible_with_fixes', 'not_feasible'), 'result_required');
  perform private.need(p_quote_by in ('me', 'office', 'none'), 'invalid_value');
  insert into public.surveys (lead_id, booking_id, done_by, done_at, plot_sqft, roof_length_ft, roof_width_ft, shadow_free_sqft,
    floors, building_height_ft, parapet_height_ft, roof_objects, sketch_path, bill_photo_path, consumer_no, name_on_bill,
    sanctioned_kw, phase, category, inverter_spot, cable_route_m, earthing_spot, meter_distance_m, main_board, stairs,
    lifting_path, eligibility, photos, recommended_kw, panel_count, structure, result, keen, said, notes, roof_design_wanted)
  select b.lead_id, b.id, p_by, p_at, r.plot_sqft, r.roof_length_ft, r.roof_width_ft, r.shadow_free_sqft, r.floors,
    r.building_height_ft, r.parapet_height_ft, coalesce(r.roof_objects, '[]'), r.sketch_path, r.bill_photo_path, r.consumer_no,
    r.name_on_bill, r.sanctioned_kw, r.phase, r.category, r.inverter_spot, r.cable_route_m, r.earthing_spot, r.meter_distance_m,
    r.main_board, r.stairs, r.lifting_path, coalesce(r.eligibility, '{}'), coalesce(r.photos, '{}'), r.recommended_kw,
    r.panel_count, r.structure, r.result, r.keen, coalesce(r.said, '{}'), r.notes, r.roof_design_wanted
  from jsonb_populate_record(null::public.surveys, p_data) r
  returning * into s;
  update public.survey_bookings set status = 'done', reached_at = coalesce(reached_at, p_at), updated_at = p_at where id = b.id;
  update public.tasks set status = case when kind = 'visit' then 'done' else 'cancelled' end, outcome = 'Survey done',
         done_by = p_by, done_at = p_at
   where ref_id = b.id and status = 'open';
  update public.leads set temperature = coalesce(s.keen, temperature), consumer_no = coalesce(s.consumer_no, consumer_no),
         name_on_bill = coalesce(s.name_on_bill, name_on_bill), sanctioned_kw = coalesce(s.sanctioned_kw, sanctioned_kw),
         phase = coalesce(s.phase, phase), connection_type = coalesce(s.category, connection_type),
         shadow_free_sqft = coalesce(round(s.shadow_free_sqft)::int, shadow_free_sqft), floors = coalesce(s.floors, floors),
         suggested_kw = coalesce(s.recommended_kw, suggested_kw), updated_at = p_at
   where id = b.lead_id;
  perform private.lead_to_stage(p_by, p_at, b.lead_id, 'survey_done');
  perform private.log_event(p_by, p_at, 'survey', 'Survey done by ' || private.staff_name(p_by) || ': ' || private.word(s.result)
            || coalesce(', ' || trim_scale(s.recommended_kw) || ' kW', '') || coalesce(', ' || private.word(s.keen), ''),
            p_lead => b.lead_id, p_note => s.notes, p_tags => s.said, p_next_at => p_next_at, p_ref_table => 'surveys', p_ref_id => s.id);
  if p_quote_by <> 'none' then
    perform private.quote_task(p_by, p_at, b.lead_id, case when p_quote_by = 'me' then p_by end);
  end if;
  if p_next_at is not null then
    perform private.task_new(p_by, p_at, 'follow_up', 'Call ' || v.name, p_next_at, private.next_step_owner(p_by, b.lead_id),
              p_lead => b.lead_id, p_reason => 'After the survey');
  end if;
  perform private.need(exists (select 1 from public.tasks where lead_id = b.lead_id and status = 'open'), 'next_step_required');
  perform private.lead_refresh(b.lead_id);
  return s;
end $$;

-- ============================================================ technical site check by the installation team
-- The executive asks (Saurav by default: the first installation lead), with a date and time and what to
-- check. Either side can move the time; the other person is told. The lead stays with the executive.
create or replace function private.site_check_ask(p_by uuid, p_at timestamptz, p_lead uuid, p_check_at timestamptz,
  p_what text[], p_note text default null, p_photos text[] default '{}', p_installer uuid default null,
  p_booking uuid default null) returns public.site_checks
language plpgsql security definer set search_path = public as $$
declare
  v      public.leads%rowtype := private.lead_for_work(p_by, p_lead);
  v_inst uuid := coalesce(p_installer, private.first_with_role('installation_lead'));
  c      public.site_checks%rowtype;
begin
  perform private.need(private.can(v_inst, 'site_checks.do'), 'not_installer');
  perform private.need(p_check_at > p_at, 'date_in_past');
  perform private.need(cardinality(coalesce(p_what, '{}')) > 0 or length(btrim(coalesce(p_note, ''))) > 0, 'what_required');
  insert into public.site_checks (lead_id, booking_id, asked_by, asked_at, installer_id, check_at, what, note, photos)
  values (p_lead, p_booking, p_by, p_at, v_inst, p_check_at, coalesce(p_what, '{}'), nullif(btrim(p_note), ''), coalesce(p_photos, '{}'))
  returning * into c;
  perform private.task_new(p_by, p_at, 'site_check', 'Technical check: ' || v.name || coalesce(', ' || v.area, ''), p_check_at, v_inst,
            p_lead => p_lead, p_reason => coalesce(nullif(btrim(p_note), ''), replace(array_to_string(c.what, ', '), '_', ' ')),
            p_ref_table => 'site_checks', p_ref_id => c.id);
  perform private.log_event(p_by, p_at, 'site_check', 'Technical check asked of ' || private.staff_name(v_inst) || ' for '
            || to_char(p_check_at at time zone private.att_tz(private.att_settings()), 'Dy FMDD Mon, FMHH12:MI am')
            || ' by ' || private.staff_name(p_by), p_lead => p_lead, p_note => p_note, p_ref_table => 'site_checks', p_ref_id => c.id);
  return c;
end $$;

-- The installer proposes another time with a reason; the executive (or whoever assigns) can move it too.
create or replace function private.site_check_move(p_by uuid, p_at timestamptz, p_check uuid, p_check_at timestamptz,
  p_reason text default null) returns public.site_checks
language plpgsql security definer set search_path = public as $$
declare
  c     public.site_checks%rowtype;
  v_old timestamptz;
begin
  select * into c from public.site_checks where id = p_check for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(c.status = 'asked', 'check_not_open');
  perform private.need(p_by in (c.installer_id, c.asked_by) or private.lead_access(p_by, c.lead_id) = 'full', 'not_allowed');
  perform private.need(p_by <> c.installer_id or length(btrim(coalesce(p_reason, ''))) > 0, 'reason_required');
  perform private.need(p_check_at > p_at, 'date_in_past');
  v_old := c.check_at;
  update public.site_checks set check_at = p_check_at where id = c.id returning * into c;
  update public.tasks set due_at = p_check_at where ref_id = c.id and status = 'open';
  perform private.log_event(p_by, p_at, 'site_check', 'Technical check moved to '
            || to_char(p_check_at at time zone private.att_tz(private.att_settings()), 'Dy FMDD Mon, FMHH12:MI am')
            || ' by ' || private.staff_name(p_by), p_lead => c.lead_id, p_note => p_reason, p_ref_table => 'site_checks',
            p_ref_id => c.id, p_detail => jsonb_build_object('from', v_old, 'to', p_check_at));
  perform private.notify(p_by, case when p_by = c.installer_id then c.asked_by else c.installer_id end, 'site_check_moved',
            'Technical check moved: ' || (select name from public.leads where id = c.lead_id),
            to_char(p_check_at at time zone private.att_tz(private.att_settings()), 'Dy FMDD Mon, FMHH12:MI am')
            || coalesce('. ' || nullif(btrim(p_reason), ''), ''), 'site_checks', c.id);
  return c;
end $$;

-- The installer's result: Feasible; Feasible with changes (what has to change); Not feasible (the reason);
-- or Couldn't check, which takes a new date and stays open. The executive gets a push.
create or replace function private.site_check_record(p_by uuid, p_at timestamptz, p_check uuid, p_result text,
  p_changes text default null, p_note text default null, p_photos text[] default '{}', p_new_at timestamptz default null,
  p_lat double precision default null, p_lng double precision default null) returns public.site_checks
language plpgsql security definer set search_path = public as $$
declare
  c      public.site_checks%rowtype;
  v_name text;
begin
  select * into c from public.site_checks where id = p_check for update;
  if not found then raise exception 'not_found'; end if;
  v_name := (select name from public.leads where id = c.lead_id);
  perform private.need(c.status = 'asked', 'check_not_open');
  perform private.need(c.installer_id = p_by or private.can(p_by, 'leads.all'), 'not_allowed');
  perform private.need(p_result in ('feasible', 'feasible_with_changes', 'not_feasible', 'couldnt_check'), 'invalid_value');
  perform private.need(p_result <> 'feasible_with_changes' or length(btrim(coalesce(p_changes, ''))) > 0, 'changes_required');
  perform private.need(p_result not in ('not_feasible', 'couldnt_check') or length(btrim(coalesce(p_note, ''))) > 0, 'reason_required');
  if p_lat is not null and p_lng is not null then
    insert into public.location_points (staff_id, at, lat, lng, kind) values (p_by, p_at, p_lat, p_lng, 'visit');
  end if;
  if p_result = 'couldnt_check' then
    perform private.need(p_new_at > p_at, 'date_required');
    update public.site_checks set check_at = p_new_at, reached_at = p_at, reached_lat = p_lat, reached_lng = p_lng
     where id = c.id returning * into c;
    update public.tasks set due_at = p_new_at where ref_id = c.id and status = 'open';
  else
    update public.site_checks set status = 'done', result = p_result, changes = nullif(btrim(p_changes), ''),
           result_note = nullif(btrim(p_note), ''), result_photos = coalesce(p_photos, '{}'), reached_at = p_at,
           reached_lat = p_lat, reached_lng = p_lng, done_at = p_at
     where id = c.id returning * into c;
    update public.tasks set status = 'done', outcome = private.word(p_result), done_by = p_by, done_at = p_at
     where ref_id = c.id and status = 'open';
  end if;
  perform private.log_event(p_by, p_at, 'site_check', 'Technical check by ' || private.staff_name(p_by) || ': ' || private.word(p_result),
            p_lead => c.lead_id, p_note => coalesce(nullif(btrim(p_changes), ''), p_note), p_result => p_result,
            p_next_at => p_new_at, p_ref_table => 'site_checks', p_ref_id => c.id);
  perform private.notify(p_by, c.asked_by, 'site_check_result', 'Technical check: ' || v_name,
            private.word(p_result) || coalesce(': ' || nullif(btrim(coalesce(p_changes, p_note)), ''), ''), 'site_checks', c.id);
  return c;
end $$;

-- ============================================================ the requirement form
create or replace function private.requirement_name(r public.requirement_lines) returns text
language sql immutable as $$
  select coalesce(trim_scale(r.system_kw)::text || ' kW ', '')
      || case r.system_type when 'on_grid' then 'on-grid' when 'hybrid' then 'hybrid' when 'off_grid' then 'off-grid' else 'system' end
      || case when r.pay_way = 'bank_loan' then ', with the bank loan'
              when r.battery_kwh is not null then ', ' || trim_scale(r.battery_kwh) || ' kWh battery'
              when r.structure_mounting = 'elevated' then ', elevated structure' else '' end
$$;

-- Save a line (new when p_line is null). The old version is kept with what changed; a quote made from an
-- older version is marked Requirement changed. A new line starts from the lead's own answers. Battery fields
-- only count on hybrid and off-grid lines. Nothing goes to the customer from here.
create or replace function private.requirement_save(p_by uuid, p_at timestamptz, p_lead uuid, p_line uuid default null,
  p_data jsonb default '{}', p_how text default 'office') returns public.requirement_lines
language plpgsql security definer set search_path = public as $$
declare
  v_keys text[] := array['active', 'discom', 'roof_type', 'sanctioned_kw', 'phase', 'monthly_units', 'monthly_bill',
    'load_enhancement', 'load_enhancement_kw', 'system_type', 'system_kw', 'subsidy', 'panel_brand', 'panel_watt', 'panel_cell',
    'panel_module', 'panel_dcr', 'panel_count', 'panel_in_list', 'panel_note', 'inverter_brand', 'inverter_model', 'inverter_kw',
    'inverter_type', 'inverter_in_list', 'inverter_note', 'structure_material', 'structure_mounting', 'structure_height',
    'structure_legs', 'structure_leg_heights_ft', 'structure_note', 'battery_brand', 'battery_model', 'battery_type',
    'battery_kwh', 'battery_in_list', 'battery_note', 'pay_way', 'loan_bank', 'token_mode', 'roof_design_wanted', 'decides_by',
    'notes', 'site_check_id'];
  v       public.leads%rowtype := private.lead_for_work(p_by, p_lead);
  r       public.requirement_lines%rowtype;
  v_in    jsonb;
  v_old   jsonb;
  v_diff  jsonb;
  v_new   boolean := p_line is null;
begin
  perform private.need(p_how in ('call', 'visit', 'whatsapp', 'office'), 'invalid_value');
  select coalesce(jsonb_object_agg(key, value), '{}') into v_in from jsonb_each(coalesce(p_data, '{}')) where key = any (v_keys);
  if v_new then
    insert into public.requirement_lines (lead_id, name, basis, made_by, made_how, made_at, updated_by, updated_at, discom,
                                          roof_type, sanctioned_kw, phase, monthly_units, monthly_bill, pay_way, loan_bank, decides_by)
    values (p_lead, 'New line', 'before_survey', p_by, p_how, p_at, p_by, p_at, v.discom, v.roof_type, v.sanctioned_kw, v.phase,
            v.monthly_units, v.monthly_bill, case when v.pay_way in ('own_funds', 'bank_loan') then v.pay_way end, v.loan_bank,
            v.decides_by)
    returning * into r;
  else
    select * into r from public.requirement_lines where id = p_line and lead_id = p_lead for update;
    if not found then raise exception 'not_found'; end if;
    v_old := to_jsonb(r);
  end if;
  if coalesce(v_in->>'system_type', r.system_type) = 'on_grid' then
    v_in := v_in || '{"battery_brand": null, "battery_model": null, "battery_type": null, "battery_kwh": null,
                      "battery_in_list": null, "battery_note": null}';
  end if;
  execute format('update public.requirement_lines l set (%s) = (select %s from jsonb_populate_record(l, $1) x) where l.id = $2',
                 array_to_string(v_keys, ', '), (select string_agg('x.' || k, ', ') from unnest(v_keys) k))
    using v_in, r.id;
  select * into r from public.requirement_lines where id = r.id;
  select coalesce(jsonb_object_agg(key, jsonb_build_array(o.value, n.value)), '{}') into v_diff
    from jsonb_each(v_old) o join jsonb_each(to_jsonb(r)) n using (key)
   where o.value is distinct from n.value and key = any (v_keys);
  if not v_new and v_diff = '{}' and nullif(btrim(p_data->>'name'), '') is null then return r; end if;
  update public.requirement_lines set
    version = case when v_new then 1 else version + 1 end,
    name = case when nullif(btrim(p_data->>'name'), '') is not null then btrim(p_data->>'name')
                when name_custom then name else private.requirement_name(r) end,
    name_custom = name_custom or nullif(btrim(p_data->>'name'), '') is not null,
    basis = case when exists (select 1 from public.surveys where lead_id = p_lead) then 'measured' else basis end,
    updated_by = p_by, updated_at = p_at
  where id = r.id returning * into r;
  insert into public.requirement_versions (line_id, lead_id, version, data, changes, made_by, made_at, made_how)
  values (r.id, p_lead, r.version, to_jsonb(r), v_diff, p_by, p_at, p_how);
  update public.quotes set requirement_changed = true
   where line_id = r.id and line_version < r.version and status in ('not_sent', 'sent');
  perform private.log_event(p_by, p_at, 'requirement', case when v_new then 'Requirement added by ' else 'Requirement updated by ' end
            || private.staff_name(p_by) || ': ' || r.name, p_lead => p_lead, p_ref_table => 'requirement_lines', p_ref_id => r.id,
            p_detail => jsonb_build_object('version', r.version, 'changes', v_diff, 'how', p_how));
  return r;
end $$;

-- ============================================================ quotes
create or replace function private.inr(p numeric) returns text
language sql immutable as $$
  select case when p is null then null else '₹' || (select case when length(t) <= 3 then t
           else regexp_replace(left(t, length(t) - 3), '(\d)(?=(\d{2})+$)', '\1,', 'g') || ',' || right(t, 3) end
      from (select round(abs(p))::bigint::text as t) x) end
$$;

-- The largest discount any of the person's roles may give (Settings, crm.discount_limits); 0 when not set.
create or replace function private.discount_limit(p_staff uuid) returns numeric
language sql stable security definer set search_path = public as $$
  select coalesce(max((private.crm()->'discount_limits'->>r.key)::numeric), 0)
    from public.staff_roles sr join public.roles r on r.id = sr.role_id where sr.staff_id = p_staff
$$;

-- What a sent quote does: the lead moves to Quote sent, the quotation task closes once every active line
-- has a sent quote from its latest version, and the day 1 follow-up is set for the owner unless a call is
-- already waiting (Module 1: follow-ups on day 1, 3, 7 and 15).
create or replace function private.quote_went(p_by uuid, p_at timestamptz, p_quote uuid) returns void
language plpgsql security definer set search_path = public as $$
declare
  q public.quotes%rowtype;
  v public.leads%rowtype;
begin
  select * into q from public.quotes where id = p_quote;
  perform private.lead_reopen(p_by, p_at, q.lead_id, 'a quote went');
  perform private.lead_to_stage(p_by, p_at, q.lead_id, 'quote_sent');
  if not exists (select 1 from public.requirement_lines l where l.lead_id = q.lead_id and l.active
                  and not exists (select 1 from public.quotes x where x.line_id = l.id and x.line_version = l.version
                                   and x.status in ('sent', 'booked'))) then
    update public.tasks set status = 'done', outcome = 'Every quote sent', done_by = p_by, done_at = p_at
     where lead_id = q.lead_id and kind = 'quote' and status = 'open';
  end if;
  select * into v from public.leads where id = q.lead_id;
  if not exists (select 1 from public.tasks where lead_id = q.lead_id and status = 'open'
                  and kind in ('first_call', 'understand_call', 'follow_up', 'call_back')) then
    perform private.task_new(p_by, p_at, 'follow_up', 'Quote follow-up: ' || v.name,
              private.local_at(private.local_day(p_at) + 1, coalesce((private.crm()->>'follow_up_time')::time, '11:00')),
              v.owner_id, p_lead => v.id, p_reason => 'Day 1 after the quote');
  end if;
end $$;

-- A quote as a record: from Quote Maker, or one that went from WhatsApp by hand. Before any survey it is
-- an Estimate. The discount must sit within the role's limit; Shravan (discount.unlimited) has none.
create or replace function private.quote_add(p_by uuid, p_at timestamptz, p_lead uuid, p_line uuid, p_data jsonb) returns public.quotes
language plpgsql security definer set search_path = public as $$
declare
  v          public.leads%rowtype := private.lead_for_work(p_by, p_lead);
  q          public.quotes%rowtype;
  v_status   text := coalesce(p_data->>'status', 'sent');
  v_discount numeric := coalesce((p_data->>'discount')::numeric, 0);
  v_version  int;
begin
  perform private.need(v_status in ('not_sent', 'sent'), 'invalid_value');
  perform private.need(p_line is null or exists (select 1 from public.requirement_lines where id = p_line and lead_id = p_lead), 'not_found');
  perform private.need(v_discount = 0 or private.can(p_by, 'discount.unlimited') or v_discount <= private.discount_limit(p_by),
                       'discount_over_limit');
  select version into v_version from public.requirement_lines where id = p_line;
  insert into public.quotes (lead_id, line_id, line_version, version, quote_no, status, is_estimate, system_kw, kit, price, discount,
                             discount_by, net_cost, sent_at, sent_by, sent_how, link_url, file_path, note, made_by, made_at)
  values (p_lead, p_line, v_version, (select coalesce(max(version), 0) + 1 from public.quotes where lead_id = p_lead),
          nullif(btrim(p_data->>'quote_no'), ''), v_status, not exists (select 1 from public.surveys where lead_id = p_lead),
          (p_data->>'system_kw')::numeric, p_data->>'kit', (p_data->>'price')::numeric, v_discount,
          case when v_discount > 0 then p_by end, (p_data->>'net_cost')::numeric,
          case when v_status = 'sent' then p_at end, case when v_status = 'sent' then p_by end,
          case when v_status = 'sent' then coalesce(p_data->>'sent_how', 'quote_maker') end,
          p_data->>'link_url', p_data->>'file_path', p_data->>'note', p_by, p_at)
  returning * into q;
  perform private.log_event(p_by, p_at, 'quote', 'Quote ' || q.version || case when q.is_estimate then ' (estimate)' else '' end
            || case when v_status = 'sent' then ' sent by ' else ' made by ' end || private.staff_name(p_by)
            || coalesce(': ' || trim_scale(q.system_kw) || ' kW', '') || coalesce(', ' || private.inr(q.price), ''),
            p_lead => p_lead, p_note => q.note, p_ref_table => 'quotes', p_ref_id => q.id);
  if v_status = 'sent' then perform private.quote_went(p_by, p_at, q.id); end if;
  perform private.lead_refresh(p_lead);
  return q;
end $$;

create or replace function private.quote_mark_sent(p_by uuid, p_at timestamptz, p_quote uuid, p_quote_no text default null,
  p_how text default 'by_hand') returns public.quotes
language plpgsql security definer set search_path = public as $$
declare q public.quotes%rowtype;
begin
  select * into q from public.quotes where id = p_quote for update;
  if not found then raise exception 'not_found'; end if;
  perform private.lead_for_work(p_by, q.lead_id);
  perform private.need(q.status = 'not_sent', 'quote_not_open');
  perform private.need(p_how in ('quote_maker', 'whatsapp', 'by_hand'), 'invalid_value');
  update public.quotes set status = 'sent', sent_at = p_at, sent_by = p_by, sent_how = p_how,
         quote_no = coalesce(nullif(btrim(p_quote_no), ''), quote_no)
   where id = q.id returning * into q;
  perform private.log_event(p_by, p_at, 'quote', 'Quote ' || q.version || ' sent by ' || private.staff_name(p_by),
            p_lead => q.lead_id, p_ref_table => 'quotes', p_ref_id => q.id);
  perform private.quote_went(p_by, p_at, q.id);
  return q;
end $$;

-- ============================================================ tasks
-- A task someone makes by hand. Executives make them for themselves; only those who assign (leads.assign
-- on a lead, jobs.all on a job) give one to someone else. A quote task can go to the office queue.
create or replace function private.task_add(p_by uuid, p_at timestamptz, p_kind text, p_title text, p_due_at timestamptz,
  p_lead uuid default null, p_job uuid default null, p_owner uuid default null, p_reason text default null,
  p_queue boolean default false) returns public.tasks
language plpgsql security definer set search_path = public as $$
declare
  v_owner uuid := case when p_queue then null else coalesce(p_owner, p_by) end;
  v_id    uuid;
  t       public.tasks%rowtype;
begin
  perform private.need(p_lead is not null or p_job is not null, 'lead_or_job_required');
  perform private.need(p_kind in ('follow_up', 'call_back', 'understand_call', 'visit', 'quote', 'document', 'fix', 'other'), 'invalid_value');
  perform private.need(length(btrim(coalesce(p_title, ''))) > 0, 'title_required');
  perform private.need(not p_queue or p_kind = 'quote', 'invalid_value');
  if p_lead is not null then perform private.lead_for_work(p_by, p_lead);
  else perform private.need(private.job_access(p_by, p_job), 'not_allowed');
  end if;
  perform private.need(v_owner is not distinct from p_by or p_queue
                       or (p_lead is not null and private.can(p_by, 'leads.assign'))
                       or (p_job is not null and private.can(p_by, 'jobs.all')), 'not_allowed');
  perform private.need(v_owner is null or exists (select 1 from public.staff where id = v_owner and active), 'not_staff');
  if p_kind = 'quote' and p_lead is not null then
    v_id := private.quote_task(p_by, p_at, p_lead, v_owner, p_due_at);
  else
    perform private.need(p_due_at is not null, 'due_required');
    v_id := private.task_new(p_by, p_at, p_kind, btrim(p_title), p_due_at, v_owner, p_lead => p_lead, p_job => p_job, p_reason => p_reason);
  end if;
  select * into t from public.tasks where id = v_id;
  return t;
end $$;

-- Done, with an outcome. Calls close through the outcome sheet (lead_log_call), help requests, visits,
-- site checks, job steps, collections and service tickets through their own actions.
create or replace function private.task_done(p_by uuid, p_at timestamptz, p_task uuid, p_outcome text) returns public.tasks
language plpgsql security definer set search_path = public as $$
declare t public.tasks%rowtype;
begin
  select * into t from public.tasks where id = p_task for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(t.status = 'open', 'task_not_open');
  perform private.need(length(btrim(coalesce(p_outcome, ''))) > 0, 'outcome_required');
  perform private.need(t.owner_id = p_by
                       or exists (select 1 from public.task_helpers h where h.task_id = t.id and h.staff_id = p_by)
                       or (t.lead_id is not null and private.can(p_by, 'leads.all'))
                       or (t.job_id is not null and private.can(p_by, 'jobs.all')), 'not_allowed');
  perform private.need(t.filter_group <> 'calls' and t.kind not in ('assign_visit', 'site_check', 'job_step', 'collection', 'service')
                       and not (t.kind = 'visit' and t.ref_id is not null), 'use_its_action');
  perform private.task_close(p_by, p_at, t.id, 'done', p_outcome);
  perform private.log_event(p_by, p_at, 'task', 'Done by ' || private.staff_name(p_by) || ': ' || t.title, p_lead => t.lead_id,
            p_job => t.job_id, p_note => p_outcome, p_ref_table => 'tasks', p_ref_id => t.id);
  select * into t from public.tasks where id = p_task;
  return t;
end $$;

-- Take a quote task from the office queue.
create or replace function private.task_take(p_by uuid, p_at timestamptz, p_task uuid) returns public.tasks
language plpgsql security definer set search_path = public as $$
declare t public.tasks%rowtype;
begin
  select * into t from public.tasks where id = p_task for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(t.kind = 'quote' and t.owner_id is null and t.status = 'open', 'not_in_queue');
  perform private.lead_for_work(p_by, t.lead_id);
  update public.tasks set owner_id = p_by where id = t.id returning * into t;
  perform private.log_event(p_by, p_at, 'task', 'Quote task taken by ' || private.staff_name(p_by), p_lead => t.lead_id,
            p_ref_table => 'tasks', p_ref_id => t.id);
  return t;
end $$;

-- Add a helper to a task: they see it on My Day and get its push. The owner adds helpers; so do those who
-- assign (leads.assign, or jobs.all on a job).
create or replace function private.task_add_helper(p_by uuid, p_at timestamptz, p_task uuid, p_staff uuid) returns public.tasks
language plpgsql security definer set search_path = public as $$
declare t public.tasks%rowtype;
begin
  select * into t from public.tasks where id = p_task for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(t.status = 'open', 'task_not_open');
  perform private.need(t.owner_id = p_by or (t.lead_id is not null and private.can(p_by, 'leads.assign'))
                       or (t.job_id is not null and private.can(p_by, 'jobs.all')), 'not_allowed');
  perform private.need(exists (select 1 from public.staff where id = p_staff and active), 'not_staff');
  insert into public.task_helpers (task_id, staff_id, added_by, added_at) values (t.id, p_staff, p_by, p_at) on conflict do nothing;
  perform private.notify(p_by, p_staff, 'task_helper', 'Helping on: ' || t.title, 'Asked by ' || private.staff_name(p_by), 'tasks', t.id);
  return t;
end $$;

-- My Day (Module 1): the person's tasks (owner or helper) that are late or due today or tomorrow, and what
-- they finished today. Open help requests first, then late items (oldest first), then today in time order
-- with the stronger lead first at the same time, then tomorrow, then done. A visit still to assign shows
-- under today from the moment it is booked (unassigned visits sit in My Day). A call on a lead whose owner
-- has an open help request is paused: the helper is trying.
create or replace function private.my_day(p_staff uuid, p_at timestamptz)
returns table (task_id uuid, kind text, filter_group text, title text, reason text, due_at timestamptz, status text,
               section text, is_late boolean, paused boolean, is_helper boolean, lead_id uuid, lead_name text, lead_area text,
               dots smallint, pay_way text, job_id uuid, job_no text, customer_name text, ref_table text, ref_id uuid,
               owner_id uuid, outcome text, done_at timestamptz, sort_order int)
language sql stable security definer set search_path = public as $$
  with mine as (
    select t.*, t.owner_id is distinct from p_staff as helper, private.local_day(p_at) as today
      from public.tasks t
     where t.owner_id = p_staff or exists (select 1 from public.task_helpers h where h.task_id = t.id and h.staff_id = p_staff)),
  marked as (
    select m.*, case
             when m.status = 'open' and m.kind = 'help_request' then 'help'
             when m.status = 'open' and m.due_at < p_at then 'late'
             when m.status = 'open' and private.local_day(m.due_at) = m.today then 'today'
             when m.status = 'open' and private.local_day(m.due_at) = m.today + 1 then 'tomorrow'
             when m.status = 'open' and m.kind = 'assign_visit' then 'today'
             when m.status = 'done' and private.local_day(m.done_at) = m.today then 'done' end as sect
      from mine m)
  select m.id, m.kind, m.filter_group, m.title, m.reason, m.due_at, m.status, m.sect, m.status = 'open' and m.due_at < p_at,
         m.status = 'open' and m.filter_group = 'calls' and m.kind <> 'help_request'
           and exists (select 1 from public.help_requests hr where hr.lead_id = m.lead_id and hr.status = 'open'
                        and hr.from_staff = m.owner_id),
         m.helper, m.lead_id, l.name, l.area, l.dots, l.pay_way, m.job_id, j.job_no, c.name, m.ref_table, m.ref_id, m.owner_id,
         m.outcome, m.done_at,
         (row_number() over (order by case m.sect when 'help' then 1 when 'late' then 2 when 'today' then 3 when 'tomorrow' then 4 else 5 end,
                                     case when m.sect = 'done' then m.done_at else m.due_at end, l.dots desc nulls last, m.id))::int
    from marked m
    left join public.leads l on l.id = m.lead_id
    left join public.jobs j on j.id = m.job_id
    left join public.customers c on c.id = j.customer_id
   where m.sect is not null
   order by 25
$$;

-- ============================================================ jobs: created at Won
-- The tasks of the current stage's open steps: Do steps due in their days, Check steps on their next check
-- date (the normal window, at the follow-up time), Ask steps at once.
create or replace function private.stage_tasks(p_by uuid, p_at timestamptz, p_job uuid) returns void
language plpgsql security definer set search_path = public as $$
declare
  j      public.jobs%rowtype;
  s      record;
  v_due  timestamptz;
  v_name text;
begin
  select * into j from public.jobs where id = p_job;
  select c.name into v_name from public.customers c where c.id = j.customer_id;
  for s in select st.id, st.kind, st.title, st.owner_id, r.due_days
             from public.job_steps st join public.job_step_recipe r on r.key = st.recipe_key
            where st.job_id = p_job and st.stage = j.stage and st.status = 'todo' order by st.position loop
    v_due := case s.kind
               when 'check' then private.local_at(private.local_day(p_at) + s.due_days,
                                                  coalesce((private.crm()->>'follow_up_time')::time, '11:00'))
               when 'ask' then p_at
               else p_at + make_interval(days => s.due_days) end;
    if s.kind = 'check' then update public.job_steps set next_check_on = private.local_day(v_due) where id = s.id; end if;
    if s.owner_id is not null then
      perform private.task_new(p_by, p_at, 'job_step', s.title || ': ' || j.job_no || ', ' || v_name, v_due, s.owner_id,
                p_job => p_job, p_reason => private.stage_label('job', j.stage), p_ref_table => 'job_steps', p_ref_id => s.id);
    end if;
  end loop;
end $$;

-- A step done without its own tap, because what it waits for is complete (the documents checklist).
create or replace function private.step_auto_done(p_by uuid, p_at timestamptz, p_job uuid, p_key text, p_note text) returns void
language plpgsql security definer set search_path = public as $$
declare v_id uuid;
begin
  update public.job_steps set status = 'done', note = p_note, done_by = p_by, done_at = p_at
   where job_id = p_job and recipe_key = p_key and status = 'todo' returning id into v_id;
  if v_id is not null then
    update public.tasks set status = 'done', outcome = p_note, done_by = p_by, done_at = p_at where ref_id = v_id and status = 'open';
    perform private.log_event(p_by, p_at, 'step', p_note, p_job => p_job, p_ref_table => 'job_steps', p_ref_id => v_id);
  end if;
end $$;

-- The payment plan agreed at booking (Module 4), worked out from the price. Own funds: the token, then 35%
-- at booking less the token, 50% before dispatch and 15% after installation (Settings), so the 50% and 15%
-- stay as the quote prints them. Bank loan: the token, the customer's balance (price less the bank amount
-- less the token) before dispatch, and the bank's first and last payments, about 70% and 30% of the bank
-- amount, due from installation (Simplest rule: the bank's date is not fixed and installation never waits).
create or replace function private.plan_step(p_job uuid, p_pos int, p_kind text, p_label text, p_payer text, p_amount numeric,
  p_stage text, p_collector uuid) returns void
language sql security definer set search_path = public as $$
  insert into public.payment_steps (job_id, position, kind, label, payer, amount_due, due_stage, is_due, status, collector_id)
  select p_job, p_pos, p_kind, p_label, p_payer, p_amount, p_stage, p_stage = 'booking',
         case when p_stage = 'booking' then 'due' else 'not_due' end, p_collector
   where p_amount > 0
$$;

create or replace function private.payment_plan(p_job uuid, p_price numeric, p_token numeric, p_bank numeric) returns void
language plpgsql security definer set search_path = public as $$
declare
  o       jsonb := private.ops();
  j       public.jobs%rowtype;
  v_exec  uuid;
  v_book  numeric;
  v_disp  numeric;
  v_first numeric;
begin
  select * into j from public.jobs where id = p_job;
  v_exec := (select staff_id from public.job_people where job_id = p_job and role = 'sales_executive' limit 1);
  perform private.plan_step(p_job, 1, 'token', 'Token', 'customer', coalesce(p_token, 0), 'booking', v_exec);
  if j.pay_way = 'own_funds' then
    v_book := round(p_price * coalesce((o->'cash_plan'->>'booking')::numeric, 35) / 100);
    v_disp := round(p_price * coalesce((o->'cash_plan'->>'before_dispatch')::numeric, 50) / 100);
    perform private.plan_step(p_job, 2, 'booking', 'At booking', 'customer', greatest(0, v_book - coalesce(p_token, 0)), 'booking', v_exec);
    perform private.plan_step(p_job, 3, 'before_dispatch', 'Before dispatch', 'customer', v_disp, 'payment', v_exec);
    perform private.plan_step(p_job, 4, 'after_installation', 'After installation', 'customer', p_price - v_book - v_disp, 'solar_on', v_exec);
  else
    v_first := round(p_bank * coalesce((o->>'bank_first_percent')::numeric, 70) / 100);
    perform private.plan_step(p_job, 2, 'balance', 'Balance before dispatch', 'customer', p_price - p_bank - coalesce(p_token, 0), 'payment', v_exec);
    perform private.plan_step(p_job, 3, 'bank_first', 'Bank, first payment', 'bank', v_first, 'installation', null);
    perform private.plan_step(p_job, 4, 'bank_last', 'Bank, last payment', 'bank', p_bank - v_first, 'installation', null);
  end if;
end $$;

-- Each step's money from the collections, in step order and apart for the customer and the bank: less than
-- agreed leaves the balance on the same step; more moves on to the next step by itself. A bounced cheque
-- no longer counts, so its step is due again.
create or replace function private.payments_refresh(p_job uuid) returns void
language sql security definer set search_path = public as $$
  with money as (
    select payer, coalesce(sum(amount) filter (where state <> 'bounced'), 0) as paid,
           coalesce(sum(amount) filter (where state in ('verified', 'cleared')), 0) as ok
      from public.collections where job_id = p_job group by payer),
  steps as (
    select ps.id, ps.amount_due, ps.is_due, ps.collect_at, ps.promised_reason, ps.on_hold, coalesce(m.paid, 0) as paid,
           coalesce(m.ok, 0) as ok,
           coalesce(sum(ps.amount_due) over (partition by ps.payer order by ps.position
                                             rows between unbounded preceding and 1 preceding), 0) as before,
           exists (select 1 from public.collections c where c.step_id = ps.id
                    and c.state in ('with_executive', 'at_office', 'deposited')) as clearing
      from public.payment_steps ps left join money m on m.payer = ps.payer
     where ps.job_id = p_job),
  parts as (
    select s.*, least(s.amount_due, greatest(0, s.paid - s.before)) as part_paid,
           least(s.amount_due, greatest(0, s.ok - s.before)) as part_ok
      from steps s)
  update public.payment_steps ps set amount_paid = p.part_paid, amount_verified = p.part_ok,
         status = case when p.part_ok >= p.amount_due then 'verified'
                       when p.part_paid >= p.amount_due and p.clearing then 'cheque_clearing'
                       when p.part_paid >= p.amount_due then 'collected'
                       when p.on_hold then 'on_hold'
                       when not p.is_due then 'not_due'
                       when p.promised_reason is not null and p.collect_at is not null then 'promised'
                       when p.collect_at is not null then 'collection_set'
                       else 'due' end
    from parts p where ps.id = p.id
$$;

create or replace function private.doc_label(p_kind text) returns text
language sql immutable as $$
  select case p_kind when 'pan' then 'PAN' when 'bill' then 'Electricity bill' when 'passbook' then 'Passbook or cancelled cheque'
    when 'ownership_proof' then 'Ownership proof or NOC' when 'jan_samarth_etoken' then 'Jan Samarth e-token'
    when 'wcr' then 'WCR' when 'dcr_certificate' then 'DCR certificate' when 'co_borrower_kyc' then 'Co-borrower KYC'
    else initcap(replace(p_kind, '_', ' ')) end
$$;

create or replace function private.doc_folder(p_kind text) returns text
language sql immutable as $$
  select case when p_kind in ('loan_papers', 'income_proof', 'co_borrower_kyc', 'jan_samarth_etoken', 'sanction_letter',
                              'loan_agreement', 'wcr', 'satisfaction_letter') then 'bank' else 'documents' end
$$;

-- Won (Module 1): the token with its receipt photo, how they pay, the price and the plan. The job is made
-- with everything from the lead: the customer (matched by phone, else made from the lead), people on the
-- job, the steps from the recipe, the Booking stage's tasks, the documents checklist (Missing), the payment
-- plan with the token as received, the loan track on loan jobs, and a fix task for each eligibility check
-- the survey found not met. A loan job may go ahead without a token; then it starts when marked Booked.
create or replace function private.lead_mark_won(p_by uuid, p_at timestamptz, p_lead uuid, p_price numeric, p_pay_way text,
  p_token numeric default null, p_token_mode text default null, p_receipt_path text default null,
  p_bank_amount numeric default null, p_quote uuid default null, p_segment text default 'residential',
  p_variant text default 'standard') returns public.jobs
language plpgsql security definer set search_path = public as $$
declare
  v       public.leads%rowtype := private.lead_for_work(p_by, p_lead);
  j       public.jobs%rowtype;
  v_cust  uuid;
  v_year  int := extract(year from private.local_day(p_at))::int;
  v_seq   int;
  v_line  public.requirement_lines%rowtype;
  v_q     public.quotes%rowtype;
  v_surv  public.surveys%rowtype;
  v_exec  uuid := coalesce(v.owner_id, p_by);
  v_fix   record;
begin
  perform private.need(p_pay_way in ('own_funds', 'bank_loan'), 'invalid_value');
  perform private.need(p_segment in ('residential', 'commercial') and p_variant in ('standard', 'give_it_up'), 'invalid_value');
  perform private.need(p_price > 0, 'price_required');
  perform private.need(p_pay_way = 'bank_loan' or coalesce(p_token, 0) > 0, 'token_required');
  perform private.need(coalesce(p_token, 0) = 0 or (p_token_mode in ('upi', 'cash') and nullif(btrim(p_receipt_path), '') is not null),
                       'receipt_required');
  perform private.need(p_pay_way = 'own_funds' or (p_bank_amount > 0 and p_bank_amount <= p_price), 'bank_amount_required');
  if p_quote is not null then
    select * into v_q from public.quotes where id = p_quote and lead_id = p_lead;
    if not found then raise exception 'not_found'; end if;
  end if;
  select * into v_line from public.requirement_lines where lead_id = p_lead and active
   order by (id = v_q.line_id) desc nulls last, updated_at desc limit 1;
  select * into v_surv from public.surveys where lead_id = p_lead order by done_at desc limit 1;

  v_cust := coalesce(v.customer_id, (select c.id from public.customers c where c.phones && v.phones order by c.created_at limit 1));
  if v_cust is null then
    insert into public.customers (name, phones, address, area, lat, lng, consumer_no, discom, category, sanctioned_kw, phase, created_by)
    values (v.name, v.phones, v.address, v.area, v.lat, v.lng, v.consumer_no, v.discom, v.connection_type, v.sanctioned_kw, v.phase, p_by)
    returning id into v_cust;
  end if;

  perform pg_advisory_xact_lock(hashtext('arka.job_no'));
  v_seq := (select coalesce(max(job_seq), 0) + 1 from public.jobs where job_year = v_year);
  insert into public.jobs (job_no, job_year, job_seq, lead_id, customer_id, quote_id, segment, variant, pay_way, discom, system_kw,
                           system_type, stage, stage_since, second_contact_name, second_contact_phone, tracking_code,
                           booked_by, booked_at)
  values (format('STG_%s_%s', v_year, lpad(v_seq::text, 3, '0')), v_year, v_seq, p_lead, v_cust, p_quote, p_segment, p_variant,
          p_pay_way, v.discom, coalesce(v_q.system_kw, v_line.system_kw, v_surv.recommended_kw, v.suggested_kw),
          v_line.system_type, 'booking', p_at, v.second_contact_name, v.second_contact_phone,
          replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''), p_by, p_at)
  returning * into j;
  insert into public.job_stage_history (job_id, stage, entered_at, entered_by, note) values (j.id, 'booking', p_at, p_by, 'Won');

  insert into public.job_people (job_id, staff_id, role, added_by, added_at)
  select j.id, x.staff, x.role, p_by, p_at
    from (values (v.telecaller_id, 'telecaller'), (v_exec, 'sales_executive'), (v_surv.done_by, 'surveyor')) as x(staff, role)
   where x.staff is not null
  on conflict do nothing;

  insert into public.job_steps (job_id, recipe_key, stage, position, kind, title, optional, owner_id)
  select j.id, r.key, r.stage, r.position, r.kind, r.title, r.optional,
         coalesce(r.staff_id, case when r.role_key = 'sales_exec' then v_exec else private.first_with_role(r.role_key) end)
    from public.job_step_recipe r
   where not (p_variant = any (r.skip_for) or p_segment = any (r.skip_for))
     and case r.applies_to when 'all' then true when 'own_funds' then p_pay_way = 'own_funds'
                           when 'bank_loan' then p_pay_way = 'bank_loan' when 'dvvnl' then v.discom = 'DVVNL'
                           when 'no_survey' then v_surv.id is null else false end;
  update public.job_steps set status = case when coalesce(p_token, 0) > 0 then 'done' else 'skipped' end,
         value = p_token::text, proof_path = p_receipt_path, done_by = p_by, done_at = p_at,
         note = case when coalesce(p_token, 0) > 0 then 'Token received' else 'Loan job booked without a token' end
   where job_id = j.id and recipe_key = 'token';
  perform private.stage_tasks(p_by, p_at, j.id);

  insert into public.documents (job_id, kind, label, folder, required)
  select j.id, k, private.doc_label(k), private.doc_folder(k), k <> 'bank_stamp_page'
    from unnest(array['aadhaar_front', 'aadhaar_back', 'pan', 'bill', 'passbook', 'bank_stamp_page', 'photo', 'ownership_proof']
                || case when p_pay_way = 'bank_loan' then array['loan_papers'] else '{}'::text[] end) k;

  perform private.payment_plan(j.id, p_price, p_token, p_bank_amount);
  if coalesce(p_token, 0) > 0 then
    insert into public.collections (job_id, step_id, payer, amount, mode, receipt_path, state, state_at, collected_by, collected_at, note)
    select j.id, ps.id, 'customer', p_token, p_token_mode, p_receipt_path, 'collected', p_at, p_by, p_at, 'Token'
      from public.payment_steps ps where ps.job_id = j.id and ps.kind = 'token';
  end if;
  perform private.payments_refresh(j.id);

  if p_pay_way = 'bank_loan' then
    insert into public.loans (job_id, bank, pre_check, updated_by, updated_at)
    values (j.id, coalesce(v_line.loan_bank, v.loan_bank),
            jsonb_strip_nulls(jsonb_build_object('aadhaar_mobile_linked', v.aadhaar_mobile_linked, 'running_emis', v.running_emis,
                                                 'age', v.customer_age)), p_by, p_at);
  end if;

  -- Each eligibility check the survey found not met becomes a fix task on booking day (Module 1).
  for v_fix in select e.key, e.title, e.role
                 from (values ('names_match', 'Name correction at the DISCOM or the bank', 'doc_coordinator'),
                              ('own_name', 'Name change to the buyer''s own name', 'doc_coordinator'),
                              ('no_dues', 'Customer clears the dues; proof photo', 'sales_exec'),
                              ('load_ok', 'Load enhancement (customer''s photo and Aadhaar)', 'doc_coordinator'),
                              ('phase_ok', 'Phase change or a different inverter', 'doc_coordinator'),
                              ('domestic', 'Category correction', 'doc_coordinator'),
                              ('no_earlier_subsidy', 'Re-quote without subsidy', 'sales_exec'),
                              ('aadhaar_seeded', 'Customer seeds the bank account with Aadhaar before redeem', 'sales_exec'),
                              ('loan_ready', 'Loan not ready: fix, co-applicant or own funds', 'sales_exec')) as e(key, title, role)
                where v_surv.eligibility->>e.key = 'false' loop
    perform private.task_new(p_by, p_at, 'fix', v_fix.title || ': ' || j.job_no, p_at + interval '1 day',
              case when v_fix.role = 'sales_exec' then v_exec else private.first_with_role(v_fix.role) end,
              p_job => j.id, p_reason => 'Eligibility check at the survey');
  end loop;

  if p_quote is not null then update public.quotes set status = 'booked' where id = p_quote; end if;
  update public.leads set status = 'won', won_at = p_at, customer_id = v_cust, revive_on = null, updated_at = p_at where id = p_lead;
  perform private.tasks_cancel(p_by, p_at, 'Won', p_lead => p_lead,
            p_kinds => array['first_call', 'understand_call', 'follow_up', 'call_back', 'quote', 'help_request']);
  update public.help_requests set status = 'closed', outcome = 'done', closed_by = p_by, closed_at = p_at
   where lead_id = p_lead and status = 'open';
  perform private.lead_to_stage(p_by, p_at, p_lead, 'won');
  perform private.log_event(p_by, p_at, 'won', 'Won by ' || private.staff_name(v_exec) || case when coalesce(p_token, 0) > 0
            then ': token ' || private.inr(p_token) || case p_token_mode when 'upi' then ' by UPI' else ' in cash' end else ': loan job, no token' end
            || ', job ' || j.job_no, p_lead => p_lead, p_ref_table => 'jobs', p_ref_id => j.id);
  perform private.log_event(p_by, p_at, 'stage', 'Job ' || j.job_no || ' created: Booking', p_job => j.id);
  perform private.notify(p_by, v_exec, 'won', 'Won: ' || v.name, 'Job ' || j.job_no, 'jobs', j.id);
  perform private.lead_refresh(p_lead);
  return j;
end $$;

-- ============================================================ job actions
create or replace function private.job_for_work(p_by uuid, p_job uuid) returns public.jobs
language plpgsql security definer set search_path = public as $$
declare j public.jobs%rowtype;
begin
  select * into j from public.jobs where id = p_job for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(private.job_access(p_by, p_job), 'not_allowed');
  perform private.need(j.state <> 'cancelled', 'job_not_active');
  return j;
end $$;

-- A step done by its owner (or a helper on its task, or jobs.all), with what it records. The rules some
-- steps carry (Module 2): the application number at registration; the 16-digit DCR number; the upload
-- locked until the customer approved the agreement; installed capacity within the tolerance in Settings
-- (the capacity lock); final approval by the manager or owner; the meter number with its photo; the
-- signed handover; and money or the loan before the Payment stage moves on.
create or replace function private.job_step_done(p_by uuid, p_at timestamptz, p_step uuid, p_value text default null,
  p_note text default null, p_proof_path text default null) returns public.job_steps
language plpgsql security definer set search_path = public as $$
declare
  s     public.job_steps%rowtype;
  j     public.jobs%rowtype;
  v_val text := nullif(btrim(p_value), '');
  v_tol numeric := coalesce((private.ops()->>'capacity_tolerance_percent')::numeric, 10);
  v_day date := private.local_day(p_at);
begin
  select * into s from public.job_steps where id = p_step for update;
  if not found then raise exception 'not_found'; end if;
  j := private.job_for_work(p_by, s.job_id);
  perform private.need(s.status = 'todo', 'step_not_open');
  perform private.need(s.stage = j.stage, 'step_not_now');
  perform private.need(s.owner_id = p_by or private.can(p_by, 'jobs.all')
                       or exists (select 1 from public.tasks t join public.task_helpers h on h.task_id = t.id
                                   where t.ref_id = s.id and h.staff_id = p_by), 'not_allowed');
  case s.recipe_key
    when 'portal_register' then perform private.need(v_val is not null, 'value_required');
    when 'dcr_number' then perform private.need(v_val ~ '^[0-9]{16}$', 'dcr_number_invalid');
    when 'portal_upload' then
      perform private.need(exists (select 1 from public.job_steps where job_id = j.id and recipe_key = 'agreement_approved'
                                    and status = 'done'), 'locked');
    when 'install' then
      perform private.need(v_val ~ '^[0-9]+(\.[0-9]+)?$', 'value_required');
      perform private.need(j.system_kw is null or abs(v_val::numeric - j.system_kw) <= j.system_kw * v_tol / 100, 'capacity_mismatch');
    when 'install_approve' then perform private.need(private.has_role(p_by, array['owner', 'manager']), 'not_allowed');
    when 'net_meter' then perform private.need(v_val is not null and p_proof_path is not null, 'value_required');
    when 'handover' then perform private.need(p_proof_path is not null, 'proof_required');
    when 'cash_before_dispatch' then
      perform private.need(exists (select 1 from public.payment_steps where job_id = j.id and kind = 'before_dispatch'
                                    and status = 'verified'), 'payment_not_verified');
    when 'loan_sanctioned' then
      perform private.need(exists (select 1 from public.loans where job_id = j.id
                                    and step in ('wcr_bank_visit', 'bank_payments', 'done')), 'loan_not_sanctioned');
    else null;
  end case;
  update public.jobs set
    portal_app_no = case when s.recipe_key = 'portal_register' then v_val else portal_app_no end,
    portal_registered_on = case when s.recipe_key = 'portal_register' then v_day else portal_registered_on end,
    discom_approved_on = case when s.recipe_key = 'discom_feasibility' then v_day else discom_approved_on end,
    dcr_cert_no = case when s.recipe_key = 'dcr_number' then v_val else dcr_cert_no end,
    installed_kw = case when s.recipe_key = 'install' then v_val::numeric else installed_kw end,
    net_meter_no = case when s.recipe_key = 'net_meter' then v_val else net_meter_no end,
    solar_on_at = case when s.recipe_key = 'switch_on' then p_at else solar_on_at end,
    handover_at = case when s.recipe_key = 'handover' then p_at else handover_at end,
    central_subsidy_on = case when s.recipe_key = 'central_subsidy' then v_day else central_subsidy_on end,
    state_subsidy_on = case when s.recipe_key = 'state_subsidy' then v_day else state_subsidy_on end
  where id = j.id;
  update public.job_steps set status = 'done', value = v_val, note = nullif(btrim(p_note), ''), proof_path = p_proof_path,
         done_by = p_by, done_at = p_at where id = s.id returning * into s;
  update public.tasks set status = 'done', outcome = coalesce(v_val, nullif(btrim(p_note), ''), 'Done'), done_by = p_by, done_at = p_at
   where ref_id = s.id and status = 'open';
  -- people on the job: who did what
  insert into public.job_people (job_id, staff_id, role, added_by, added_at)
  select j.id, p_by, x.role, p_by, p_at
    from (values ('scan_documents', 'documents'), ('install', 'installation_lead'), ('install_check', 'checker'),
                 ('install_approve', 'approver'), ('dvvnl_file', 'discom'), ('estimate_paid', 'discom'), ('net_meter', 'discom'),
                 ('closure', 'closer')) as x(key, role)
   where x.key = s.recipe_key
  on conflict do nothing;
  perform private.log_event(p_by, p_at, 'step', s.title || ': done by ' || private.staff_name(p_by), p_job => j.id,
            p_note => p_note, p_ref_table => 'job_steps', p_ref_id => s.id, p_detail => jsonb_build_object('value', v_val));
  return s;
end $$;

-- Skipped by the office (jobs.all) with the reason: not needed on this job, or done before the app.
create or replace function private.job_step_skip(p_by uuid, p_at timestamptz, p_step uuid, p_reason text) returns public.job_steps
language plpgsql security definer set search_path = public as $$
declare s public.job_steps%rowtype;
begin
  select * into s from public.job_steps where id = p_step for update;
  if not found then raise exception 'not_found'; end if;
  perform private.job_for_work(p_by, s.job_id);
  perform private.need(s.status = 'todo', 'step_not_open');
  perform private.need(length(btrim(coalesce(p_reason, ''))) > 0, 'reason_required');
  update public.job_steps set status = 'skipped', note = btrim(p_reason), done_by = p_by, done_at = p_at where id = s.id returning * into s;
  perform private.tasks_cancel(p_by, p_at, 'Step skipped', p_ref_id => s.id);
  perform private.log_event(p_by, p_at, 'step', s.title || ': skipped by ' || private.staff_name(p_by), p_job => s.job_id,
            p_note => p_reason, p_ref_table => 'job_steps', p_ref_id => s.id);
  return s;
end $$;

-- The job moves to its next stage once every step of this one is done (optional ones may stay; they are
-- marked not needed). The office (jobs.all) or the owner of a step in this stage moves it. Payments that
-- fall due at the new stage become due, and the new stage's steps become tasks.
create or replace function private.job_next_stage(p_by uuid, p_at timestamptz, p_job uuid, p_note text default null) returns public.jobs
language plpgsql security definer set search_path = public as $$
declare
  j      public.jobs%rowtype := private.job_for_work(p_by, p_job);
  v_next text;
begin
  perform private.need(private.can(p_by, 'jobs.all') or exists (select 1 from public.job_steps where job_id = p_job
                         and stage = j.stage and owner_id = p_by), 'not_allowed');
  select st.stage into v_next from public.job_steps st
   where st.job_id = p_job and private.stage_pos('job', st.stage) > private.stage_pos('job', j.stage)
   order by private.stage_pos('job', st.stage) limit 1;
  perform private.need(v_next is not null, 'last_stage');
  perform private.need(not exists (select 1 from public.job_steps where job_id = p_job and stage = j.stage
                                    and status = 'todo' and not optional), 'steps_open');
  update public.job_steps set status = 'skipped', note = 'Not needed', done_by = p_by, done_at = p_at
   where job_id = p_job and stage = j.stage and status = 'todo';
  update public.tasks set status = 'cancelled', outcome = 'Not needed', done_by = p_by, done_at = p_at
   where job_id = p_job and kind = 'job_step' and status = 'open'
     and ref_id in (select id from public.job_steps where job_id = p_job and stage = j.stage);
  update public.job_stage_history set left_at = p_at where job_id = p_job and left_at is null;
  insert into public.job_stage_history (job_id, stage, entered_at, entered_by, note) values (p_job, v_next, p_at, p_by, nullif(btrim(p_note), ''));
  update public.jobs set stage = v_next, stage_since = p_at where id = p_job returning * into j;
  update public.payment_steps set is_due = true
   where job_id = p_job and not is_due and private.stage_pos('job', due_stage) <= private.stage_pos('job', v_next);
  perform private.payments_refresh(p_job);
  perform private.stage_tasks(p_by, p_at, p_job);
  perform private.log_event(p_by, p_at, 'stage', 'Stage: ' || private.stage_label('job', v_next) || ', moved by '
            || private.staff_name(p_by), p_job => p_job, p_note => p_note, p_detail => jsonb_build_object('to', v_next));
  return j;
end $$;

-- People on the job: the office adds anyone; the installation lead adds installers to his team.
create or replace function private.job_add_person(p_by uuid, p_at timestamptz, p_job uuid, p_staff uuid, p_role text)
returns public.job_people
language plpgsql security definer set search_path = public as $$
declare
  j public.jobs%rowtype := private.job_for_work(p_by, p_job);
  r public.job_people%rowtype;
begin
  perform private.need(private.can(p_by, 'jobs.all')
                       or (p_role = 'installer' and private.has_role(p_by, array['installation_lead'])), 'not_allowed');
  perform private.need(exists (select 1 from public.staff where id = p_staff and active), 'not_staff');
  insert into public.job_people (job_id, staff_id, role, added_by, added_at) values (p_job, p_staff, p_role, p_by, p_at)
  on conflict (job_id, staff_id, role) do update set added_by = excluded.added_by returning * into r;
  perform private.log_event(p_by, p_at, 'person', private.staff_name(p_staff) || ' added as ' || replace(p_role, '_', ' ')
            || ' by ' || private.staff_name(p_by), p_job => p_job);
  perform private.notify(p_by, p_staff, 'job_person', 'You are on job ' || j.job_no, replace(initcap(p_role), '_', ' '), 'jobs', p_job);
  return r;
end $$;

-- Documents (Module 3): Received with its file, then Verified or Rejected (with a reason) by the document
-- coordinator (documents.view; the bank coordinator for the Bank folder). A rejected one goes back to the
-- sales executive as a task. When every required one is in, Scan is done; when every one is verified,
-- Documents verified is done.
create or replace function private.document_mark(p_by uuid, p_at timestamptz, p_job uuid, p_kind text, p_status text,
  p_file_path text default null, p_reason text default null) returns public.documents
language plpgsql security definer set search_path = public as $$
declare
  j        public.jobs%rowtype := private.job_for_work(p_by, p_job);
  v_folder text := private.doc_folder(p_kind);
  d        public.documents%rowtype;
begin
  perform private.need(p_status in ('received', 'verified', 'rejected'), 'invalid_value');
  perform private.need(private.documents_access(p_by, p_job, v_folder), 'not_allowed');
  select * into d from public.documents where job_id = p_job and kind = p_kind for update;
  if p_status = 'received' then
    perform private.need(nullif(btrim(p_file_path), '') is not null, 'file_required');
  else
    perform private.need(private.can(p_by, 'documents.view') or (v_folder = 'bank' and private.can(p_by, 'loans.files')), 'not_allowed');
    perform private.need(d.status in ('received', 'verified', 'rejected'), 'document_missing');
    perform private.need(p_status = 'verified' or length(btrim(coalesce(p_reason, ''))) > 0, 'reason_required');
  end if;
  insert into public.documents (job_id, kind, label, folder, required, status, file_path, reject_reason, received_by, received_at,
                                verified_by, verified_at)
  values (p_job, p_kind, private.doc_label(p_kind), v_folder, false, p_status, nullif(btrim(p_file_path), ''),
          case when p_status = 'rejected' then btrim(p_reason) end,
          case when p_status = 'received' then p_by end, case when p_status = 'received' then p_at end,
          case when p_status <> 'received' then p_by end, case when p_status <> 'received' then p_at end)
  on conflict (job_id, kind) do update set
    status = excluded.status,
    file_path = coalesce(excluded.file_path, documents.file_path),
    reject_reason = excluded.reject_reason,
    received_by = coalesce(excluded.received_by, documents.received_by),
    received_at = coalesce(excluded.received_at, documents.received_at),
    verified_by = case when excluded.status = 'received' then null else excluded.verified_by end,
    verified_at = case when excluded.status = 'received' then null else excluded.verified_at end
  returning * into d;
  perform private.log_event(p_by, p_at, 'document', d.label || ' ' || p_status || ' by ' || private.staff_name(p_by), p_job => p_job,
            p_note => p_reason, p_ref_table => 'documents', p_ref_id => d.id);
  if p_status = 'rejected' then
    perform private.task_new(p_by, p_at, 'document', 'Document rejected: ' || d.label || ', ' || j.job_no, p_at + interval '1 day',
              (select staff_id from public.job_people where job_id = p_job and role = 'sales_executive' limit 1),
              p_job => p_job, p_reason => btrim(p_reason), p_ref_table => 'documents', p_ref_id => d.id);
  else
    perform private.tasks_cancel(p_by, p_at, 'Document ' || p_status, p_ref_id => d.id, p_kinds => array['document']);
  end if;
  if not exists (select 1 from public.documents where job_id = p_job and required and folder = 'documents'
                  and status in ('missing', 'rejected')) then
    perform private.step_auto_done(p_by, p_at, p_job, 'scan_documents', 'Every document scanned');
  end if;
  if not exists (select 1 from public.documents where job_id = p_job and required and folder = 'documents' and status <> 'verified') then
    perform private.step_auto_done(p_by, p_at, p_job, 'verify_documents', 'Every document verified');
  end if;
  return d;
end $$;

-- ============================================================ collections (Module 4)
-- The date, the time and who collects (the executive who won the job, unless Shravan, money.all, changes
-- it). With a reason it is a promise or a slip; the old date stays on the timeline. The collection sits
-- on the collector's My Day at its time.
create or replace function private.payment_schedule(p_by uuid, p_at timestamptz, p_step uuid, p_collect_at timestamptz,
  p_collector uuid default null, p_reason text default null) returns public.payment_steps
language plpgsql security definer set search_path = public as $$
declare
  ps     public.payment_steps%rowtype;
  j      public.jobs%rowtype;
  v_name text;
begin
  select * into ps from public.payment_steps where id = p_step for update;
  if not found then raise exception 'not_found'; end if;
  j := private.job_for_work(p_by, ps.job_id);
  perform private.need(private.can(p_by, 'money.all') or ps.collector_id = p_by
                       or private.on_job_as(p_by, j.id, 'sales_executive'), 'not_allowed');
  perform private.need(p_collector is null or p_collector = ps.collector_id or private.can(p_by, 'money.all'), 'not_allowed');
  perform private.need(ps.amount_paid < ps.amount_due, 'payment_done');
  perform private.need(p_collect_at > p_at, 'date_in_past');
  update public.payment_steps set collect_at = p_collect_at, collector_id = coalesce(p_collector, collector_id),
         promised_reason = nullif(btrim(p_reason), '')
   where id = ps.id returning * into ps;
  perform private.payments_refresh(j.id);
  select name into v_name from public.customers where id = j.customer_id;
  perform private.tasks_cancel(p_by, p_at, 'New date set', p_ref_id => ps.id, p_kinds => array['collection']);
  perform private.task_new(p_by, p_at, 'collection', 'Collect ' || private.inr(ps.amount_due - ps.amount_paid) || ': ' || v_name
            || ', ' || j.job_no, p_collect_at, ps.collector_id, p_job => j.id, p_reason => ps.label, p_ref_table => 'payment_steps',
            p_ref_id => ps.id);
  perform private.log_event(p_by, p_at, 'payment', case when ps.promised_reason is not null then 'Promised for ' else 'Collection set for ' end
            || to_char(p_collect_at at time zone private.att_tz(private.att_settings()), 'Dy FMDD Mon, FMHH12:MI am') || ' with '
            || private.staff_name(ps.collector_id) || ': ' || ps.label, p_job => j.id, p_note => p_reason,
            p_ref_table => 'payment_steps', p_ref_id => ps.id);
  select * into ps from public.payment_steps where id = ps.id;
  return ps;
end $$;

-- Collect: what the customer actually paid. Cash takes the receipt photo (the app numbers it); a cheque its
-- number, bank, date and photo, and it starts with the executive; UPI and bank transfers their reference.
-- Less than agreed keeps the balance on the step (with a new date if given); more moves to the next step.
create or replace function private.payment_collect(p_by uuid, p_at timestamptz, p_step uuid, p_amount numeric, p_mode text,
  p_details jsonb default '{}', p_next_at timestamptz default null) returns public.collections
language plpgsql security definer set search_path = public as $$
declare
  ps public.payment_steps%rowtype;
  j  public.jobs%rowtype;
  c  public.collections%rowtype;
  d  jsonb := coalesce(p_details, '{}');
begin
  select * into ps from public.payment_steps where id = p_step for update;
  if not found then raise exception 'not_found'; end if;
  j := private.job_for_work(p_by, ps.job_id);
  perform private.need(private.can(p_by, 'money.all') or ps.collector_id = p_by
                       or (private.can(p_by, 'money.collect') and private.on_job_as(p_by, j.id, 'sales_executive'))
                       or (ps.payer = 'bank' and private.can(p_by, 'jobs.loans')), 'not_allowed');
  perform private.need(p_amount > 0, 'amount_required');
  perform private.need(p_mode in ('cash', 'cheque', 'upi', 'bank_transfer'), 'invalid_value');
  perform private.need(ps.payer = 'customer' or p_mode = 'bank_transfer', 'invalid_value');
  perform private.need(p_mode <> 'cash' or nullif(btrim(d->>'receipt_path'), '') is not null, 'receipt_required');
  perform private.need(p_mode <> 'cheque' or (nullif(btrim(d->>'cheque_no'), '') is not null and nullif(btrim(d->>'cheque_bank'), '') is not null
                       and d->>'cheque_date' is not null and nullif(btrim(d->>'cheque_photo_path'), '') is not null), 'cheque_details_required');
  perform private.need(p_mode not in ('upi', 'bank_transfer') or nullif(btrim(d->>'reference'), '') is not null, 'reference_required');
  insert into public.collections (job_id, step_id, payer, amount, mode, reference, receipt_path, cheque_no, cheque_bank, cheque_date,
                                  cheque_photo_path, state, held_by, state_at, collected_by, collected_at, lat, lng, note)
  values (j.id, ps.id, ps.payer, p_amount, p_mode, d->>'reference', d->>'receipt_path', d->>'cheque_no', d->>'cheque_bank',
          (d->>'cheque_date')::date, d->>'cheque_photo_path', case when p_mode = 'cheque' then 'with_executive' else 'collected' end,
          case when p_mode = 'cheque' then p_by end, p_at, p_by, p_at, (d->>'lat')::double precision, (d->>'lng')::double precision,
          d->>'note')
  returning * into c;
  update public.tasks set status = 'done', outcome = 'Collected ' || private.inr(p_amount), done_by = p_by, done_at = p_at
   where ref_id = ps.id and kind = 'collection' and status = 'open';
  update public.payment_steps set collect_at = null, promised_reason = null where id = ps.id;
  perform private.payments_refresh(j.id);
  select * into ps from public.payment_steps where id = ps.id;
  if ps.amount_paid < ps.amount_due and p_next_at is not null then
    perform private.payment_schedule(p_by, p_at, ps.id, p_next_at, null, null);
  end if;
  perform private.log_event(p_by, p_at, 'payment', 'Collected ' || private.inr(p_amount) || ' by ' || replace(p_mode, '_', ' ')
            || ' by ' || private.staff_name(p_by) || ' (receipt ' || c.receipt_no || '): ' || ps.label, p_job => j.id,
            p_ref_table => 'collections', p_ref_id => c.id);
  return c;
end $$;

-- Where a cheque is, hand to hand: with the executive, at the office (received by the office: jobs.all or
-- money.all), deposited (bank, date and slip photo), then cleared or bounced, which only Shravan (money.all)
-- marks. A bounce goes back to the collector as a task and the step is due again.
create or replace function private.cheque_move(p_by uuid, p_at timestamptz, p_collection uuid, p_to text,
  p_details jsonb default '{}') returns public.collections
language plpgsql security definer set search_path = public as $$
declare
  c     public.collections%rowtype;
  j     public.jobs%rowtype;
  d     jsonb := coalesce(p_details, '{}');
  v_pos jsonb := '{"with_executive": 1, "at_office": 2, "deposited": 3, "cleared": 4, "bounced": 4}';
begin
  select * into c from public.collections where id = p_collection for update;
  if not found then raise exception 'not_found'; end if;
  select * into j from public.jobs where id = c.job_id;
  perform private.need(private.money_access(p_by, c.job_id), 'not_allowed');
  perform private.need(c.mode = 'cheque' and p_to in ('at_office', 'deposited', 'cleared', 'bounced'), 'invalid_value');
  perform private.need((v_pos->>p_to)::int > (v_pos->>c.state)::int, 'cheque_not_there');
  perform private.need(case when p_to in ('cleared', 'bounced') then private.can(p_by, 'money.all')
                            else private.can(p_by, 'money.all') or private.can(p_by, 'jobs.all') or c.held_by = p_by end, 'not_allowed');
  perform private.need(p_to <> 'deposited' or (nullif(btrim(d->>'deposit_bank'), '') is not null and d->>'deposit_on' is not null
                       and nullif(btrim(d->>'deposit_slip_path'), '') is not null), 'deposit_details_required');
  update public.collections set state = p_to, state_at = p_at,
         held_by = case when p_to = 'at_office' then p_by when p_to = 'deposited' then null else held_by end,
         deposit_bank = coalesce(d->>'deposit_bank', deposit_bank), deposit_on = coalesce((d->>'deposit_on')::date, deposit_on),
         deposit_slip_path = coalesce(d->>'deposit_slip_path', deposit_slip_path),
         verified_by = case when p_to = 'cleared' then p_by else verified_by end,
         verified_at = case when p_to = 'cleared' then p_at else verified_at end
   where id = c.id returning * into c;
  perform private.payments_refresh(c.job_id);
  if p_to = 'bounced' then
    perform private.task_new(p_by, p_at, 'cheque_bounced', 'Cheque bounced: ' || j.job_no || ', ' || private.inr(c.amount), p_at,
              coalesce((select collector_id from public.payment_steps where id = c.step_id), c.collected_by), p_job => c.job_id,
              p_reason => 'A new date, cash or a fresh cheque', p_ref_table => 'collections', p_ref_id => c.id);
  end if;
  perform private.log_event(p_by, p_at, 'payment', 'Cheque ' || c.cheque_no || ' ' || replace(p_to, '_', ' ') || ', by '
            || private.staff_name(p_by), p_job => c.job_id, p_ref_table => 'collections', p_ref_id => c.id);
  return c;
end $$;

-- Cash, UPI and bank transfers are verified by the owner against the bank.
create or replace function private.collection_verify(p_by uuid, p_at timestamptz, p_collection uuid) returns public.collections
language plpgsql security definer set search_path = public as $$
declare c public.collections%rowtype;
begin
  select * into c from public.collections where id = p_collection for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(c.state = 'collected', 'not_to_verify');
  update public.collections set state = 'verified', state_at = p_at, verified_by = p_by, verified_at = p_at
   where id = c.id returning * into c;
  perform private.payments_refresh(c.job_id);
  perform private.log_event(p_by, p_at, 'payment', 'Verified ' || private.inr(c.amount) || ' (receipt ' || c.receipt_no || ') by '
            || private.staff_name(p_by), p_job => c.job_id, p_ref_table => 'collections', p_ref_id => c.id);
  return c;
end $$;

-- ============================================================ the loan track (basics)
-- Save what the loan step needs and, with p_step_done, move the track on. Bank work starts once the PM
-- Surya Ghar registration is done; the sanction needs its amount, the loan account number and the bank's
-- check, and then installation may start (the Payment stage's check).
create or replace function private.loan_save(p_by uuid, p_at timestamptz, p_job uuid, p_data jsonb default '{}',
  p_step_done boolean default false, p_note text default null) returns public.loans
language plpgsql security definer set search_path = public as $$
declare
  v_keys text[] := array['bank', 'branch', 'officer_name', 'officer_phone', 'pre_check', 'e_token', 'sanction_amount',
                         'loan_account_no', 'sanctioned_on', 'bank_checked_on', 'wcr_sent_on', 'bank_visit_asked_on', 'next_check_on'];
  j      public.jobs%rowtype := private.job_for_work(p_by, p_job);
  l      public.loans%rowtype;
  v_in   jsonb;
  v_next text;
begin
  select * into l from public.loans where job_id = p_job for update;
  if not found then raise exception 'not_a_loan_job'; end if;
  perform private.need(private.can(p_by, 'jobs.loans') or private.can(p_by, 'jobs.all')
                       or private.on_job_as(p_by, p_job, 'sales_executive'), 'not_allowed');
  select coalesce(jsonb_object_agg(key, value), '{}') into v_in from jsonb_each(coalesce(p_data, '{}')) where key = any (v_keys);
  execute format('update public.loans l set (%s) = (select %s from jsonb_populate_record(l, $1) x), updated_by = $2, updated_at = $3
                  where l.job_id = $4', array_to_string(v_keys, ', '), (select string_agg('x.' || k, ', ') from unnest(v_keys) k))
    using v_in, p_by, p_at, p_job;
  select * into l from public.loans where job_id = p_job;
  if p_step_done then
    perform private.need(l.step <> 'done', 'loan_done');
    case l.step
      when 'pre_check' then update public.leads set loan_precheck_done = true where id = j.lead_id;
      when 'jan_samarth' then
        perform private.need(exists (select 1 from public.job_steps where job_id = p_job and recipe_key = 'portal_register'
                                      and status = 'done'), 'registration_first');
        perform private.need(l.e_token is not null, 'value_required');
      when 'branch_visit' then perform private.need(l.officer_name is not null, 'value_required');
      when 'sanction' then
        perform private.need(l.sanction_amount > 0 and l.loan_account_no is not null and l.bank_checked_on is not null,
                             'sanction_details_required');
      when 'wcr_bank_visit' then
        perform private.need(l.wcr_sent_on is not null and l.bank_visit_asked_on is not null, 'value_required');
      when 'bank_payments' then
        perform private.need(not exists (select 1 from public.payment_steps where job_id = p_job and payer = 'bank'
                                          and status <> 'verified'), 'bank_payments_open');
    end case;
    select key into v_next from public.stage_names where pipeline = 'loan'
       and position > private.stage_pos('loan', l.step) order by position limit 1;
    update public.loans set step = v_next,
           next_check_on = case when v_next = 'bank_payments' then private.local_day(p_at) + 3 else next_check_on end
     where job_id = p_job returning * into l;
    perform private.log_event(p_by, p_at, 'loan', 'Loan: ' || private.stage_label('loan', v_next) || ', moved by '
              || private.staff_name(p_by), p_job => p_job, p_note => p_note);
  end if;
  return l;
end $$;

-- ============================================================ when a booked customer cancels
-- Anyone on the job flags it with a reason; the job shows Cancel asked and the owner (jobs.cancel) is told.
create or replace function private.job_ask_cancel(p_by uuid, p_at timestamptz, p_job uuid, p_reason text, p_note text default null)
returns public.job_cancellations
language plpgsql security definer set search_path = public as $$
declare
  j  public.jobs%rowtype := private.job_for_work(p_by, p_job);
  c  public.job_cancellations%rowtype;
  v_owner uuid;
begin
  perform private.need(j.state = 'active', 'cancel_already_asked');
  perform private.need(length(btrim(coalesce(p_reason, ''))) > 0, 'reason_required');
  insert into public.job_cancellations (job_id, reason, note, stage_reached, asked_by, asked_at)
  values (p_job, btrim(p_reason), nullif(btrim(p_note), ''), j.stage, p_by, p_at) returning * into c;
  update public.jobs set state = 'cancel_asked' where id = p_job;
  perform private.log_event(p_by, p_at, 'cancel', 'Customer wants to cancel, flagged by ' || private.staff_name(p_by) || ': '
            || btrim(p_reason), p_job => p_job, p_note => p_note, p_ref_table => 'job_cancellations', p_ref_id => c.id);
  for v_owner in select distinct s.id from public.staff s join public.staff_roles sr on sr.staff_id = s.id
                   join public.roles r on r.id = sr.role_id where s.active and 'jobs.cancel' = any (r.rights) loop
    perform private.notify(p_by, v_owner, 'cancel_asked', 'Cancel asked: ' || j.job_no, btrim(p_reason), 'job_cancellations', c.id);
  end loop;
  return c;
end $$;

-- The owner decides: the job goes on, or it is cancelled (never deleted). Cancelled, its open tasks stop;
-- the document coordinator gets a task to close the application where the portal or DISCOM allows; the
-- inventory manager a stock return if anything was dispatched; and a refund still to pay shows as a task
-- and on Money until it is marked paid.
create or replace function private.job_decide_cancel(p_by uuid, p_at timestamptz, p_job uuid, p_cancel boolean,
  p_refund_amount numeric default null, p_refund_how text default null, p_refund_paid_on date default null,
  p_note text default null) returns public.job_cancellations
language plpgsql security definer set search_path = public as $$
declare
  j      public.jobs%rowtype := private.job_for_work(p_by, p_job);
  c      public.job_cancellations%rowtype;
  v_paid numeric := (select coalesce(sum(amount), 0) from public.collections where job_id = p_job and payer = 'customer'
                       and state <> 'bounced');
begin
  select * into c from public.job_cancellations where job_id = p_job and status = 'asked' for update;
  if not found then raise exception 'cancel_not_asked'; end if;
  perform private.need(p_refund_amount is null or (p_refund_amount >= 0 and p_refund_amount <= v_paid), 'refund_over_paid');
  if not p_cancel then
    update public.job_cancellations set status = 'kept', decided_by = p_by, decided_at = p_at, decision_note = nullif(btrim(p_note), '')
     where id = c.id returning * into c;
    update public.jobs set state = 'active' where id = p_job;
    perform private.log_event(p_by, p_at, 'cancel', 'The job goes on: decided by ' || private.staff_name(p_by), p_job => p_job,
              p_note => p_note, p_ref_table => 'job_cancellations', p_ref_id => c.id);
  else
    update public.job_cancellations set status = 'cancelled', decided_by = p_by, decided_at = p_at, decision_note = nullif(btrim(p_note), ''),
           paid_amount = v_paid, refund_amount = p_refund_amount, refund_how = nullif(btrim(p_refund_how), ''),
           refund_paid_on = p_refund_paid_on, kept_amount = v_paid - coalesce(p_refund_amount, 0)
     where id = c.id returning * into c;
    update public.jobs set state = 'cancelled' where id = p_job;
    perform private.tasks_cancel(p_by, p_at, 'Booking cancelled', p_job => p_job);
    if j.portal_app_no is not null or exists (select 1 from public.job_steps where job_id = p_job
                                               and recipe_key in ('agreement_sent', 'portal_register') and status = 'done') then
      perform private.task_new(p_by, p_at, 'cancel_paperwork', 'Cancel or close the application: ' || j.job_no
                || coalesce(' (' || j.portal_app_no || ')', ''), p_at + interval '1 day', private.first_with_role('doc_coordinator'),
                p_job => p_job, p_reason => 'Booking cancelled');
    end if;
    if exists (select 1 from public.job_steps where job_id = p_job and recipe_key = 'dispatch' and status = 'done') then
      perform private.task_new(p_by, p_at, 'stock_return', 'Return the stock against the dispatch list: ' || j.job_no,
                p_at + interval '1 day', private.first_with_role('inventory'), p_job => p_job, p_reason => 'Booking cancelled');
    end if;
    if p_refund_amount > 0 and p_refund_paid_on is null then
      perform private.task_new(p_by, p_at, 'refund', 'Refund ' || private.inr(p_refund_amount) || ': ' || j.job_no,
                p_at + interval '1 day', p_by, p_job => p_job, p_reason => coalesce(nullif(btrim(p_refund_how), ''), 'Refund to pay'),
                p_ref_table => 'job_cancellations', p_ref_id => c.id);
    end if;
    perform private.log_event(p_by, p_at, 'cancel', 'Booking cancelled by ' || private.staff_name(p_by) || ': ' || c.reason,
              p_job => p_job, p_note => p_note, p_ref_table => 'job_cancellations', p_ref_id => c.id);
  end if;
  perform private.notify(p_by, c.asked_by, 'cancel_decided', case when p_cancel then 'Cancelled: ' else 'Goes on: ' end || j.job_no,
            coalesce(p_note, ''), 'job_cancellations', c.id);
  return c;
end $$;

create or replace function private.job_refund_paid(p_by uuid, p_at timestamptz, p_job uuid, p_how text, p_paid_on date)
returns public.job_cancellations
language plpgsql security definer set search_path = public as $$
declare c public.job_cancellations%rowtype;
begin
  select * into c from public.job_cancellations where job_id = p_job and status = 'cancelled' for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(c.refund_amount > 0 and c.refund_paid_on is null, 'no_refund_due');
  perform private.need(p_paid_on is not null and length(btrim(coalesce(p_how, ''))) > 0, 'value_required');
  update public.job_cancellations set refund_how = btrim(p_how), refund_paid_on = p_paid_on where id = c.id returning * into c;
  update public.tasks set status = 'done', outcome = 'Refund paid', done_by = p_by, done_at = p_at
   where ref_id = c.id and kind = 'refund' and status = 'open';
  perform private.log_event(p_by, p_at, 'cancel', 'Refund paid, marked by ' || private.staff_name(p_by), p_job => p_job,
            p_ref_table => 'job_cancellations', p_ref_id => c.id);
  return c;
end $$;

-- ============================================================ service tickets (Module 6)
-- A complaint, AMC visit, portal complaint, inspection defect or first bill check, with its clock from
-- Settings: complaints are answered the same day and visited in 48 hours; portal complaints have 8 days,
-- inspection defects 15. The owner is the inventory manager unless someone is named (Simplest rule: he
-- runs AMC and complaints for now; jobs.all can name anyone).
create or replace function private.ticket_open(p_by uuid, p_at timestamptz, p_job uuid, p_kind text, p_description text,
  p_category text default null, p_source text default 'call', p_owner uuid default null, p_due_at timestamptz default null)
returns public.service_tickets
language plpgsql security definer set search_path = public as $$
declare
  j       public.jobs%rowtype := private.job_for_work(p_by, p_job);
  t       public.service_tickets%rowtype;
  v_owner uuid := coalesce(p_owner, private.first_with_role('inventory'));
  v_days  int := coalesce((private.ops()->'ticket_days'->>p_kind)::int, 2);
  v_reply timestamptz;
begin
  perform private.need(p_kind in ('complaint', 'amc_visit', 'portal_complaint', 'inspection_defect', 'first_bill_check'), 'invalid_value');
  perform private.need(length(btrim(coalesce(p_description, ''))) > 0, 'description_required');
  perform private.need(p_owner is null or p_owner = p_by or private.can(p_by, 'jobs.all'), 'not_allowed');
  perform private.need(v_owner is not null, 'not_staff');
  if p_kind = 'complaint' then
    v_reply := private.local_at(private.local_day(private.office_due(p_at, 0)),
                                coalesce((private.att_settings()->>'office_end')::time, '19:00'));
  end if;
  insert into public.service_tickets (job_id, kind, category, source, description, owner_id, reply_by, due_at, opened_by, opened_at)
  values (p_job, p_kind, p_category, coalesce(p_source, 'call'), btrim(p_description), v_owner, v_reply,
          coalesce(p_due_at, p_at + make_interval(days => v_days)), p_by, p_at)
  returning * into t;
  update public.service_tickets set task_id = private.task_new(p_by, p_at, 'service', private.word(p_kind) || ': ' || j.job_no
           || coalesce(', ' || private.word(p_category), ''), coalesce(v_reply, t.due_at), v_owner, p_job => p_job,
           p_reason => btrim(p_description), p_ref_table => 'service_tickets', p_ref_id => t.id)
   where id = t.id returning * into t;
  perform private.log_event(p_by, p_at, 'ticket', private.word(p_kind) || ' ' || t.ticket_no || ' opened by ' || private.staff_name(p_by),
            p_job => p_job, p_note => p_description, p_ref_table => 'service_tickets', p_ref_id => t.id);
  return t;
end $$;

create or replace function private.ticket_close(p_by uuid, p_at timestamptz, p_ticket uuid, p_resolution text,
  p_customer_confirmed boolean default null, p_rating smallint default null, p_photos text[] default '{}',
  p_inverter_reading text default null) returns public.service_tickets
language plpgsql security definer set search_path = public as $$
declare t public.service_tickets%rowtype;
begin
  select * into t from public.service_tickets where id = p_ticket for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(t.status = 'open', 'ticket_not_open');
  perform private.need(t.owner_id = p_by or private.can(p_by, 'jobs.all'), 'not_allowed');
  perform private.need(length(btrim(coalesce(p_resolution, ''))) > 0, 'resolution_required');
  update public.service_tickets set status = 'closed', closed_by = p_by, closed_at = p_at, resolution = btrim(p_resolution),
         customer_confirmed = p_customer_confirmed, rating = p_rating, photos = coalesce(p_photos, '{}'),
         inverter_reading = p_inverter_reading
   where id = t.id returning * into t;
  perform private.task_close(p_by, p_at, t.task_id, 'done', p_resolution);
  perform private.log_event(p_by, p_at, 'ticket', private.word(t.kind) || ' ' || t.ticket_no || ' closed by ' || private.staff_name(p_by),
            p_job => t.job_id, p_note => p_resolution, p_ref_table => 'service_tickets', p_ref_id => t.id);
  return t;
end $$;

-- Nightly: the dots depend on today's date (decides within 30 days, after 60), so open leads are counted again.
create or replace function private.leads_refresh_all() returns int
language plpgsql security definer set search_path = public as $$
declare v uuid; n int := 0;
begin
  for v in select id from public.leads where status in ('open', 'later') loop
    perform private.lead_refresh(v);
    n := n + 1;
  end loop;
  return n;
end $$;

-- ============================================================ public API (what the apps call)
-- Each passes the signed-in person and the server's clock. Where one right key decides, it is checked here;
-- the rules about the record itself (whose lead, which installer, which step) are checked in private.
create or replace function public.lead_create(p_name text, p_phone text, p_area text default null, p_source text default 'walk_in',
  p_details jsonb default '{}', p_owner uuid default null) returns public.leads
language plpgsql security definer set search_path = public as $$
begin
  if not (public.has_right('leads.all') or public.has_right('leads.assign') or public.has_right('leads.assigned')
          or public.has_right('leads.sales_team')) then raise exception 'not_allowed'; end if;
  return private.lead_create(public.current_staff_id(), now(), p_name, p_phone, p_area, p_source, p_details, p_owner);
end $$;

create or replace function public.lead_update(p_lead uuid, p_details jsonb) returns public.leads
language sql security definer set search_path = public as $$
  select private.lead_update(public.current_staff_id(), now(), p_lead, p_details)
$$;

create or replace function public.lead_qualify(p_lead uuid, p_answers jsonb, p_fit text, p_reason text default null) returns public.leads
language sql security definer set search_path = public as $$
  select private.lead_qualify(public.current_staff_id(), now(), p_lead, p_answers, p_fit, p_reason)
$$;

create or replace function public.lead_assign(p_lead uuid, p_to uuid, p_first_task text default 'understand_call',
  p_note text default null) returns public.leads
language plpgsql security definer set search_path = public as $$
begin
  if not public.has_right('leads.assign') then raise exception 'not_allowed'; end if;
  return private.lead_assign(public.current_staff_id(), now(), p_lead, p_to, p_first_task, p_note);
end $$;

create or replace function public.lead_log_call(p_lead uuid, p_result text, p_note text default null, p_tags text[] default '{}',
  p_next_at timestamptz default null, p_task uuid default null) returns public.timeline
language sql security definer set search_path = public as $$
  select private.lead_log_call(public.current_staff_id(), now(), p_lead, p_result, p_note, p_tags, p_next_at, p_task)
$$;

create or replace function public.lead_add_note(p_lead uuid, p_note text, p_tags text[] default '{}',
  p_next_at timestamptz default null) returns public.timeline
language sql security definer set search_path = public as $$
  select private.lead_add_note(public.current_staff_id(), now(), p_lead, p_note, p_tags, p_next_at)
$$;

create or replace function public.help_ask(p_lead uuid, p_message text, p_asks text[] default '{}', p_to uuid default null)
returns public.help_requests
language sql security definer set search_path = public as $$
  select private.help_ask(public.current_staff_id(), now(), p_lead, p_message, p_asks, p_to)
$$;

create or replace function public.help_close(p_request uuid, p_outcome text, p_note text default null,
  p_next_at timestamptz default null, p_to uuid default null, p_until date default null) returns public.help_requests
language sql security definer set search_path = public as $$
  select private.help_close(public.current_staff_id(), now(), p_request, p_outcome, p_note, p_next_at, p_to, p_until)
$$;

create or replace function public.lead_mark_lost(p_lead uuid, p_reason text, p_note text default null, p_competitor text default null,
  p_competitor_price numeric default null, p_not_a_fit boolean default false) returns public.leads
language sql security definer set search_path = public as $$
  select private.lead_mark_lost(public.current_staff_id(), now(), p_lead, p_reason, p_note, p_competitor, p_competitor_price, p_not_a_fit)
$$;

create or replace function public.lead_mark_later(p_lead uuid, p_until date, p_reason text default null) returns public.leads
language sql security definer set search_path = public as $$
  select private.lead_mark_later(public.current_staff_id(), now(), p_lead, p_until, p_reason)
$$;

create or replace function public.lead_mark_won(p_lead uuid, p_price numeric, p_pay_way text, p_token numeric default null,
  p_token_mode text default null, p_receipt_path text default null, p_bank_amount numeric default null, p_quote uuid default null,
  p_segment text default 'residential', p_variant text default 'standard') returns public.jobs
language plpgsql security definer set search_path = public as $$
begin
  if not (public.has_right('leads.all') or public.has_right('leads.assign') or public.has_right('leads.assigned')
          or public.has_right('leads.sales_team')) then raise exception 'not_allowed'; end if;
  return private.lead_mark_won(public.current_staff_id(), now(), p_lead, p_price, p_pay_way, p_token, p_token_mode, p_receipt_path,
                               p_bank_amount, p_quote, p_segment, p_variant);
end $$;

create or replace function public.survey_book(p_lead uuid, p_day date, p_slot text, p_time time default null,
  p_executive uuid default null, p_confirm boolean default true) returns public.survey_bookings
language sql security definer set search_path = public as $$
  select private.survey_book(public.current_staff_id(), now(), p_lead, p_day, p_slot, p_time, p_executive, p_confirm)
$$;

create or replace function public.survey_move(p_booking uuid, p_day date, p_slot text, p_time time default null,
  p_executive uuid default null, p_reason text default null) returns public.survey_bookings
language sql security definer set search_path = public as $$
  select private.survey_move(public.current_staff_id(), now(), p_booking, p_day, p_slot, p_time, p_executive, p_reason)
$$;

create or replace function public.survey_confirm(p_booking uuid) returns public.survey_bookings
language sql security definer set search_path = public as $$
  select private.survey_confirm(public.current_staff_id(), now(), p_booking)
$$;

create or replace function public.survey_cancel(p_booking uuid, p_reason text) returns public.survey_bookings
language sql security definer set search_path = public as $$
  select private.survey_cancel(public.current_staff_id(), now(), p_booking, p_reason)
$$;

create or replace function public.visit_log(p_booking uuid, p_result text, p_note text default null, p_tags text[] default '{}',
  p_next_at timestamptz default null, p_lat double precision default null, p_lng double precision default null)
returns public.survey_bookings
language sql security definer set search_path = public as $$
  select private.visit_log(public.current_staff_id(), now(), p_booking, p_result, p_note, p_tags, p_next_at, p_lat, p_lng)
$$;

create or replace function public.survey_record(p_booking uuid, p_data jsonb, p_quote_by text default 'me',
  p_next_at timestamptz default null) returns public.surveys
language sql security definer set search_path = public as $$
  select private.survey_record(public.current_staff_id(), now(), p_booking, p_data, p_quote_by, p_next_at)
$$;

create or replace function public.site_check_ask(p_lead uuid, p_check_at timestamptz, p_what text[], p_note text default null,
  p_photos text[] default '{}', p_installer uuid default null, p_booking uuid default null) returns public.site_checks
language sql security definer set search_path = public as $$
  select private.site_check_ask(public.current_staff_id(), now(), p_lead, p_check_at, p_what, p_note, p_photos, p_installer, p_booking)
$$;

create or replace function public.site_check_move(p_check uuid, p_check_at timestamptz, p_reason text default null) returns public.site_checks
language sql security definer set search_path = public as $$
  select private.site_check_move(public.current_staff_id(), now(), p_check, p_check_at, p_reason)
$$;

create or replace function public.site_check_record(p_check uuid, p_result text, p_changes text default null, p_note text default null,
  p_photos text[] default '{}', p_new_at timestamptz default null, p_lat double precision default null,
  p_lng double precision default null) returns public.site_checks
language plpgsql security definer set search_path = public as $$
begin
  if not (public.has_right('site_checks.do') or public.has_right('leads.all')) then raise exception 'not_allowed'; end if;
  return private.site_check_record(public.current_staff_id(), now(), p_check, p_result, p_changes, p_note, p_photos, p_new_at, p_lat, p_lng);
end $$;

create or replace function public.requirement_save(p_lead uuid, p_line uuid default null, p_data jsonb default '{}',
  p_how text default 'office') returns public.requirement_lines
language sql security definer set search_path = public as $$
  select private.requirement_save(public.current_staff_id(), now(), p_lead, p_line, p_data, p_how)
$$;

create or replace function public.quote_add(p_lead uuid, p_data jsonb, p_line uuid default null) returns public.quotes
language plpgsql security definer set search_path = public as $$
begin
  if not (public.has_right('quotes.make') or public.has_right('leads.all')) then raise exception 'not_allowed'; end if;
  return private.quote_add(public.current_staff_id(), now(), p_lead, p_line, p_data);
end $$;

create or replace function public.quote_mark_sent(p_quote uuid, p_quote_no text default null, p_how text default 'by_hand')
returns public.quotes
language plpgsql security definer set search_path = public as $$
begin
  if not (public.has_right('quotes.make') or public.has_right('leads.all')) then raise exception 'not_allowed'; end if;
  return private.quote_mark_sent(public.current_staff_id(), now(), p_quote, p_quote_no, p_how);
end $$;

create or replace function public.task_add(p_kind text, p_title text, p_due_at timestamptz default null, p_lead uuid default null,
  p_job uuid default null, p_owner uuid default null, p_reason text default null, p_queue boolean default false) returns public.tasks
language sql security definer set search_path = public as $$
  select private.task_add(public.current_staff_id(), now(), p_kind, p_title, p_due_at, p_lead, p_job, p_owner, p_reason, p_queue)
$$;

create or replace function public.task_done(p_task uuid, p_outcome text) returns public.tasks
language sql security definer set search_path = public as $$
  select private.task_done(public.current_staff_id(), now(), p_task, p_outcome)
$$;

create or replace function public.task_take(p_task uuid) returns public.tasks
language plpgsql security definer set search_path = public as $$
begin
  if not (public.has_right('quotes.make') or public.has_right('leads.all')) then raise exception 'not_allowed'; end if;
  return private.task_take(public.current_staff_id(), now(), p_task);
end $$;

create or replace function public.task_add_helper(p_task uuid, p_staff uuid) returns public.tasks
language sql security definer set search_path = public as $$
  select private.task_add_helper(public.current_staff_id(), now(), p_task, p_staff)
$$;

-- My Day of the signed-in person, or of someone else for those who follow the sales team.
create or replace function public.my_day(p_staff uuid default null)
returns table (task_id uuid, kind text, filter_group text, title text, reason text, due_at timestamptz, status text,
               section text, is_late boolean, paused boolean, is_helper boolean, lead_id uuid, lead_name text, lead_area text,
               dots smallint, pay_way text, job_id uuid, job_no text, customer_name text, ref_table text, ref_id uuid,
               owner_id uuid, outcome text, done_at timestamptz, sort_order int)
language plpgsql stable security definer set search_path = public as $$
declare v_me uuid := public.current_staff_id();
begin
  if v_me is null then raise exception 'not_staff'; end if;
  if p_staff is not null and p_staff <> v_me and not (public.has_right('team.follow') or public.has_right('leads.all')) then
    raise exception 'not_allowed';
  end if;
  return query select * from private.my_day(coalesce(p_staff, v_me), now());
end $$;

create or replace function public.job_step_done(p_step uuid, p_value text default null, p_note text default null,
  p_proof_path text default null) returns public.job_steps
language sql security definer set search_path = public as $$
  select private.job_step_done(public.current_staff_id(), now(), p_step, p_value, p_note, p_proof_path)
$$;

create or replace function public.job_step_skip(p_step uuid, p_reason text) returns public.job_steps
language plpgsql security definer set search_path = public as $$
begin
  if not public.has_right('jobs.all') then raise exception 'not_allowed'; end if;
  return private.job_step_skip(public.current_staff_id(), now(), p_step, p_reason);
end $$;

create or replace function public.job_next_stage(p_job uuid, p_note text default null) returns public.jobs
language sql security definer set search_path = public as $$
  select private.job_next_stage(public.current_staff_id(), now(), p_job, p_note)
$$;

create or replace function public.job_add_person(p_job uuid, p_staff uuid, p_role text) returns public.job_people
language sql security definer set search_path = public as $$
  select private.job_add_person(public.current_staff_id(), now(), p_job, p_staff, p_role)
$$;

create or replace function public.document_mark(p_job uuid, p_kind text, p_status text, p_file_path text default null,
  p_reason text default null) returns public.documents
language sql security definer set search_path = public as $$
  select private.document_mark(public.current_staff_id(), now(), p_job, p_kind, p_status, p_file_path, p_reason)
$$;

create or replace function public.payment_schedule(p_step uuid, p_collect_at timestamptz, p_collector uuid default null,
  p_reason text default null) returns public.payment_steps
language plpgsql security definer set search_path = public as $$
begin
  if not (public.has_right('money.collect') or public.has_right('money.all') or public.has_right('jobs.loans')) then
    raise exception 'not_allowed';
  end if;
  return private.payment_schedule(public.current_staff_id(), now(), p_step, p_collect_at, p_collector, p_reason);
end $$;

create or replace function public.payment_collect(p_step uuid, p_amount numeric, p_mode text, p_details jsonb default '{}',
  p_next_at timestamptz default null) returns public.collections
language plpgsql security definer set search_path = public as $$
begin
  if not (public.has_right('money.collect') or public.has_right('money.all') or public.has_right('jobs.loans')) then
    raise exception 'not_allowed';
  end if;
  return private.payment_collect(public.current_staff_id(), now(), p_step, p_amount, p_mode, p_details, p_next_at);
end $$;

create or replace function public.cheque_move(p_collection uuid, p_to text, p_details jsonb default '{}') returns public.collections
language sql security definer set search_path = public as $$
  select private.cheque_move(public.current_staff_id(), now(), p_collection, p_to, p_details)
$$;

create or replace function public.collection_verify(p_collection uuid) returns public.collections
language plpgsql security definer set search_path = public as $$
begin
  if not public.has_right('money.all') then raise exception 'not_allowed'; end if;
  return private.collection_verify(public.current_staff_id(), now(), p_collection);
end $$;

create or replace function public.loan_save(p_job uuid, p_data jsonb default '{}', p_step_done boolean default false,
  p_note text default null) returns public.loans
language plpgsql security definer set search_path = public as $$
begin
  if not (public.has_right('jobs.loans') or public.has_right('jobs.all') or public.has_right('money.collect')) then
    raise exception 'not_allowed';
  end if;
  return private.loan_save(public.current_staff_id(), now(), p_job, p_data, p_step_done, p_note);
end $$;

create or replace function public.job_ask_cancel(p_job uuid, p_reason text, p_note text default null) returns public.job_cancellations
language sql security definer set search_path = public as $$
  select private.job_ask_cancel(public.current_staff_id(), now(), p_job, p_reason, p_note)
$$;

create or replace function public.job_decide_cancel(p_job uuid, p_cancel boolean, p_refund_amount numeric default null,
  p_refund_how text default null, p_refund_paid_on date default null, p_note text default null) returns public.job_cancellations
language plpgsql security definer set search_path = public as $$
begin
  if not public.has_right('jobs.cancel') then raise exception 'not_allowed'; end if;
  return private.job_decide_cancel(public.current_staff_id(), now(), p_job, p_cancel, p_refund_amount, p_refund_how,
                                   p_refund_paid_on, p_note);
end $$;

create or replace function public.job_refund_paid(p_job uuid, p_how text, p_paid_on date) returns public.job_cancellations
language plpgsql security definer set search_path = public as $$
begin
  if not public.has_right('money.refund') then raise exception 'not_allowed'; end if;
  return private.job_refund_paid(public.current_staff_id(), now(), p_job, p_how, p_paid_on);
end $$;

create or replace function public.ticket_open(p_job uuid, p_kind text, p_description text, p_category text default null,
  p_source text default 'call', p_owner uuid default null, p_due_at timestamptz default null) returns public.service_tickets
language sql security definer set search_path = public as $$
  select private.ticket_open(public.current_staff_id(), now(), p_job, p_kind, p_description, p_category, p_source, p_owner, p_due_at)
$$;

create or replace function public.ticket_close(p_ticket uuid, p_resolution text, p_customer_confirmed boolean default null,
  p_rating int default null, p_photos text[] default '{}', p_inverter_reading text default null) returns public.service_tickets
language sql security definer set search_path = public as $$
  select private.ticket_close(public.current_staff_id(), now(), p_ticket, p_resolution, p_customer_confirmed, p_rating::smallint,
                              p_photos, p_inverter_reading)
$$;

-- ============================================================ lists for the screens (row security applies)
create view public.lead_list with (security_invoker = true) as
select l.*, o.name as owner_name, t.name as telecaller_name,
       (select label from public.stage_names where pipeline = 'lead' and key = l.stage) as stage_label,
       exists (select 1 from public.help_requests h where h.lead_id = l.id and h.status = 'open') as help_open
  from public.leads l
  left join public.staff o on o.id = l.owner_id
  left join public.staff t on t.id = l.telecaller_id;

create view public.job_list with (security_invoker = true) as
select j.*, c.name as customer_name, c.phones as customer_phones, c.area as customer_area,
       (select s.name from public.job_people p join public.staff s on s.id = p.staff_id
         where p.job_id = j.id and p.role = 'sales_executive' limit 1) as sales_executive_name,
       (select label from public.stage_names where pipeline = 'job' and key = j.stage) as stage_label,
       (select count(*) from public.job_steps st where st.job_id = j.id and st.stage = j.stage and st.status = 'todo'
           and not st.optional)::int as steps_open,
       (select st.title from public.job_steps st where st.job_id = j.id and st.stage = j.stage and st.status = 'todo'
         order by st.position limit 1) as next_step_title,
       case when j.portal_registered_on is not null and j.stage <> 'service' and j.state <> 'cancelled'
            then private.att_today(private.att_settings(), now()) - j.portal_registered_on end as portal_age_days,
       (select sum(ps.amount_due) from public.payment_steps ps where ps.job_id = j.id) as price,
       (select sum(ps.amount_paid) from public.payment_steps ps where ps.job_id = j.id and ps.payer = 'customer') as paid_by_customer
  from public.jobs j
  join public.customers c on c.id = j.customer_id;

-- ============================================================ row security
alter table public.stage_names          enable row level security;
alter table public.job_step_recipe      enable row level security;
alter table public.leads                enable row level security;
alter table public.lead_helpers         enable row level security;
alter table public.survey_bookings      enable row level security;
alter table public.surveys              enable row level security;
alter table public.site_checks          enable row level security;
alter table public.requirement_lines    enable row level security;
alter table public.requirement_versions enable row level security;
alter table public.quotes               enable row level security;
alter table public.jobs                 enable row level security;
alter table public.job_stage_history    enable row level security;
alter table public.job_people           enable row level security;
alter table public.job_steps            enable row level security;
alter table public.tasks                enable row level security;
alter table public.task_helpers         enable row level security;
alter table public.help_requests        enable row level security;
alter table public.timeline             enable row level security;
alter table public.documents            enable row level security;
alter table public.payment_steps        enable row level security;
alter table public.collections          enable row level security;
alter table public.loans                enable row level security;
alter table public.job_cancellations    enable row level security;
alter table public.service_tickets      enable row level security;

-- Everyone reads the stage words; their keys and order are part of the rules, so nobody edits them.
-- The step recipe is Settings (who does each step, its days): settings.edit changes it.
create policy stage_names_read   on public.stage_names     for select to authenticated using (public.current_staff_id() is not null);
create policy recipe_read        on public.job_step_recipe for select to authenticated using (public.current_staff_id() is not null);
create policy recipe_write       on public.job_step_recipe for all    to authenticated using (public.has_right('settings.edit')) with check (public.has_right('settings.edit'));

-- Everything else is read only; changes go through the functions above.
create policy leads_read         on public.leads                for select to authenticated using (public.can_see_lead(id));
create policy lead_helpers_read  on public.lead_helpers         for select to authenticated using (public.can_see_lead(lead_id));
create policy bookings_read      on public.survey_bookings      for select to authenticated using (public.can_see_lead(lead_id));
create policy surveys_read       on public.surveys              for select to authenticated using (public.can_see_lead(lead_id));
create policy site_checks_read   on public.site_checks          for select to authenticated using (public.can_see_lead(lead_id));
create policy req_lines_read     on public.requirement_lines    for select to authenticated using (public.can_see_lead(lead_id));
create policy req_versions_read  on public.requirement_versions for select to authenticated using (public.can_see_lead(lead_id));
create policy quotes_read        on public.quotes               for select to authenticated using (public.can_see_lead(lead_id, true));
create policy jobs_read          on public.jobs                 for select to authenticated using (public.can_see_job(id));
create policy job_history_read   on public.job_stage_history    for select to authenticated using (public.can_see_job(job_id));
create policy job_people_read    on public.job_people           for select to authenticated using (public.can_see_job(job_id));
create policy job_steps_read     on public.job_steps            for select to authenticated using (public.can_see_job(job_id));
create policy documents_read     on public.documents            for select to authenticated using (public.can_see_documents(job_id, folder));
create policy pay_steps_read     on public.payment_steps        for select to authenticated using (public.can_see_money(job_id));
create policy collections_read   on public.collections          for select to authenticated using (public.can_see_money(job_id));
create policy loans_read         on public.loans                for select to authenticated using (public.can_see_money(job_id));
create policy cancellations_read on public.job_cancellations    for select to authenticated using (public.can_see_money(job_id));
create policy tickets_read       on public.service_tickets      for select to authenticated using (public.can_see_job(job_id));
create policy tasks_read        on public.tasks                for select to authenticated using (public.can_see_task(id));
create policy task_helpers_read on public.task_helpers         for select to authenticated using (public.can_see_task(task_id));
create policy help_read on public.help_requests for select to authenticated using (
     from_staff = public.current_staff_id() or to_staff = public.current_staff_id()
  or (lead_id is not null and public.can_see_lead(lead_id, true)) or (job_id is not null and public.can_see_job(job_id)));
-- The timeline: the sales history to those who work the lead; the job's activity to those on the job,
-- with money lines only for those who see money.
create policy timeline_read on public.timeline for select to authenticated using (
     (lead_id is not null and public.can_see_lead(lead_id, true))
  or (job_id is not null and public.can_see_job(job_id) and (kind <> 'payment' or public.can_see_money(job_id))));

-- ============================================================ grants
revoke all on public.stage_names, public.job_step_recipe, public.leads, public.lead_helpers, public.survey_bookings, public.surveys,
  public.site_checks, public.requirement_lines, public.requirement_versions, public.quotes, public.jobs, public.job_stage_history,
  public.job_people, public.job_steps, public.tasks, public.task_helpers, public.help_requests, public.timeline, public.documents,
  public.payment_steps, public.collections, public.loans, public.job_cancellations, public.service_tickets,
  public.lead_list, public.job_list from anon, authenticated;
grant select on public.stage_names, public.job_step_recipe, public.leads, public.lead_helpers, public.survey_bookings, public.surveys,
  public.site_checks, public.requirement_lines, public.requirement_versions, public.quotes, public.jobs, public.job_stage_history,
  public.job_people, public.job_steps, public.tasks, public.task_helpers, public.help_requests, public.timeline, public.documents,
  public.payment_steps, public.collections, public.loans, public.job_cancellations, public.service_tickets,
  public.lead_list, public.job_list to authenticated;
grant insert, update, delete on public.job_step_recipe to authenticated;

-- The new public functions: staff only. Every function in private stays closed to staff, except the
-- foundation's pure attendance helpers that row security and the job list use.
do $do$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname = any (array['can_see_lead', 'can_see_job', 'can_see_money',
              'can_see_documents', 'can_see_task', 'lead_create', 'lead_update', 'lead_qualify', 'lead_assign', 'lead_log_call', 'lead_add_note',
              'help_ask', 'help_close', 'lead_mark_lost', 'lead_mark_later', 'lead_mark_won', 'survey_book', 'survey_move',
              'survey_confirm', 'survey_cancel', 'visit_log', 'survey_record', 'site_check_ask', 'site_check_move',
              'site_check_record', 'requirement_save', 'quote_add', 'quote_mark_sent', 'task_add', 'task_done', 'task_take',
              'task_add_helper', 'my_day', 'job_step_done', 'job_step_skip', 'job_next_stage', 'job_add_person', 'document_mark',
              'payment_schedule', 'payment_collect', 'cheque_move', 'collection_verify', 'loan_save', 'job_ask_cancel',
              'job_decide_cancel', 'job_refund_paid', 'ticket_open', 'ticket_close'])
  loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'private' and p.proname <> all (array['att_settings', 'att_tz', 'att_today', 'att_actual_late',
              'att_counted_late', 'att_early', 'is_working_day', 'distance_m'])
  loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
  end loop;
end
$do$;

-- ============================================================ nightly: the dots that depend on the date (Supabase pg_cron)
do $do$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.schedule('arka-lead-dots', '45 22 * * *', 'select private.leads_refresh_all()');   -- 4:15 am IST
  end if;
end
$do$;
