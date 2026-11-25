-- Build 16, finishing (request R41, 26 Nov): the follow-ups after a quote by the rating (docs/leads-visits-
-- quotes.md, section 2): Hot 1, 2, 4, 7 days; Warm as before (crm.cadences.proposal.days, 1, 3, 7, 15);
-- Cold 3, 10, then Nurture. The Hot and Cold days sit in Settings, Sales (crm.rating.hot_quote_days and
-- cold_quote_days, optional).

-- ============================================================ 1. the days, by the lead's rating
create or replace function private.quote_days(p_lead uuid) returns int[]
language sql stable security definer set search_path = public as $$
  select case (select rating from public.leads where id = p_lead)
    when 'hot' then private.int_list(private.crm()->'rating'->'hot_quote_days', '{1,2,4,7}')
    when 'cold' then private.int_list(private.crm()->'rating'->'cold_quote_days', '{3,10}')
    else private.int_list(private.crm()->'cadences'->'proposal'->'days', '{1,3,7,15}') end
$$;

-- ============================================================ 2. Settings take the two lists
create or replace function private.setting_spec(p_key text) returns jsonb
language sql immutable as $$
  select case when p_key = 'crm' then private.setting_spec_b15(p_key) || $j${
    "rating": {"t": "obj", "keys": {"bill_min": {"t": "num", "min": 0, "max": 1000000},
      "hot_decides_within_days": {"t": "int", "min": 1, "max": 365}, "hot_talk_within_days": {"t": "int", "min": 1, "max": 90},
      "cold_decides_after_days": {"t": "int", "min": 1, "max": 730}, "cold_no_answer_tries": {"t": "int", "min": 1, "max": 20},
      "cold_quiet_days": {"t": "int", "min": 1, "max": 365},
      "hot_quiet_minutes": {"t": "int", "min": 30, "max": 14400, "optional": true},
      "hot_quote_days": {"t": "days", "min": 1, "max": 90, "optional": true},
      "cold_quote_days": {"t": "days", "min": 1, "max": 90, "optional": true}}},
    "loan_precheck": {"t": "obj", "keys": {"max_age": {"t": "int", "min": 18, "max": 100}}}}$j$::jsonb || $j${"close_reasons": {"t": "map", "pattern": "^[a-z][a-z0-9_]{1,39}$", "val": {"t": "obj", "keys": {"group": {"t": "enum", "values": ["price", "competitor", "timing", "interest", "finance", "eligibility", "site", "contact", "our_side", "other"]}, "label": {"t": "text", "max": 80, "required": true}, "closes": {"t": "enum", "values": ["lost", "nurture", "disqualified", "pick"]}, "asks": {"t": "strings", "values": ["budget", "installer", "price", "why_bought", "until", "bank", "paper", "which", "what", "words"]}, "order": {"t": "int", "min": 0, "max": 9999}, "retired": {"t": "bool", "optional": true}}}}}$j$::jsonb
 || $j${"visit_code": {"t": "obj", "keys": {"on": {"t": "bool"}, "surveys": {"t": "bool"}}},
    "visit": {"t": "obj", "keys": {"wait_minutes": {"t": "int", "min": 5, "max": 60}, "reach_radius_m": {"t": "int", "min": 50, "max": 2000}}}}$j$::jsonb
 || $j${"location": {"t": "obj", "keys": {"far_km": {"t": "int", "min": 5, "max": 500}}},
    "whatsapp": {"t": "obj", "keys": {"intro": {"t": "text", "max": 1000, "required": true},
                 "bill_ask": {"t": "text", "max": 1000, "required": true}, "documents_list": {"t": "text", "max": 1000, "required": true},
                 "visit_confirm": {"t": "text", "max": 1000, "required": true}, "quote_follow_up": {"t": "text", "max": 1000, "required": true},
                 "nurture": {"t": "text", "max": 1000, "required": true}, "referral_ask": {"t": "text", "max": 1000, "required": true},
                 "location_ask": {"t": "text", "max": 1000, "optional": true}}}}$j$::jsonb
  else private.setting_spec_b15(p_key) end
$$;

-- ============================================================ 3. the first follow-up after the quote
create or replace function private.quote_went(p_by uuid, p_at timestamptz, p_quote uuid) returns void
language plpgsql security definer set search_path = public as $$
declare
  q      public.quotes%rowtype;
  v      public.leads%rowtype;
  v_days int[];
  v_task uuid;
begin
  update public.quotes set valid_until = private.local_day(coalesce(sent_at, p_at)) + coalesce((private.crm()->>'quote_valid_days')::int, 15)
   where id = p_quote returning * into q;
  perform private.lead_reopen(p_by, p_at, q.lead_id, 'a quote went');
  perform private.lead_to_stage(p_by, p_at, q.lead_id, 'quote_sent');
  if not exists (select 1 from public.requirement_lines l where l.lead_id = q.lead_id and l.active
                  and not exists (select 1 from public.quotes x where x.line_id = l.id and x.line_version = l.version
                                   and x.status in ('sent', 'booked'))) then
    update public.tasks set status = 'done', outcome = 'Every quote sent', done_by = p_by, done_at = p_at
     where lead_id = q.lead_id and kind = 'quote' and status = 'open';
  end if;
  select * into v from public.leads where id = q.lead_id;
  v_days := private.quote_days(q.lead_id);   -- Build 16: by the rating (solution, section 2)
  perform private.tasks_cancel(p_by, p_at, 'Replaced by the follow-ups after the quote', p_lead => v.id,
            p_kinds => array['first_call', 'understand_call', 'follow_up', 'whatsapp']);
  v_task := private.task_new(p_by, p_at, 'follow_up', 'Quote follow-up: ' || v.name,
              private.follow_up_on(private.local_day(p_at) + v_days[1]), null, p_lead => v.id,
              p_reason => 'Day ' || v_days[1] || ' after the quote' || coalesce(' ' || q.quote_no, ''));
  update public.tasks set cadence = 'proposal', cadence_step = 1, cadence_of = cardinality(v_days) where id = v_task;
end $$;

-- ============================================================ 4. the next ones, and Nurture for a Cold lead
create or replace function private.proposal_for(p_by uuid, p_at timestamptz, p_lead uuid, p_result text, p_task uuid,
  p_said text default null) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  c        jsonb := private.crm();
  cd       jsonb := coalesce(private.crm()->'cadences', '{}');
  l        public.leads%rowtype;
  t        public.tasks%rowtype;
  b        public.survey_bookings%rowtype;
  q        public.quotes%rowtype;
  v_today  date := private.local_day(p_at);
  v_owner  uuid := private.next_step_owner(p_by, p_lead);
  v_worker uuid;
  v_noans  boolean := coalesce(p_result in ('no_answer', 'busy', 'switched_off'), false);
  v_log    boolean := p_result is not null;
  v_status text;
  v_k      int;
  v_next   int;
  v_of     int;
  v_base   timestamptz;
  v_hours  int[];
  v_days   int[];
  v_want   timestamptz;
  v_at     timestamptz;
  v_day    date;
  v_valid  date;
  v_rounds int;
  v_qno    text;
  v_why    text;
  v_try    text := case when p_result is null then 'Next try' else private.call_word(p_result) || ': next try' end;
begin
  select * into l from public.leads where id = p_lead;
  if not found or l.status in ('lost', 'not_a_fit', 'won') then return '{}'::jsonb; end if;
  if p_task is not null then select * into t from public.tasks where id = p_task and lead_id = p_lead; end if;
  v_worker := coalesce(l.owner_id, l.telecaller_id, v_owner);
  v_status := l.status;

  if p_result = 'call_back' then
    return private.proposal('call', null, v_owner, t.cadence, t.cadence_step, t.cadence_of, 'Call back requested',
             'The customer asked to be called back: pick the time they gave');
  elsif p_result = 'wrong_number' then
    v_at := private.contact_time(p_lead, private.office_due(p_at, coalesce((c->>'first_task_minutes')::int, 60)), p_at, 'call', false, false);
    return private.proposal('call', v_at, v_owner, null, null, null, 'Find the right number',
             'Wrong number: find the right one from the enquiry, the second contact or the referrer');
  end if;

  -- Nurture: a WhatsApp a couple of days before the date, then a call on it. Reached, the lead goes back to
  -- its stage; no answer on or after the date, back to the cadence of its stage.
  if v_status = 'later' and coalesce(p_result, '') <> 'talked' then
    if l.revive_on is not null and (not v_noans or v_today < l.revive_on) then
      v_k := case when t.cadence = 'nurture' then t.cadence_step else 0 end;
      v_want := private.follow_up_on(l.revive_on - coalesce((cd->'nurture'->>'whatsapp_days_before')::int, 2));
      if v_k < 1 and not v_log and v_want > p_at + interval '10 minutes' then
        return private.proposal('whatsapp', private.contact_time(p_lead, v_want, p_at, 'whatsapp', false, false), v_owner,
                 'nurture', 1, 2, 'Nurture: WhatsApp 1 of 2',
                 'Nurture until ' || private.day_words(l.revive_on) || ': a short check-in before the call');
      end if;
      v_at := private.contact_time(p_lead, private.follow_up_on(l.revive_on), p_at, 'call', true, v_log);
      return private.proposal('call', v_at, v_owner, 'nurture', 2, 2, 'Nurture: call 2 of 2',
               case when v_log then v_try else 'The Nurture call' end || ' ' || private.when_words(v_at, p_at)
               || ', in office hours');
    end if;
    v_status := 'open';
  end if;

  -- Connected, with what the customer said (note 24)
  if p_result = 'talked' and p_said is not null then
    if p_said = 'wants_visit' then
      select * into b from public.survey_bookings where lead_id = p_lead and status in ('pencilled', 'confirmed')
       order by visit_at limit 1;
      if found then
        return private.proposal('site_visit', b.visit_at, coalesce(b.executive_id, v_owner), null, null, null, 'The survey visit',
                 'Wants a visit: the one ' || private.when_words(b.visit_at, p_at) || ' goes ahead');
      end if;
      return private.proposal('site_visit', null, v_owner, null, null, null, 'Book the site visit',
               'Wants a visit: book it while the customer is keen');
    elsif p_said = 'thinking' then
      v_at := private.contact_time(p_lead, private.follow_up_on(v_today + 2), p_at, 'call', true, v_log);
      return private.proposal('call', v_at, v_owner, null, null, null, 'Call again in 2 days',
               'Thinking it over: the next call ' || private.when_words(v_at, p_at) || ', in office hours');
    elsif p_said = 'call_later' then
      return private.proposal('call', null, v_owner, null, null, null, 'Call later',
               'The customer asked to be called later: pick the day they gave');
    elsif p_said = 'not_interested' then
      v_day := v_today + coalesce((cd->'speed_to_lead'->>'nurture_days')::int, 30);
      return jsonb_build_object('close', 'nurture', 'until', v_day,
               'why', 'Not interested for now: Nurture until ' || private.day_words(v_day) || ', or close it as Lost');
    end if;
  end if;

  -- Connected: the next step of the stage
  if p_result = 'talked' then
    if l.stage in ('new', 'contacted') then
      return private.proposal('site_visit', null, v_owner, null, null, null, 'Book the site visit',
               'Connected: book the survey visit while the customer is keen');
    elsif l.stage = 'survey_booked' then
      select * into b from public.survey_bookings where lead_id = p_lead and status in ('pencilled', 'confirmed')
       order by visit_at limit 1;
      if found then
        return private.proposal('site_visit', b.visit_at, coalesce(b.executive_id, v_owner), null, null, null, 'The survey visit',
                 'Connected: the visit ' || private.when_words(b.visit_at, p_at) || ' goes ahead');
      end if;
      return private.proposal('site_visit', null, v_owner, null, null, null, 'Book the site visit',
               'Connected: no visit is booked, book one');
    elsif l.stage = 'survey_done' then
      return private.quote_proposal(p_by, p_at, p_lead, 'Make the quote', 'Connected: the quote is next');
    end if;
  end if;

  if l.stage = 'new' then
    -- speed to lead: the first call within minutes, retries after 1 and 3 hours, then on day 1, 3 and 7
    v_hours := private.int_list(cd->'speed_to_lead'->'retry_hours', '{1,3}');
    v_days := private.int_list(cd->'speed_to_lead'->'days', '{1,3,7}');
    v_of := 1 + cardinality(v_hours) + cardinality(v_days);
    v_base := private.round_start(p_lead);
    v_k := case when t.cadence = 'speed_to_lead' then t.cadence_step
                else private.attempts_since(p_lead, v_base, true) + case when v_log then 1 else 0 end end;
    v_next := v_k + 1;
    if v_next > v_of then
      v_rounds := 1 + (select count(*)::int from public.timeline where lead_id = p_lead and kind = 'status'
                        and detail->>'status' = 'later' and detail->>'stage' = 'new');
      if v_rounds >= coalesce((cd->'speed_to_lead'->>'rounds')::int, 2) then
        return jsonb_build_object('close', 'lost', 'why', 'Not reachable: no answer in ' || v_of || ' tries, ' || v_rounds || ' rounds');
      end if;
      v_day := v_today + coalesce((cd->'speed_to_lead'->>'nurture_days')::int, 30);
      return jsonb_build_object('close', 'nurture', 'until', v_day,
               'why', 'Not reached in ' || v_of || ' tries: try again on ' || private.day_words(v_day));
    end if;
    v_want := case
      when v_next = 1 then private.office_due(v_base, coalesce((c->>'first_call_minutes')::int, 5))
      when v_next <= 1 + cardinality(v_hours) then v_base + make_interval(hours => v_hours[v_next - 1])
      else private.local_at(private.working_day_from(private.local_day(v_base) + v_days[v_next - 1 - cardinality(v_hours)]),
                            private.other_time(p_lead)) end;
    v_at := private.contact_time(p_lead, v_want, p_at, 'call', true, v_log);
    return private.proposal('call', v_at, v_owner, 'speed_to_lead', v_next, v_of, 'First contact, try ' || v_next || ' of ' || v_of,
             v_try || ' ' || private.when_words(v_at, p_at) || ', in office hours');

  elsif l.stage = 'contacted' then
    -- qualification: day 2, 5 and 10 after the first contact, until a survey is booked
    v_days := private.int_list(cd->'qualification'->'days', '{2,5,10}');
    v_of := cardinality(v_days);
    v_base := coalesce((select max(at) from public.timeline where lead_id = p_lead and kind = 'stage' and detail->>'to' = 'contacted'),
                       (select max(at) from public.timeline where lead_id = p_lead and kind = 'call' and result = 'talked'),
                       l.updated_at);
    v_k := case when t.cadence = 'qualification' then t.cadence_step
                else private.attempts_since(p_lead, v_base, true) + case when v_log then 1 else 0 end end;
    v_next := v_k + 1;
    if v_next > v_of then
      v_day := v_today + coalesce((cd->'speed_to_lead'->>'nurture_days')::int, 30);
      return jsonb_build_object('close', 'nurture', 'until', v_day,
               'why', 'No answer on ' || v_of || ' qualifying calls: try again on ' || private.day_words(v_day));
    end if;
    v_at := private.contact_time(p_lead, private.follow_up_on(private.local_day(v_base) + v_days[v_next]), p_at, 'call', true, v_log);
    return private.proposal('call', v_at, v_owner, 'qualification', v_next, v_of, 'Qualifying call ' || v_next || ' of ' || v_of,
             v_try || ' ' || private.when_words(v_at, p_at) || ', in office hours');

  elsif l.stage = 'survey_booked' then
    -- the visit confirmation: the call before the visit, once more after a few minutes, then the visit itself
    select * into b from public.survey_bookings where lead_id = p_lead and status in ('pencilled', 'confirmed')
     order by visit_at limit 1;
    if not found then
      return private.proposal('site_visit', null, v_owner, null, null, null, 'Book the site visit', 'No visit is booked: book one');
    end if;
    v_owner := coalesce(b.executive_id, v_owner);
    v_k := case when t.cadence = 'visit_confirmation' then t.cadence_step else case when v_log then 1 else 0 end end;
    v_next := v_k + 1;
    v_want := case v_next
      when 1 then b.visit_at - make_interval(mins => coalesce((cd->'visit_confirmation'->>'minutes_before')::int, 60))
      when 2 then p_at + make_interval(mins => coalesce((cd->'visit_confirmation'->>'retry_minutes')::int, 10)) end;
    if v_next > 2 or v_want >= b.visit_at then
      return private.proposal('site_visit', b.visit_at, v_owner, null, null, null, 'The survey visit',
               case when v_noans then 'No answer before the visit: go as booked, the visit outcome takes over'
                    else 'The visit ' || private.when_words(b.visit_at, p_at) || ' carries the lead' end);
    end if;
    v_at := greatest(v_want, p_at + interval '1 minute');
    v_at := case when v_next = 2 then v_at else private.contact_time(p_lead, v_at, p_at, 'call', false, false) end;
    return private.proposal('call', v_at, v_owner, 'visit_confirmation', v_next, 2, 'Confirm the visit, try ' || v_next || ' of 2',
             v_try || ' ' || private.when_words(v_at, p_at) || ', before the visit ' || private.when_words(b.visit_at, p_at));

  elsif l.stage = 'survey_done' then
    return private.quote_proposal(p_by, p_at, p_lead, 'Make the quote', 'Survey done: the quote is next');

  elsif l.stage = 'quote_sent' then
    -- the follow-ups after the quote by the rating (Hot 1, 2, 4, 7; Warm 1, 3, 7, 15; Cold 3, 10), while it
    -- is valid; then a re-quote, or Nurture for a Cold lead
    select * into q from public.quotes where lead_id = p_lead and status in ('sent', 'booked') order by version desc limit 1;
    if not found then
      return private.quote_proposal(p_by, p_at, p_lead, 'Make the quote', 'No quote is out yet: make it');
    end if;
    v_qno := coalesce(q.quote_no, 'Quote ' || q.version);
    v_valid := q.valid_until;
    if v_valid is not null and v_valid < v_today then
      return private.quote_proposal(p_by, p_at, p_lead, 'Re-quote', v_qno || ' expired on ' || private.day_words(v_valid) || ': re-quote');
    end if;
    v_days := private.quote_days(p_lead);   -- Build 16: by the rating (solution, section 2)
    v_of := cardinality(v_days);
    v_k := case when t.cadence = 'proposal' then t.cadence_step
                else private.attempts_since(p_lead, q.sent_at, false) + case when v_log then 1 else 0 end end;
    v_next := v_k + 1;
    v_day := case when v_next <= v_of then private.local_day(q.sent_at) + v_days[v_next] end;
    -- the customer's own decision date, ahead and while the quote holds, is the day to follow up
    if p_result = 'talked' and v_day is not null and l.decides_by > v_today and (v_valid is null or l.decides_by <= v_valid) then
      v_day := l.decides_by;
      v_why := 'Decides by ' || private.day_words(l.decides_by) || ': follow up that day';
    end if;
    -- Build 16: a Cold lead whose follow-ups after the quote are done goes to Nurture
    if v_day is null and l.rating = 'cold' then
      v_day := v_today + coalesce((cd->'speed_to_lead'->>'nurture_days')::int, 30);
      return jsonb_build_object('close', 'nurture', 'until', v_day,
               'why', 'Cold, the follow-ups after the quote are done: Nurture until ' || private.day_words(v_day) || ', or close it as Lost');
    end if;
    if v_day is null or (v_valid is not null and v_day > v_valid) then
      v_at := greatest(private.follow_up_on(coalesce(v_valid, v_today) + 1), private.office_time(p_at + interval '10 minutes'));
      return private.proposal('quote', v_at, v_worker, null, null, null, 'Re-quote',
               'Follow-ups done; ' || v_qno || case when v_valid is not null then ' holds until ' || private.day_words(v_valid) else '' end
               || ': re-quote after it');
    end if;
    v_at := private.contact_time(p_lead, private.follow_up_on(v_day), p_at, 'call', true, v_log);
    return private.proposal('call', v_at, v_owner, 'proposal', v_next, v_of, 'Follow-up ' || v_next || ' of ' || v_of || ' after the quote',
             coalesce(v_why, case when p_result = 'talked' then 'Connected: the next follow-up' else v_try end
                             || ' ' || private.when_words(v_at, p_at) || ', in office hours'));
  end if;
  return '{}'::jsonb;
end $$;

-- ============================================================ 5. grants
revoke execute on function private.quote_days(uuid) from public, anon, authenticated;
revoke execute on function private.setting_spec(text) from public, anon, authenticated;
revoke execute on function private.quote_went(uuid, timestamptz, uuid) from public, anon, authenticated;
revoke execute on function private.proposal_for(uuid, timestamptz, uuid, text, uuid, text) from public, anon, authenticated;
