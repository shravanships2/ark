-- Arka demo data, for the TEST database only. Never run it on the live database.
-- The story of Build 19 (request R72): 30 invented leads across every stage, 10 of them won and running as jobs
-- (sample data while Jobs are on hold), with tasks due yesterday, today and tomorrow, payments and cheques,
-- documents, technical site checks and two service tickets; the phone's call log (a conversation waiting for its
-- outcome, unanswered tries, a missed call) and a repeat enquiry; and the workflow of Build 18 and 19: where the
-- customer stands (ready to book with Collect the booking, comparing, waiting on family or money, thinking it over),
-- a follow-up moved once because "my day is full" and two follow-ups 2 working days late (Anjali's Late with the
-- team), a lead handed back to Anjali (Take it) and one she tries once (Try once), and the week's spot checks. Build 20
-- adds a feedback call waiting and a concern of price after two visits, and two leaves (one asked, one put).
-- Names, numbers and addresses are made up; phone numbers are 98370100xx (never the test logins 9000000001 to
-- 9000000003). Everything is made through the same functions the app calls, at times relative to now
-- (Asia/Kolkata), so the data obeys every rule. Safe to run again: it first deletes what an earlier run made
-- (each demo lead carries form_answers.demo = true), with the jobs, customers and pushes that hang off it.
-- Load it with the GitHub workflow "Load demo data (test database only)", or paste it into the SQL editor.

-- Build 18: the story was written before the follow-up rules (typed tries, moves); they are off while it loads
-- and back as they were at the end (Settings, Sales, crm.follow_ups.on).
select set_config('arka.follow_ups_on', coalesce((select value->'follow_ups'->>'on' from public.settings where key = 'crm'), 'true'), false);
update public.settings set value = jsonb_set(value, '{follow_ups,on}', 'false') where key = 'crm' and value ? 'follow_ups';

-- ============================================================ 1. remove an earlier run
do $demo$
declare
  v_leads uuid[] := array(select id from public.leads where form_answers->>'demo' = 'true');
  v_custs uuid[] := array(select customer_id from public.leads where id = any (v_leads) and customer_id is not null
                          union select customer_id from public.jobs where lead_id = any (v_leads));
begin
  delete from public.jobs where lead_id = any (v_leads);
  delete from public.leads where id = any (v_leads);
  delete from public.customers c where c.id = any (v_custs)
     and not exists (select 1 from public.leads l where l.customer_id = c.id or l.referrer_customer_id = c.id)
     and not exists (select 1 from public.jobs j where j.customer_id = c.id);
  delete from public.notifications n where n.ref_id is not null and (
       (n.ref_table = 'tasks' and not exists (select 1 from public.tasks x where x.id = n.ref_id))
    or (n.ref_table = 'leads' and not exists (select 1 from public.leads x where x.id = n.ref_id))
    or (n.ref_table = 'jobs' and not exists (select 1 from public.jobs x where x.id = n.ref_id))
    or (n.ref_table = 'help_requests' and not exists (select 1 from public.help_requests x where x.id = n.ref_id))
    or (n.ref_table = 'site_checks' and not exists (select 1 from public.site_checks x where x.id = n.ref_id))
    or (n.ref_table = 'survey_bookings' and not exists (select 1 from public.survey_bookings x where x.id = n.ref_id))
    or (n.ref_table = 'job_cancellations' and not exists (select 1 from public.job_cancellations x where x.id = n.ref_id)));
  -- Build 20: the demo's two leaves (known by their notes), and their notices
  delete from public.leaves where note in ('Cousin''s wedding in Mathura', 'Stock count at the Firozabad store');
  delete from public.notifications n where n.ref_table = 'leaves' and not exists (select 1 from public.leaves x where x.id = n.ref_id);
end
$demo$;

-- ============================================================ 2. the demo
do $demo$
declare
  anjali  uuid := (select id from public.staff where name = 'Anjali' and active);
  aryan   uuid := (select id from public.staff where name = 'Aryan' and active);
  gaurav  uuid := (select id from public.staff where name = 'Gaurav' and active);
  akansha uuid := (select id from public.staff where name = 'Akansha' and active);
  pankaj  uuid := (select id from public.staff where name = 'Pankaj' and active);
  saurav  uuid := (select id from public.staff where name = 'Rajkumar' and active);
  ceo     uuid := (select id from public.staff where name in ('Shravan', 'Shravan (CEO)') and active order by name limit 1);
  -- the Operations manager (the "Shravan (Manager)" login is archived in Build 15), else the CEO
  mgr     uuid := coalesce((select s.id from public.staff s join public.staff_roles sr on sr.staff_id = s.id
                             join public.roles r on r.id = sr.role_id
                            where s.active and r.key = 'manager' order by s.name, s.id limit 1), ceo);
  d0      date := private.local_day(now());
  docs    text[] := array['aadhaar_front', 'aadhaar_back', 'pan', 'bill', 'passbook', 'photo', 'ownership_proof'];
  r       record;
  s       record;
  l       public.leads%rowtype;
  b       public.survey_bookings%rowtype;
  q       public.quotes%rowtype;
  j       public.jobs%rowtype;
  c       public.collections%rowtype;
  v_line  uuid;
  v_owner uuid;
  v_rank  int;
  t       timestamptz;
  v_next  timestamptz;
  v_won   timestamptz;
  tc      timestamptz;
  v_gap   interval;
  v_goal  text;
  v_price numeric;
  v_bank  numeric;
  v_token numeric;
  v_check uuid;
  v_task  uuid;
  k       text;
begin
  if anjali is null or aryan is null or gaurav is null or akansha is null or pankaj is null or saurav is null or ceo is null or mgr is null then
    raise exception 'The demo needs the starting team (Anjali, Aryan, Gaurav, Akansha, Pankaj, Rajkumar and Shravan)';
  end if;

  for r in select * from (values
    -- n, name, area, DISCOM, kW, bill, who, what it reaches, pay way, source, days ago it came in
    ( 1, 'Rakesh Agarwal',          'Kamla Nagar',    'Torrent Power', 3, 2800, 'aryan',  'new',                 'own_funds',   'website',  0),
    ( 2, 'Sunita Chauhan',          'Sikandra',       'Torrent Power', 2, 1900, 'gaurav', 'new',                 'not_decided', 'ivr',      0),
    ( 3, 'Mahesh Kumar Gupta',      'Shahganj',       'Torrent Power', 5, 4600, 'anjali', 'new',                 'not_asked',   'website',  1),
    ( 4, 'Neha Jain',               'Dayal Bagh',     'Torrent Power', 3, 3100, 'aryan',  'new',                 'own_funds',   'whatsapp', 2),
    ( 5, 'Prakash Chandra Sharma',  'Lohamandi',      'Torrent Power', 4, 3900, 'gaurav', 'contacted',           'bank_loan',   'call',     3),
    ( 6, 'Kavita Verma',            'Tajganj',        'Torrent Power', 3, 2600, 'aryan',  'contacted',           'own_funds',   'website',  4),
    ( 7, 'Dinesh Yadav',            'Fatehabad Road', 'DVVNL',         6, 5200, 'gaurav', 'contacted',           'bank_loan',   'walk_in',  2),
    ( 8, 'Anita Singhal',           'Sanjay Place',   'Torrent Power', 2, 2100, 'anjali', 'contacted',           'not_decided', 'referral', 3),
    ( 9, 'Vijay Pal Singh',         'Khandari',       'Torrent Power', 5, 4800, 'aryan',  'survey_booked',       'own_funds',   'website',  3),
    (10, 'Rekha Bansal',            'Bodla',          'Torrent Power', 3, 2900, 'gaurav', 'survey_booked',       'bank_loan',   'call',     4),
    (11, 'Satish Kushwaha',         'Etmadpur',       'DVVNL',         4, 3600, 'anjali', 'survey_booked',       'own_funds',   'camp',     5),
    (12, 'Manoj Tiwari',            'Kamla Nagar',    'Torrent Power', 5, 5100, 'gaurav', 'survey_done',         'own_funds',   'website',  6),
    (13, 'Pooja Mittal',            'Dayal Bagh',     'Torrent Power', 3, 3000, 'aryan',  'survey_done',         'bank_loan',   'whatsapp', 7),
    (14, 'Harish Chandra Pandey',   'Kheragarh',      'DVVNL',         8, 7400, 'gaurav', 'survey_done',         'own_funds',   'call',     8),
    (15, 'Ritu Agrawal',            'Sikandra',       'Torrent Power', 4, 3800, 'aryan',  'quote_sent',          'own_funds',   'website',  7),
    (16, 'Ashok Kumar Rathore',     'Shahganj',       'Torrent Power', 10, 9800, 'gaurav', 'quote_sent',         'own_funds',   'referral', 12),
    (17, 'Geeta Devi Sharma',       'Fatehabad Road', 'DVVNL',         3, 2700, 'aryan',  'quote_sent',          'bank_loan',   'call',     9),
    (18, 'Naresh Goel',             'Tajganj',        'Torrent Power', 3, 2400, 'gaurav', 'lost',                'own_funds',   'website',  14),
    (19, 'Sarita Upadhyay',         'Lohamandi',      'Torrent Power', 4, 3300, 'aryan',  'later',               'own_funds',   'call',     11),
    (20, 'Imran Qureshi',           'Sanjay Place',   'Torrent Power', 2, 1500, 'anjali', 'not_a_fit',           'not_decided', 'whatsapp', 5),
    (21, 'Ramesh Chandra Saxena',   'Kamla Nagar',    'Torrent Power', 3, 3200, 'aryan',  'won:booking',         'own_funds',   'website',  9),
    (22, 'Usha Kiran Gupta',        'Dayal Bagh',     'Torrent Power', 5, 4900, 'gaurav', 'won:booking',         'bank_loan',   'referral', 10),
    (23, 'Brijesh Kumar Singh',     'Sikandra',       'Torrent Power', 4, 4100, 'aryan',  'won:registration',    'own_funds',   'website',  16),
    (24, 'Lalita Parashar',         'Shahganj',       'Torrent Power', 3, 2900, 'gaurav', 'won:discom_approval', 'own_funds',   'call',     24),
    (25, 'Rajendra Prasad Bhatt',   'Fatehabad Road', 'DVVNL',         6, 5600, 'aryan',  'won:payment',         'bank_loan',   'walk_in',  34),
    (26, 'Kamlesh Yadav',           'Bodla',          'Torrent Power', 5, 4700, 'gaurav', 'won:installation',    'own_funds',   'website',  40),
    (27, 'Seema Khandelwal',        'Khandari',       'Torrent Power', 3, 3000, 'aryan',  'won:net_meter',       'bank_loan',   'call',     45),
    (28, 'Om Prakash Dixit',        'Lohamandi',      'Torrent Power', 4, 3700, 'gaurav', 'won:solar_on',        'own_funds',   'referral', 55),
    (29, 'Shanti Devi Garg',        'Tajganj',        'Torrent Power', 3, 2800, 'aryan',  'won:subsidy',         'own_funds',   'website',  70),
    (30, 'Vikram Malhotra',         'Kamla Nagar',    'Torrent Power', 7, 6500, 'gaurav', 'won:service',         'own_funds',   'website',  110)
  ) as v(n, name, area, discom, kw, bill, who, goal, pay, source, age) order by n
  loop
    v_owner := case r.who when 'aryan' then aryan when 'gaurav' then gaurav else anjali end;
    v_rank := case split_part(r.goal, ':', 1) when 'new' then 1 when 'contacted' then 2 when 'survey_booked' then 3
                when 'survey_done' then 4 when 'quote_sent' then 5 when 'won' then 6 else 2 end;
    -- the next step of a lead that is still being worked: yesterday (late), today or tomorrow
    v_next := case r.n % 3 when 0 then private.local_at(d0 - 1, '16:00') when 1 then private.local_at(d0, '15:30')
                           else private.local_at(d0 + 1, '11:00') end;

    -- it comes in, and Anjali gives it to the executive; Anjali's own stay with her as the telecaller, with no
    -- owner yet (Build 14, note 21)
    t := case when r.age = 0 then now() - make_interval(mins => 20 + r.n * 25) else private.local_at(d0 - r.age, '10:00') + make_interval(mins => r.n * 7) end;
    l := private.lead_create(anjali, t, r.name, '98370100' || lpad(r.n::text, 2, '0'), r.area, r.source,
           jsonb_build_object('monthly_bill', r.bill, 'discom', r.discom, 'own_house', r.goal <> 'not_a_fit',
             'form_answers', jsonb_build_object('demo', true, 'house', case when r.goal = 'not_a_fit' then 'Rented' else 'Own' end, 'bill', r.bill),
             'campaign', case when r.source = 'website' then 'Rooftop November' end, 'ad', case when r.source = 'website' then 'Reel ' || (r.n % 3 + 1) end,
             'utm', case when r.source = 'website' then jsonb_build_object('utm_source', 'facebook', 'utm_campaign', 'rooftop_nov') else '{}'::jsonb end,
             'referrer_name', case when r.source = 'referral' then 'Vikram Malhotra (customer)' end,
             'second_contact_name', case when r.n in (5, 15, 21, 26) then 'Son, ' || split_part(r.name, ' ', 1) end,
             'second_contact_phone', case when r.n in (5, 15, 21, 26) then '98370200' || lpad(r.n::text, 2, '0') end),
           case when r.who = 'anjali' then null else v_owner end);
    continue when v_rank = 1 and r.n <> 4;
    if r.n = 4 then   -- a new lead tried once with no answer, the retry already late
      perform private.lead_log_call(v_owner, t + interval '10 minutes', l.id, 'no_answer', 'WhatsApp intro sent', array['not_answering'],
                t + interval '70 minutes', (select id from public.tasks where lead_id = l.id and kind = 'first_call'));
      continue;
    end if;

    -- a visit already on the board when the executive first calls (from survey booked on): the executive books
    -- his own; Anjali books Satish Kushwaha's, still hers, with the executive not picked yet
    if v_rank >= 3 then
      k := case r.n % 3 when 0 then 'afternoon' when 1 then 'morning' else 'evening' end;
      b := private.survey_book(v_owner, t + interval '15 minutes', l.id,
             case when v_rank = 3 then d0 + (r.n - 9) else (d0 - r.age) + 2 end, k,
             case when r.n % 2 = 0 then private.slot_start(k) + interval '90 minutes' end,
             case when r.n = 11 then null else v_owner end);   -- Satish Kushwaha: booked, executive not picked yet
    end if;
    perform private.lead_log_call(v_owner, t + interval '25 minutes', l.id, 'talked', 'Spoke about the bill and the roof',
              case when r.n = 7 then array['asked_quote_or_visit'] else '{}'::text[] end,
              case when v_rank >= 3 then null when r.goal = 'contacted' and r.n <> 6 then v_next else t + interval '1 day' end,
              (select id from public.tasks where lead_id = l.id and kind = 'first_call'));
    perform private.lead_qualify(v_owner, t + interval '30 minutes', l.id, jsonb_build_object(
              'own_house', r.goal <> 'not_a_fit', 'monthly_units', round(r.bill / 7.5), 'sanctioned_kw', greatest(1, r.kw - case when r.n = 23 then 1 else 0 end),
              'phase', case when r.kw > 5 then 'three' else 'single' end, 'roof_type', 'rcc', 'shadow_free_sqft', r.kw * 110 + 40,
              'pay_way', r.pay, 'loan_bank', case when r.pay = 'bank_loan' then 'SBI' end, 'names_match', true,
              'decider', case r.n % 3 when 0 then 'Husband and wife' when 1 then 'Himself' else 'His son' end,
              'decides_by', d0 + case when r.n % 4 = 0 then 70 else 12 + r.n end),
            case when r.goal = 'not_a_fit' then 'not_a_fit' when r.n = 14 then 'fit_with_fixes' else 'fit' end,
            case when r.goal = 'not_a_fit' then 'Rented house' end);
    if r.n = 6 then   -- talked once, then stopped answering: Aryan asks Anjali to help (at the end)
      perform private.lead_log_call(v_owner, t + interval '1 day', l.id, 'no_answer', 'Second try, no answer', array['not_answering'], v_next,
                (select id from public.tasks where lead_id = l.id and kind = 'follow_up' and status = 'open' limit 1));
    end if;
    continue when r.goal in ('not_a_fit', 'contacted', 'survey_booked');

    if r.goal = 'lost' then
      perform private.lead_mark_lost(v_owner, t + interval '2 days', l.id, 'Price', 'Went with a cheaper local vendor', 'Local vendor in Tajganj', 148000);
      perform private.lead_log_call(v_owner, t + interval '2 days 1 minute', l.id, 'talked', 'Found a cheaper offer', array['price', 'comparing']);
      continue;
    elsif r.goal = 'later' then
      perform private.lead_mark_later(v_owner, t + interval '2 days', l.id, d0 + 25, 'After Diwali, the family will decide');
      perform private.lead_log_call(v_owner, t + interval '2 days 1 minute', l.id, 'talked', 'Call after Diwali');
      continue;
    end if;

    -- the visit and the survey (survey done and on)
    perform private.visit_log(v_owner, b.visit_at + interval '10 minutes', b.id, 'met', 'Owner at home, roof open');
    perform private.survey_record(v_owner, b.visit_at + interval '50 minutes', b.id, jsonb_build_object(
              'plot_sqft', 900 + r.n * 25, 'roof_length_ft', 30, 'roof_width_ft', 20 + r.n % 6, 'shadow_free_sqft', r.kw * 110,
              'floors', 1 + r.n % 3, 'building_height_ft', 12 + (r.n % 3) * 10, 'parapet_height_ft', 3,
              'roof_objects', '[{"object": "Water tank", "spot": "North-east corner"}, {"object": "Stair room", "spot": "South side"}]'::jsonb,
              'sketch_path', 'demo/' || r.n || '/sketch.jpg', 'bill_photo_path', 'demo/' || r.n || '/bill.jpg',
              'consumer_no', '21' || lpad((40000000 + r.n * 7311)::text, 8, '0'), 'name_on_bill', r.name, 'sanctioned_kw', r.kw,
              'phase', case when r.kw > 5 then 'three' else 'single' end, 'category', 'Domestic', 'inverter_spot', 'Stair room wall',
              'cable_route_m', 12 + r.n % 10, 'earthing_spot', 'Front lawn', 'meter_distance_m', 8 + r.n % 7, 'main_board', 'Good',
              'stairs', 'Inside stairs', 'lifting_path', 'Rope from the front',
              'eligibility', jsonb_build_object('names_match', r.n <> 26, 'own_name', true, 'no_dues', true, 'load_ok', r.n <> 23,
                             'phase_ok', true, 'domestic', true, 'no_earlier_subsidy', true, 'aadhaar_seeded', true),
              'photos', jsonb_build_object('house_front', jsonb_build_array('demo/' || r.n || '/front.jpg'),
                        'roof_corners', jsonb_build_array('demo/' || r.n || '/roof1.jpg', 'demo/' || r.n || '/roof2.jpg')),
              'recommended_kw', r.kw, 'panel_count', ceil(r.kw * 1000 / 540), 'structure', 'GI, 6x8 ft',
              'result', case when r.n = 14 then 'feasible_with_fixes' else 'feasible' end,
              'keen', case when r.n % 3 = 0 then 'warm' else 'hot' end, 'said', jsonb_build_array('wants_quote'),
              'notes', 'Measured with the owner; shadow-free on the south side'),
            case when r.n = 12 then 'office' else 'me' end, null);
    if r.n in (12, 13, 15) then   -- technical site checks by the installation team
      v_check := (private.site_check_ask(v_owner, b.visit_at + interval '1 hour', l.id,
                   case r.n when 12 then private.local_at(d0 + 1, '11:00') when 13 then private.local_at(d0 - 1, '11:00')
                        else b.visit_at + interval '1 day' end,
                   array['structure_height'], 'Customer wants an elevated structure with a walkway')).id;
      if r.n = 13 then
        perform private.site_check_move(saurav, private.local_at(d0 - 1, '09:00'), v_check, private.local_at(d0, '16:00'),
                  'At a site in Fatehabad till noon');
      elsif r.n = 15 then
        perform private.site_check_record(saurav, b.visit_at + interval '1 day 1 hour', v_check, 'feasible_with_changes',
                  'Elevated structure 8x10 with extra bracing', 'Roof slab is strong; parapet 3 ft');
      end if;
    end if;
    continue when v_rank = 4;

    -- the requirement and the quote (quote sent and won)
    v_line := (private.requirement_save(v_owner, b.visit_at + interval '2 days', l.id, null, jsonb_build_object(
                'system_type', 'on_grid', 'system_kw', r.kw, 'subsidy', 'central_and_state',
                'panel_brand', (array['Waaree', 'Adani', 'Rayzon'])[r.n % 3 + 1], 'panel_watt', '540', 'panel_cell', 'topcon',
                'panel_module', 'glass_glass_bifacial', 'panel_dcr', true, 'panel_count', ceil(r.kw * 1000 / 540), 'panel_in_list', true,
                'inverter_brand', (array['Growatt', 'Sungrow'])[r.n % 2 + 1], 'inverter_model', r.kw || ' kW string', 'inverter_kw', r.kw,
                'inverter_type', 'on_grid_string', 'inverter_in_list', true, 'structure_material', 'gi',
                'structure_mounting', case when r.n = 15 then 'elevated' else 'standard' end,
                'structure_height', case when r.n = 15 then '8x10' else '6x8' end, 'token_mode', 'upi', 'roof_design_wanted', false,
                'site_check_id', case when r.n = 15 then v_check end), 'visit')).id;
    v_price := case when r.pay = 'bank_loan' then case r.kw when 3 then 190000 when 5 then 300000 else 345000 end
                    else round(r.kw * 57000, -3) end;
    v_bank  := case when r.pay = 'bank_loan' then case r.kw when 3 then 179000 when 5 then 270000 else 300000 end end;
    q := private.quote_add(v_owner, b.visit_at + interval '2 days 4 hours', l.id, v_line, jsonb_build_object(
           'quote_no', case when r.n = 15 then 'R-118' else 'Q-2026-' || (200 + r.n) end, 'system_kw', ceil(r.kw * 1000 / 540) * 0.54,
           'kit', ceil(r.kw * 1000 / 540) || ' x 540 W TopCon, ' || r.kw || ' kW inverter, GI structure', 'price', v_price,
           'discount', case when r.n % 4 = 0 then 2000 else 0 end, 'net_cost', v_price - 78000,
           'link_url', 'https://quotes.stgreenenergy.in/demo/' || r.n));
    if v_rank = 5 then   -- the follow-up after the quote (the proposal cadence), and the next step
      continue when r.n = 15;   -- Ritu Agrawal's follow-up is today's, from the call log (after the loop)
      v_task := (select id from public.tasks where lead_id = l.id and kind = 'follow_up' and status = 'open' order by due_at limit 1);
      perform private.lead_log_call(v_owner, b.visit_at + interval '3 days 30 minutes', l.id, 'talked',
                case r.n when 16 then 'Wants to see a running system nearby' else 'Thinking it over with the family' end,
                case r.n when 16 then array['replied_whatsapp'] when 17 then array['price'] else '{}'::text[] end, v_next, v_task);
      continue;
    end if;

    -- won: the token, and the job runs through its stages up to where this one is now
    v_goal  := split_part(r.goal, ':', 2);
    v_won   := b.visit_at + interval '3 days 2 hours';
    v_token := case r.n when 22 then null when 23 then 10000 when 26 then 2000 when 30 then 10000 else 5000 end;
    j := private.lead_mark_won(v_owner, v_won, l.id, v_price, r.pay, v_token, case when v_token is not null then 'upi' end,
           case when v_token is not null then 'demo/' || r.n || '/token.jpg' end, v_bank, q.id);
    if v_token is not null then
      perform private.collection_verify(ceo, v_won + interval '20 hours', (select id from public.collections where job_id = j.id));
    end if;
    v_gap := ((now() - interval '4 hours') - v_won) / greatest(1, private.stage_pos('job', v_goal) - 1 + case when v_goal = 'booking' then 1 else 0 end);
    tc := v_won;

    if r.n = 21 then   -- at Booking: three documents in, the booking payment set for this evening
      foreach k in array docs[1:3] loop
        perform private.document_mark(v_owner, tc + interval '1 hour', j.id, k, 'received', 'demo/' || j.job_no || '/' || k || '.pdf');
      end loop;
      perform private.payment_schedule(v_owner, now() - interval '2 hours', (select id from public.payment_steps where job_id = j.id and kind = 'booking'),
                greatest(private.local_at(d0, '17:30'), now() + interval '1 hour'));
    end if;

    while j.stage <> v_goal loop
      if j.stage = 'booking' then
        foreach k in array docs loop
          perform private.document_mark(v_owner, tc + v_gap * 0.1, j.id, k, 'received', 'demo/' || j.job_no || '/' || k || '.pdf');
          perform private.document_mark(akansha, tc + v_gap * 0.3, j.id, k, 'verified');
        end loop;
        if r.pay = 'own_funds' then   -- the rest of the 35% at booking: cash, or a cheque still at the office
          if r.n = 23 then
            c := private.payment_collect(v_owner, tc + v_gap * 0.2, (select id from public.payment_steps where job_id = j.id and kind = 'booking'),
                   (select amount_due from public.payment_steps where job_id = j.id and kind = 'booking'), 'cheque',
                   jsonb_build_object('cheque_no', '00' || (4500 + r.n), 'cheque_bank', 'SBI Sikandra', 'cheque_date', private.local_day(tc + v_gap * 0.2),
                                      'cheque_photo_path', 'demo/' || r.n || '/cheque.jpg'));
            perform private.cheque_move(akansha, tc + v_gap * 0.4, c.id, 'at_office');
          else
            c := private.payment_collect(v_owner, tc + v_gap * 0.2, (select id from public.payment_steps where job_id = j.id and kind = 'booking'),
                   (select amount_due from public.payment_steps where job_id = j.id and kind = 'booking'), 'cash',
                   jsonb_build_object('receipt_path', 'demo/' || r.n || '/receipt.jpg'));
            perform private.collection_verify(ceo, tc + v_gap * 0.4, c.id);
          end if;
        else
          perform private.loan_save(v_owner, tc + v_gap * 0.2, j.id, '{"bank": "SBI", "pre_check": {"cibil": 735, "running_loans": "none"}}', true);
        end if;
      elsif j.stage = 'payment' then
        if r.pay = 'own_funds' then   -- 50% before dispatch: a cheque hand to hand, or a bank transfer
          if r.n = 28 then
            c := private.payment_collect(v_owner, tc + v_gap * 0.1, (select id from public.payment_steps where job_id = j.id and kind = 'before_dispatch'),
                   (select amount_due from public.payment_steps where job_id = j.id and kind = 'before_dispatch'), 'bank_transfer',
                   jsonb_build_object('reference', 'NEFT' || (880000 + r.n)));
            perform private.collection_verify(ceo, tc + v_gap * 0.3, c.id);
          else
            c := private.payment_collect(v_owner, tc + v_gap * 0.1, (select id from public.payment_steps where job_id = j.id and kind = 'before_dispatch'),
                   (select amount_due from public.payment_steps where job_id = j.id and kind = 'before_dispatch'), 'cheque',
                   jsonb_build_object('cheque_no', '00' || (5100 + r.n), 'cheque_bank', 'PNB Agra', 'cheque_date', private.local_day(tc + v_gap * 0.1),
                                      'cheque_photo_path', 'demo/' || r.n || '/cheque2.jpg'));
            perform private.cheque_move(akansha, tc + v_gap * 0.15, c.id, 'at_office');
            perform private.cheque_move(akansha, tc + v_gap * 0.2, c.id, 'deposited',
                      jsonb_build_object('deposit_bank', 'HDFC Sanjay Place', 'deposit_on', private.local_day(tc + v_gap * 0.2), 'deposit_slip_path', 'demo/' || r.n || '/slip.jpg'));
            perform private.cheque_move(ceo, tc + v_gap * 0.35, c.id, 'cleared');
          end if;
        else   -- the loan track to the bank's sanction and check
          perform private.loan_save(v_owner, tc + v_gap * 0.1, j.id, jsonb_build_object('e_token', 'JS' || (700100 + r.n)), true);
          perform private.loan_save(v_owner, tc + v_gap * 0.2, j.id, jsonb_build_object('branch', 'SBI ' || r.area, 'officer_name', 'Mr. Bhardwaj',
                    'officer_phone', '98370300' || lpad(r.n::text, 2, '0')), true);
          perform private.loan_save(v_owner, tc + v_gap * 0.3, j.id, jsonb_build_object('sanction_amount', v_bank, 'loan_account_no', '4123' || (900000 + r.n),
                    'sanctioned_on', private.local_day(tc + v_gap * 0.3), 'bank_checked_on', private.local_day(tc + v_gap * 0.3)), true);
          if (select amount_due from public.payment_steps where job_id = j.id and kind = 'balance') > 0 then
            c := private.payment_collect(v_owner, tc + v_gap * 0.35, (select id from public.payment_steps where job_id = j.id and kind = 'balance'),
                   (select amount_due from public.payment_steps where job_id = j.id and kind = 'balance'), 'upi', jsonb_build_object('reference', 'UPI' || (551000 + r.n)));
            perform private.collection_verify(ceo, tc + v_gap * 0.4, c.id);
          end if;
        end if;
      elsif j.stage = 'discom_approval' then   -- the fix tasks from booking day are done by now
        for s in select id from public.tasks where job_id = j.id and kind = 'fix' and status = 'open' loop
          perform private.task_done((select owner_id from public.tasks where id = s.id), tc + v_gap * 0.4, s.id, 'Done at the DISCOM office');
        end loop;
      elsif j.stage = 'solar_on' then   -- the last 15%, in cash
        c := private.payment_collect(v_owner, tc + v_gap * 0.2, (select id from public.payment_steps where job_id = j.id and kind = 'after_installation'),
               (select amount_due from public.payment_steps where job_id = j.id and kind = 'after_installation'), 'cash',
               jsonb_build_object('receipt_path', 'demo/' || r.n || '/receipt3.jpg'));
        perform private.collection_verify(ceo, tc + v_gap * 0.3, c.id);
      end if;
      -- the stage's steps in their order across the second half of the stage's time (share: 1/n .. 1)
      for s in select st.id, st.recipe_key, st.owner_id,
                      (row_number() over (order by st.position))::numeric / count(*) over () as share
                 from public.job_steps st
                where st.job_id = j.id and st.stage = j.stage and st.status = 'todo' and not st.optional order by st.position loop
        perform private.job_step_done(coalesce(s.owner_id, mgr), tc + v_gap * (0.5 + s.share * 0.45), s.id,
                  case s.recipe_key when 'portal_register' then 'PMSG/UP/2026/' || (104000 + r.n * 37)
                                    when 'dcr_number' then '2026' || lpad((r.n * 104729)::text, 12, '0')
                                    when 'install' then j.system_kw::text when 'net_meter' then 'NM-' || (66000 + r.n) end,
                  null, case when s.recipe_key in ('net_meter', 'handover') then 'demo/' || r.n || '/' || s.recipe_key || '.jpg' end);
      end loop;
      tc := tc + v_gap;
      j := private.job_next_stage((select owner_id from public.job_steps where job_id = j.id and stage = j.stage order by position limit 1),
             tc, j.id, null);
    end loop;

    if r.n = 28 then   -- Solar ON: the last 15% is to be collected this evening, and a complaint is open
      perform private.payment_schedule(v_owner, now() - interval '1 hour', (select id from public.payment_steps where job_id = j.id and kind = 'after_installation'),
                greatest(private.local_at(d0, '18:00'), now() + interval '1 hour'));
      perform private.ticket_open(v_owner, now() - interval '20 hours', j.id, 'complaint', 'Generation looks low since the weekend', 'low_generation', 'call');
    elsif r.n = 30 then
      perform private.ticket_open(pankaj, now() - interval '2 days', j.id, 'amc_visit', 'First AMC visit: cleaning and inverter check', null,
                'schedule', null, private.local_at(d0 + 1, '11:00'));
    end if;
  end loop;

  -- Build 19: Hand back (in place of Help); since Build 20 (section 25) Try once is a cover call and Take it gives the
  -- lead up. Kavita Verma has not answered Aryan for two days: Anjali makes one cover call; the lead stays his, and
  -- what Anjali gets comes back to him.
  perform private.lead_hand_back(aryan, now() - interval '3 hours', (select id from public.leads where phones[1] = '9837010006' and form_answers->>'demo' = 'true'),
            'cant_reach', 'try', '4 tries in two days');
  -- Gaurav has three visits today: he gives Prakash Chandra Sharma up; the lead is Anjali's, to give to Aryan or keep.
  perform private.lead_hand_back(gaurav, now() - interval '2 hours', (select id from public.leads where phones[1] = '9837010005' and form_answers->>'demo' = 'true'),
            'too_busy', 'take', 'Three visits today; he wants a call before 5 pm');

  -- Build 20 (section 25): after the visit. Pooja Mittal's meeting ended this morning: Anjali has her Visit feedback.
  -- Manoj Tiwari's ended yesterday, and he told Anjali the price is high: the concern is on his lead for Gaurav.
  update public.survey_bookings set meeting_started_at = now() - interval '3 hours', meeting_ended_at = now() - interval '2 hours'
   where lead_id = (select id from public.leads where phones[1] = '9837010013' and form_answers->>'demo' = 'true')
     and status in ('met', 'done') and meeting_ended_at is null;
  update public.survey_bookings set meeting_started_at = now() - interval '1 day 4 hours', meeting_ended_at = now() - interval '1 day 3 hours'
   where lead_id = (select id from public.leads where phones[1] = '9837010012' and form_answers->>'demo' = 'true')
     and status in ('met', 'done') and meeting_ended_at is null;
  perform private.visit_feedback_record(f.caller_id, now() - interval '20 hours', f.id, 'concern', 'price',
            'Says ZAM costs more than the quote he has')
     from public.visit_feedback f join public.leads x on x.id = f.lead_id
    where x.phones[1] = '9837010012' and x.form_answers->>'demo' = 'true' and f.result is null;

  -- Build 20 (leave, R89): Rajkumar asks for a day off the day after tomorrow, waiting for an approver; the Operations
  -- manager has put Pankaj on leave for two days next week, so his name says On leave wherever a person is picked.
  perform private.leave_ask(saurav, now() - interval '1 hour', private.working_day_from(d0 + 2), private.working_day_from(d0 + 2),
            'family', 'full', 'Cousin''s wedding in Mathura');
  perform private.leave_put(mgr, now() - interval '30 minutes', pankaj, private.working_day_from(d0 + 5),
            private.working_day_from(private.working_day_from(d0 + 5) + 1), 'personal', 'full', 'Stock count at the Firozabad store')
   where mgr is distinct from pankaj;

  -- Build 18: where the customer stands, after a Connected call. Ashok Kumar Rathore is ready to book: Collect the
  -- booking tomorrow evening at his house, closed only by Won with the booking amount and its receipt.
  select * into l from public.leads where phones[1] = '9837010016' and form_answers->>'demo' = 'true';
  perform private.lead_log(gaurav, now() - interval '5 hours', l.id, 'call', 'talked', 'Agreed on the 10 kW; pays the booking amount at home',
            '{}', jsonb_build_object('said', 'ready_to_book'),
            jsonb_build_object('type', 'collect_booking', 'at', private.local_at(d0 + 1, '17:00'), 'reason', 'Ready to book: at his house, by cheque'),
            (select id from public.tasks where lead_id = l.id and status = 'open' and kind in ('follow_up', 'call_back') order by due_at limit 1));
  -- Pooja Mittal is comparing other installers (a risk on the lead): a call tomorrow.
  select * into l from public.leads where phones[1] = '9837010013' and form_answers->>'demo' = 'true';
  perform private.lead_log(aryan, now() - interval '6 hours', l.id, 'call', 'talked', 'Has a cheaper quote from Tajganj; wants ours side by side',
            '{}', jsonb_build_object('said', 'comparing'),
            jsonb_build_object('type', 'call', 'at', private.local_at(private.working_day_from(d0 + 1), '12:00'), 'proposed', true));
  -- Harish Chandra Pandey waits on his son's money (a risk on the lead): a call in 2 days.
  select * into l from public.leads where phones[1] = '9837010014' and form_answers->>'demo' = 'true';
  perform private.lead_log(gaurav, now() - interval '7 hours', l.id, 'call', 'talked', 'His son in Pune sends the money next week',
            '{}', jsonb_build_object('said', 'family_money'),
            jsonb_build_object('type', 'call', 'at', private.local_at(private.working_day_from(d0 + 2), '11:00'), 'proposed', true));

  -- Build 18: a follow-up keeps the day it was due. Geeta Devi Sharma's was due four days ago and moved once
  -- ("my day is full"): it is late since then, and 2 working days late it is on Anjali's Late with the team, with
  -- Dinesh Yadav's, untouched since.
  update public.tasks x
     set due_first = private.local_at(private.working_day_from(d0 - 4), '11:00'), due_at = private.local_at(d0, '10:00'),
         moved = moved + 1, moved_by_us = 1, reason = 'My day is full'
   where x.id = (select t2.id from public.tasks t2 join public.leads l2 on l2.id = t2.lead_id
                  where l2.phones[1] = '9837010017' and l2.form_answers->>'demo' = 'true' and t2.status = 'open' and t2.kind = 'follow_up'
                  order by t2.due_at limit 1);
  update public.tasks x
     set due_first = private.local_at(private.working_day_from(d0 - 4), '16:00'), due_at = private.local_at(private.working_day_from(d0 - 4), '16:00')
   where x.id = (select t2.id from public.tasks t2 join public.leads l2 on l2.id = t2.lead_id
                  where l2.phones[1] = '9837010007' and l2.form_answers->>'demo' = 'true' and t2.status = 'open' and t2.kind = 'follow_up'
                  order by t2.due_at limit 1);

  -- Build 14: the phone's call log and the queues (only the numbers of leads reach the database, never
  -- what was said).
  -- Ritu Agrawal: quote R-118 went three days ago and holds for 15 days. Today Aryan's phone tried her twice
  -- from the dialpad (no answer: two folded tries on his follow-up), then she picked up his call from Arka for
  -- six minutes. He logs it from the call: she decides with her husband in three days and worries about the
  -- subsidy; the next action is the cadence's, follow-up 2 of 4 after the quote, on her decision day.
  select * into l from public.leads where phones[1] = '9837010015' and form_answers->>'demo' = 'true';
  v_task := (select id from public.tasks where lead_id = l.id and status = 'open' and cadence = 'proposal' order by due_at limit 1);
  t := case when now() >= private.local_at(d0, '12:00') then private.local_at(d0, '10:05') else now() - interval '115 minutes' end;
  perform private.calls_sync(aryan, t + interval '102 minutes', jsonb_build_array(
            jsonb_build_object('device_id', 'demo-' || l.id || '-1', 'phone', l.phones[1], 'direction', 'outgoing', 'started_at', t,
                               'seconds', 0, 'sim', 'SIM 1', 'from_arka', false),
            jsonb_build_object('device_id', 'demo-' || l.id || '-2', 'phone', l.phones[1], 'direction', 'outgoing',
                               'started_at', t + interval '45 minutes', 'seconds', 0, 'sim', 'SIM 1', 'from_arka', false),
            jsonb_build_object('device_id', 'demo-' || l.id || '-3', 'phone', l.phones[1], 'direction', 'outgoing',
                               'started_at', t + interval '95 minutes', 'seconds', 362, 'sim', 'SIM 1', 'from_arka', true,
                               'lead_id', l.id, 'task_id', v_task)));
  perform private.lead_log(aryan, t + interval '104 minutes', l.id, 'call', 'talked',
            'Liked the quote; wants to see the subsidy papers before she decides with her husband', '{}',
            jsonb_build_object('answers', jsonb_build_object('decides_by', d0 + 3, 'decider', 'Husband and wife',
                               'worry', 'Whether the subsidy really reaches her bank account')),
            jsonb_build_object('type', 'call', 'at', private.follow_up_on(d0 + 3), 'proposed', true),
            v_task, (select id from public.call_records where staff_id = aryan and device_id = 'demo-' || l.id || '-3'));
  perform private.lead_log(aryan, t + interval '110 minutes', l.id, 'whatsapp', null, 'Sent the quote again and the documents list',
            '{}', jsonb_build_object('sent', jsonb_build_array('quote', 'documents_list')));

  -- Geeta Devi Sharma: Aryan spoke to her for four minutes from the dialpad and has not given the outcome
  -- yet: it waits on his Calls to log, and in Needs attention after half an hour.
  select * into l from public.leads where phones[1] = '9837010017' and form_answers->>'demo' = 'true';
  perform private.calls_sync(aryan, now(), jsonb_build_array(jsonb_build_object('device_id', 'demo-' || l.id || '-1',
            'phone', l.phones[1], 'direction', 'outgoing', 'started_at', now() - interval '44 minutes', 'seconds', 248,
            'sim', 'SIM 1', 'from_arka', false)));

  -- Ashok Kumar Rathore called Gaurav and nobody picked up: a missed call line, a call back on Gaurav's day
  -- and a missed_call push.
  select * into l from public.leads where phones[1] = '9837010016' and form_answers->>'demo' = 'true';
  perform private.calls_sync(gaurav, now(), jsonb_build_array(jsonb_build_object('device_id', 'demo-' || l.id || '-1',
            'phone', l.phones[1], 'direction', 'missed', 'started_at', now() - interval '55 minutes', 'seconds', 0,
            'sim', 'SIM 1', 'from_arka', false)));

  -- Sunita Chauhan asked again on WhatsApp: the repeat enquiry joins her lead, and Gaurav is told.
  select * into l from public.leads where phones[1] = '9837010002' and form_answers->>'demo' = 'true';
  perform private.lead_add_enquiry(anjali, now() - interval '15 minutes', l.id, 'whatsapp', '{}'::jsonb, 'Asked again about the subsidy');
end
$demo$;

-- What the demo made (the workflow prints this).
select (select count(*) from public.leads where form_answers->>'demo' = 'true') as leads,
       (select count(*) from public.jobs j join public.leads l on l.id = j.lead_id where l.form_answers->>'demo' = 'true') as jobs,
       (select count(*) from public.tasks t join public.leads l on l.id = t.lead_id where l.form_answers->>'demo' = 'true' and t.status = 'open') as open_lead_tasks,
       (select count(*) from public.service_tickets k join public.jobs j on j.id = k.job_id join public.leads l on l.id = j.lead_id
         where l.form_answers->>'demo' = 'true') as service_tickets;

-- Build 14: jobs and money
-- Step proof and the receipts ledger on the demo jobs (contract 4.3), made with the same functions:
--   * Brijesh Kumar Singh (Registration): the survey found the load short, so Won added the Load enhancement;
--     Akansha registered him on the portal, then Pankaj did it at the Torrent office, with the application
--     number, the fee receipt, the new sanctioned load and the new bill (Build 15: after the registration).
--   * Seema Khandelwal (Net meter): the DCR number, the installation details from both logins, Torrent's
--     survey, then the estimate paid with its receipt photo, number, amount and date (Build 15 order); the
--     bank's first loan disbursement came in and is verified.
--   * Ramesh Chandra Saxena (Booking): an advance by UPI, and a cash receipt entered twice, reversed.
--   * Rajendra Prasad Bhatt (Payment): the margin money by UPI, waiting for verification.
--   * Kamlesh Yadav (Installation): a variation, a raised structure the customer agreed to, due now.
--   * Vikram Malhotra (Service): the last payment sent twice, waiting as credit for a refund.
-- Every Won made a booking receipt for its booking amount, and Seema Khandelwal's margin money is a margin
-- receipt (section 2). Photos point at job-files paths; the files themselves are not in the demo.
do $demo$
declare
  pankaj  uuid := (select id from public.staff where name = 'Pankaj' and active);
  aryan   uuid := (select id from public.staff where name = 'Aryan' and active);
  gaurav  uuid := (select id from public.staff where name = 'Gaurav' and active);
  akansha uuid := (select id from public.staff where name = 'Akansha' and active);
  ceo     uuid := (select id from public.staff where name in ('Shravan', 'Shravan (CEO)') and active order by name limit 1);
  d0      date := private.local_day(now());
  j       public.jobs%rowtype;
  s       public.job_steps%rowtype;
  ps      public.payment_steps%rowtype;
  c       public.collections%rowtype;
begin
  -- 1. Brijesh Kumar Singh: registered on the portal, then the load enhancement with its proof
  select x.* into j from public.jobs x join public.leads l on l.id = x.lead_id
   where l.phones[1] = '9837010023' and l.form_answers->>'demo' = 'true';
  select * into s from public.job_steps where job_id = j.id and recipe_key = 'portal_register' and status = 'todo';
  if found then
    perform private.job_step_done(coalesce(akansha, ceo), now() - interval '2 days', s.id, null, null, null,
      jsonb_build_object('application_no', 'PMSG/UP/2026/104851'));
  end if;
  select * into s from public.job_steps where job_id = j.id and recipe_key = 'load_enhancement' and status = 'todo';
  if found then
    perform private.job_step_done(pankaj, now() - interval '5 hours', s.id, null, 'New load approved at the Torrent office', null,
      jsonb_build_object('application_no', 'TP/LE/2026/30723',
        'fee_receipt', jsonb_build_array(jsonb_build_object('path', j.id || '/steps/' || s.id || '/fee_receipt-1.jpg',
                                                            'at', now() - interval '9 days', 'lat', 27.1967, 'lng', 78.0079)),
        'new_load_kw', 5,
        'new_bill', jsonb_build_array(jsonb_build_object('path', j.id || '/steps/' || s.id || '/new_bill-1.jpg',
                                                         'at', now() - interval '6 hours', 'lat', 27.2160, 'lng', 77.9500))));
  end if;

  -- 2. Seema Khandelwal: the DCR number, the upload from both logins, Torrent's survey, then the estimate paid
  --    with its proof; and the bank's first disbursement
  select x.* into j from public.jobs x join public.leads l on l.id = x.lead_id
   where l.phones[1] = '9837010027' and l.form_answers->>'demo' = 'true';
  select * into s from public.job_steps where job_id = j.id and recipe_key = 'dcr_number' and status = 'todo';
  if found then
    perform private.job_step_done(coalesce(akansha, ceo), now() - interval '9 days', s.id, null, null, null,
      jsonb_build_object('dcr_no', '2026000002827683'));
  end if;
  select * into s from public.job_steps where job_id = j.id and recipe_key = 'portal_upload' and status = 'todo';
  if found then
    perform private.job_step_done(coalesce(akansha, ceo), now() - interval '8 days', s.id, null, null, null,
      jsonb_build_object('uploaded', jsonb_build_array('vendor_login', 'consumer_login')));
  end if;
  select * into s from public.job_steps where job_id = j.id and recipe_key = 'torrent_survey' and status = 'todo';
  if found then
    perform private.job_step_check(pankaj, now() - interval '1 day', s.id, 'done', 'Torrent surveyed the plant');
  end if;
  select * into s from public.job_steps where job_id = j.id and recipe_key = 'estimate_paid' and status = 'todo';
  if found then
    perform private.job_step_done(pankaj, now() - interval '3 hours', s.id, null, null, null,
      jsonb_build_object('receipt_photo', jsonb_build_array(jsonb_build_object('path', j.id || '/steps/' || s.id || '/receipt_photo-1.jpg',
                                                                               'at', now() - interval '1 day', 'lat', 27.1967, 'lng', 78.0079)),
        'estimate_no', 'EST/TP/26/1127', 'amount', 2950, 'paid_on', (d0 - 1)::text));
  end if;
  select * into ps from public.payment_steps where job_id = j.id and kind = 'bank_first';
  if found and ps.amount_paid < ps.amount_due then
    c := private.receipt_record(ceo, now() - interval '2 hours', j.id, ps.amount_due - ps.amount_paid, 'bank_transfer', 'loan_disbursement',
           'bank', jsonb_build_object('reference', 'UTR SBIN226110027', 'payer_name', 'SBI Khandari'), ps.id);
    perform private.collection_verify(ceo, now() - interval '1 hour', c.id);
  end if;

  -- 3. Ramesh Chandra Saxena: an advance, and a receipt entered twice, reversed with the reason
  select x.* into j from public.jobs x join public.leads l on l.id = x.lead_id
   where l.phones[1] = '9837010021' and l.form_answers->>'demo' = 'true';
  perform private.receipt_record(aryan, now() - interval '3 hours', j.id, 20000, 'upi', 'advance', 'customer',
            jsonb_build_object('reference', 'UPI 602177881201', 'payer_name', 'Ramesh Chandra Saxena'), null);
  c := private.receipt_record(aryan, now() - interval '150 minutes', j.id, 20000, 'cash', 'advance', 'customer',
         jsonb_build_object('receipt_path', j.id || '/money/receipt-' || to_char(now(), 'YYYYMMDD') || '.jpg', 'note', 'The advance'), null);
  perform private.receipt_reverse(ceo, now() - interval '2 hours', c.id, 'Entered twice: the advance came by UPI, not in cash');

  -- 4. Rajendra Prasad Bhatt: the margin money by UPI, not verified yet
  select x.* into j from public.jobs x join public.leads l on l.id = x.lead_id
   where l.phones[1] = '9837010025' and l.form_answers->>'demo' = 'true';
  select * into ps from public.payment_steps where job_id = j.id and kind = 'balance';
  if found and ps.amount_paid < ps.amount_due then
    perform private.receipt_record(aryan, now() - interval '4 hours', j.id, ps.amount_due - ps.amount_paid, 'upi', 'margin', 'customer',
              jsonb_build_object('reference', 'UPI 602588120044'), ps.id);
  end if;

  -- 5. Kamlesh Yadav: a raised structure over the water tank, agreed at installation
  select x.* into j from public.jobs x join public.leads l on l.id = x.lead_id
   where l.phones[1] = '9837010026' and l.form_answers->>'demo' = 'true';
  perform private.payment_variation_add(ceo, now() - interval '1 day', j.id, 12000, 'Raised structure 8x10 over the water tank', 'installation');

  -- 6. Vikram Malhotra: the last payment sent twice, a credit to refund
  select x.* into j from public.jobs x join public.leads l on l.id = x.lead_id
   where l.phones[1] = '9837010030' and l.form_answers->>'demo' = 'true';
  perform private.receipt_record(gaurav, now() - interval '2 days', j.id, 2500, 'upi', 'advance', 'customer',
            jsonb_build_object('reference', 'UPI 603011229001', 'note', 'Sent twice by mistake'), null);
end
$demo$;

-- Build 15: the job process of 12 and 13 Nov 2026 on the demo jobs, made with the same functions:
--   * Rajendra Prasad Bhatt (Payment, DVVNL, bank loan): the pre-check at SBI Kamla Nagar; Akansha's loan
--     application on JanSamarth and the bank file of 12 documents; the submission, given by Akansha to Gaurav
--     (already going to the branch) and done by him; the bank's approval a wait on the branch, checked by
--     Aryan yesterday: still waiting, the manager on leave; and a small issue the branch raised.
--   * Brijesh Kumar Singh (Registration): the agreement made after the load enhancement, so the stamp at the
--     Torrent office is Pankaj's now; Pankaj's trip there tomorrow takes it along with Seema Khandelwal's
--     meter check.
--   * Kamlesh Yadav (Installation): Rajkumar picked as the installation lead of this job.
do $demo15$
declare
  pankaj  uuid := (select id from public.staff where name = 'Pankaj' and active);
  aryan   uuid := (select id from public.staff where name = 'Aryan' and active);
  gaurav  uuid := (select id from public.staff where name = 'Gaurav' and active);
  akansha uuid := (select id from public.staff where name = 'Akansha' and active);
  saurav  uuid := (select id from public.staff where name = 'Rajkumar' and active);
  ceo     uuid := (select id from public.staff where name in ('Shravan', 'Shravan (CEO)') and active order by name limit 1);
  j       public.jobs%rowtype;
  s       public.job_steps%rowtype;
  t       uuid;
  v_tasks uuid[];
begin
  -- 1. Rajendra Prasad Bhatt: the loan file at the bank
  select x.* into j from public.jobs x join public.leads l on l.id = x.lead_id
   where l.phones[1] = '9837010025' and l.form_answers->>'demo' = 'true';
  -- the branch and the loan officer, as the executive learns them at the bank
  if found and (select l.branch from public.loans l where l.job_id = j.id) is null then
    perform private.loan_save(ceo, now() - interval '12 days', j.id, jsonb_build_object('branch', 'Kamla Nagar',
              'officer_name', 'Mr. Bhardwaj', 'officer_phone', '9837030001'));
  end if;
  select * into s from public.job_steps where job_id = j.id and recipe_key = 'jansamarth_apply' and status = 'todo';
  if found then
    perform private.job_step_done(coalesce(akansha, ceo), now() - interval '10 days', s.id, null, 'Digital approval letter received', null, '{}'::jsonb);
  end if;
  select * into s from public.job_steps where job_id = j.id and recipe_key = 'bank_file' and status = 'todo';
  if found then
    perform private.job_step_done(coalesce(akansha, ceo), now() - interval '8 days', s.id, null, null, null,
              jsonb_build_object('documents', (select jsonb_agg(i->>'key') from jsonb_array_elements(s.proof->0->'items') i)));
  end if;
  select * into s from public.job_steps where job_id = j.id and recipe_key = 'bank_file_submitted' and status = 'todo';
  if found then
    t := (select id from public.tasks where ref_table = 'job_steps' and ref_id = s.id and status = 'open');
    if t is not null and gaurav is not null and akansha is not null then
      perform private.task_give(akansha, now() - interval '8 days', t, gaurav, 'going_there', 'task');
    end if;
    perform private.job_step_done(coalesce(gaurav, ceo), now() - interval '7 days', s.id, null, 'Handed to the loan desk', null, '{}'::jsonb);
  end if;
  select * into s from public.job_steps where job_id = j.id and recipe_key = 'loan_sanctioned' and status = 'todo' and wait_since is not null;
  if found then
    perform private.job_step_check(coalesce(aryan, ceo), now() - interval '1 day', s.id, 'waiting', 'Branch manager on leave for two days',
              private.working_day_from(private.local_day(now()) + 2));
    perform private.issue_raise(coalesce(aryan, ceo), now() - interval '1 day', j.id, s.id, 'bank', 'co_applicant',
              'The branch wants the son added as co-applicant; the file keeps moving', '[]'::jsonb, null,
              private.working_day_from(private.local_day(now()) + 1), false);
  end if;

  -- 2. Brijesh Kumar Singh: the agreement made, its stamp on Pankaj's trip to the Torrent office on the next working day
  select x.* into j from public.jobs x join public.leads l on l.id = x.lead_id
   where l.phones[1] = '9837010023' and l.form_answers->>'demo' = 'true';
  select * into s from public.job_steps where job_id = j.id and recipe_key = 'agreement_made' and status = 'todo';
  if found then
    perform private.job_step_done(coalesce(akansha, ceo), now() - interval '3 hours', s.id, null, null, null, '{}'::jsonb);
  end if;
  select array_agg(o.task_id order by o.due_at) into v_tasks
    from private.outside_rows(now()) o join public.leads l on l.id = (select x.lead_id from public.jobs x where x.id = o.job_id)
   where o.place_key = 'torrent_office' and o.owner_id = pankaj and o.trip_id is null and l.form_answers->>'demo' = 'true';
  if pankaj is not null and coalesce(cardinality(v_tasks), 0) > 0 then
    perform private.trip_plan(pankaj, now() - interval '1 hour', pankaj, 'torrent_office',
              private.working_day_from(private.local_day(now()) + 1), v_tasks);
  end if;

  -- 3. Kamlesh Yadav: Rajkumar picked as this job's installation lead
  select x.* into j from public.jobs x join public.leads l on l.id = x.lead_id
   where l.phones[1] = '9837010026' and l.form_answers->>'demo' = 'true';
  if found and saurav is not null and ceo is not null then
    perform private.job_set_installation_lead(ceo, now() - interval '2 hours', j.id, saurav);
  end if;
end
$demo15$;

-- Build 18: the follow-up rules back as they were
update public.settings set value = jsonb_set(value, '{follow_ups,on}', to_jsonb(coalesce(nullif(current_setting('arka.follow_ups_on', true), ''), 'true')::boolean))
 where key = 'crm' and value ? 'follow_ups';

-- Build 18: the week's spot checks for Anjali (Connected calls and met visits of the last 7 days, picked at random),
-- once the rules are on again; with the rules off it picks none. The counts last: the workflow prints them.
select private.spot_checks_pick(now()) as spot_checks;
select (select count(*) from public.leads where form_answers->>'demo' = 'true') as leads,
       (select count(*) from public.jobs j join public.leads l on l.id = j.lead_id where l.form_answers->>'demo' = 'true') as jobs,
       (select count(*) from public.tasks t join public.leads l on l.id = t.lead_id where l.form_answers->>'demo' = 'true' and t.status = 'open') as open_lead_tasks,
       (select count(*) from public.service_tickets k join public.jobs j on j.id = k.job_id join public.leads l on l.id = j.lead_id
         where l.form_answers->>'demo' = 'true') as service_tickets,
       (select count(*) from public.spot_checks c join public.leads l on l.id = c.lead_id where l.form_answers->>'demo' = 'true' and c.done_at is null) as spot_checks;
