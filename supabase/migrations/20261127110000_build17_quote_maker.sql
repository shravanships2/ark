-- Build 17, pieces Q1 and Q3 (request R54, 26 Nov): the quote maker (docs/leads-visits-quotes.md, section 20 as
-- changed by request R53; docs/build-17.md).
-- One option of the customer's quote file is one requirement line, holding both halves of the quote: what he wants
-- (the parts, as a copy of what was picked) and the price and terms. The old part columns stay filled from the
-- parts, so the screens of Build 16 and old phones read the same line. A quote that goes out is a quotes row, a
-- copy of its line at that moment, numbered STG/Q/26-27/0124, then -B for the second option and Rev 2 for a sent
-- quote that changed. The customer's quote file takes its number at the first save on the lead, from one counter
-- a financial year. Who makes the quote, and by when: his own quote today 7 pm until 5 pm, then tomorrow 12 pm, or
-- his pick; the office's in 24 hours (the same time the next working day), urgent 6 or 2 office hours.

-- ============================================================ 1. the columns
alter table public.requirement_lines
  add column if not exists letter   text check (letter ~ '^[B-Z]$'),            -- null: the first option (A)
  add column if not exists parts    jsonb not null default '{}' check (jsonb_typeof(parts) = 'object'),
  add column if not exists kit_id   uuid references public.quote_kits (id) on delete set null,
  add column if not exists price    numeric check (price >= 0),                -- typed for now, before the discount
  add column if not exists discount numeric check (discount >= 0),
  add column if not exists terms    jsonb not null default '{}' check (jsonb_typeof(terms) = 'object'),
  add column if not exists pdf_kind text check (pdf_kind in ('short', 'full')),  -- null: Settings, Quote Maker
  add column if not exists asked    text;                                       -- what the customer asked to change

-- The options of each lead take their letters in the order they were made: the first has none.
with x as (select id, row_number() over (partition by lead_id order by made_at, id) as n from public.requirement_lines)
update public.requirement_lines l set letter = case when x.n = 1 then null when x.n <= 26 then chr(64 + x.n::int) end
  from x where x.id = l.id and l.letter is null and x.n > 1;
create unique index if not exists requirement_lines_letter on public.requirement_lines (lead_id, coalesce(letter, 'A'));

alter table public.leads add column if not exists quote_file_no text;
create unique index if not exists leads_quote_file_no on public.leads (quote_file_no) where quote_file_no is not null;

alter table public.quotes
  add column if not exists parts    jsonb,
  add column if not exists terms    jsonb,
  add column if not exists pdf_kind text check (pdf_kind in ('short', 'full'));

alter table public.quote_requests
  add column if not exists line_id   uuid references public.requirement_lines (id) on delete set null,
  add column if not exists due_hours int check (due_hours between 1 and 240);

-- One running number a financial year ('26-27'), for the customers' quote files. Only the functions read it.
create table if not exists public.quote_counters (
  fy   text primary key check (fy ~ '^[0-9]{2}-[0-9]{2}$'),
  last int not null check (last >= 0)
);
alter table public.quote_counters enable row level security;
revoke all on public.quote_counters from anon, authenticated;
grant select on public.quote_counters to authenticated;
create policy quote_counters_read on public.quote_counters for select to authenticated
  using (public.has_right('settings.edit') or public.has_right('view.all'));

do $do$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'requirement_lines') then
    alter publication supabase_realtime add table public.requirement_lines;
  end if;
end
$do$;

-- ============================================================ 2. Settings: Quote Maker (key quote) and the due times (crm.quote_due)
insert into public.settings (key, value) values ('quote', $j${
  "numbers": {"prefix": "STG/Q", "digits": 4, "next_fy": "26-27", "next": 101},
  "pdf": "short",
  "earthing": {"rod": "copper", "length_m": 2, "pits": 3},
  "payments": {"booking": 35, "dispatch": 50, "after": 15},
  "loan": {"bank": 70, "own": 30},
  "subsidy": {"central_1kw": 30000, "central_2kw": 60000, "central_3kw": 78000, "state_1kw": 15000, "state_2kw": 30000},
  "generation": {"per_kwp_year": 1533},
  "office_above_kw": 10,
  "words": {},
  "messages": {
    "new": "*Namaste {name} ji* 🌞\n\n🚨 *Exciting Update: Your Quotation is Ready* 🙌🏻\n\nYour solar future is taking shape!\n\nOur expert, {staff}, will walk you through the plan, answer your questions, and tailor the details to your home and savings.\n\nYay! The next step towards energy freedom is just a call away. 🚀",
    "revised": "*Namaste {name} ji* 🌞\n\nYour revised quotation {quote_no} is ready. What changed: {changes}.\n\n{staff} will walk you through it. Call or WhatsApp {staff_phone} anytime.",
    "again": "*Namaste {name} ji* 🌞\n\nHere is your quotation {quote_no} again, now valid until {valid_until}.\n\n{staff} is a call away: {staff_phone}.",
    "option": "*Namaste {name} ji* 🌞\n\nHere is one more option for you: {size} {type}, quotation {quote_no}. You pay {pay}, and after the subsidy your net cost is {net}.\n\nCompare it with the quote you have, and {staff} will help you choose: {staff_phone}."
  }
}$j$::jsonb) on conflict (key) do nothing;

update public.settings set value = value || '{"quote_due": {"own_today": "19:00", "own_switch": "17:00", "own_tomorrow": "12:00",
  "office_hours": 24, "urgent_hours": [2, 6]}}'::jsonb
 where key = 'crm' and not (value ? 'quote_due');

alter function private.setting_spec(text) rename to setting_spec_b16;
create or replace function private.setting_spec(p_key text) returns jsonb
language sql immutable as $$
  select case
    when p_key = 'quote' then $j${
      "numbers": {"t": "obj", "keys": {"prefix": {"t": "text", "max": 20, "required": true}, "digits": {"t": "int", "min": 3, "max": 6},
                  "next_fy": {"t": "text", "max": 5}, "next": {"t": "int", "min": 1, "max": 999999}}},
      "pdf": {"t": "enum", "values": ["short", "full"]},
      "earthing": {"t": "obj", "keys": {"rod": {"t": "enum", "values": ["gi", "copper"]}, "length_m": {"t": "num", "min": 1, "max": 6},
                   "pits": {"t": "int", "min": 1, "max": 10}}},
      "payments": {"t": "obj", "sum": 100, "keys": {"booking": {"t": "int", "min": 0, "max": 100}, "dispatch": {"t": "int", "min": 0, "max": 100},
                   "after": {"t": "int", "min": 0, "max": 100}}},
      "loan": {"t": "obj", "sum": 100, "keys": {"bank": {"t": "int", "min": 0, "max": 100}, "own": {"t": "int", "min": 0, "max": 100}}},
      "subsidy": {"t": "obj", "keys": {"central_1kw": {"t": "int", "min": 0, "max": 500000}, "central_2kw": {"t": "int", "min": 0, "max": 500000},
                  "central_3kw": {"t": "int", "min": 0, "max": 500000}, "state_1kw": {"t": "int", "min": 0, "max": 500000},
                  "state_2kw": {"t": "int", "min": 0, "max": 500000}}},
      "generation": {"t": "obj", "keys": {"per_kwp_year": {"t": "int", "min": 800, "max": 2500}}},
      "office_above_kw": {"t": "num", "min": 1, "max": 1000},
      "words": {"t": "map", "pattern": "^[a-z][a-z0-9_]{1,39}$", "val": {"t": "text", "max": 400}},
      "messages": {"t": "obj", "keys": {"new": {"t": "text", "max": 2000, "required": true}, "revised": {"t": "text", "max": 2000, "required": true},
                   "again": {"t": "text", "max": 2000, "required": true}, "option": {"t": "text", "max": 2000, "optional": true}}}}$j$::jsonb
    when p_key = 'crm' then private.setting_spec_b16(p_key) || $j${
      "quote_due": {"t": "obj", "keys": {"own_today": {"t": "time"}, "own_switch": {"t": "time"}, "own_tomorrow": {"t": "time"},
                    "office_hours": {"t": "int", "min": 1, "max": 240}, "urgent_hours": {"t": "days", "min": 1, "max": 23}}}}$j$::jsonb
    else private.setting_spec_b16(p_key) end
$$;

create or replace function private.quote_settings() returns jsonb
language sql stable set search_path = public as $$
  select coalesce((select value from public.settings where key = 'quote'), '{}'::jsonb)
$$;

-- ============================================================ 3. the due times (request R53)
-- His own quote: today at own_today (7 pm) until own_switch (5 pm), after that the next working day at own_tomorrow
-- (12 pm). It is also the default of every quote task (quote_task, a re-quote).
create or replace function private.quote_due(p_at timestamptz) returns timestamptz
language sql stable set search_path = public as $$
  select case when p_at < private.local_at(private.local_day(p_at), coalesce((d->>'own_switch')::time, '17:00'))
              then private.local_at(private.local_day(p_at), coalesce((d->>'own_today')::time, (private.crm()->>'quote_due_time')::time, '19:00'))
              else private.local_at(private.working_day_from(private.local_day(p_at) + 1), coalesce((d->>'own_tomorrow')::time, '12:00')) end
    from (select coalesce(private.crm()->'quote_due', '{}'::jsonb) as d) s
$$;

-- The office's quote, p_hours from now: whole days (24, 48) land at the same time on the next working day; fewer
-- hours count office hours only (Settings: 10 am to 7 pm), so 2 hours at 6:30 pm is 11:30 am the next working day.
create or replace function private.quote_office_due(p_at timestamptz, p_hours int default null) returns timestamptz
language plpgsql stable set search_path = public as $$
declare
  v_hours int := coalesce(p_hours, (private.crm()->'quote_due'->>'office_hours')::int, 24);
  v_day   date := private.local_day(p_at);
  v_time  time := (p_at at time zone 'Asia/Kolkata')::time;
  i       int;
begin
  if v_hours % 24 = 0 then
    for i in 1 .. v_hours / 24 loop
      v_day := private.working_day_from(v_day + 1);
    end loop;
    return private.local_at(v_day, v_time);
  end if;
  return private.office_add(p_at, v_hours * 60);
end $$;

-- The quote desk's due time without a choice: 24 hours (was 7 pm or noon, Build 16).
create or replace function private.quote_request_due(p_at timestamptz) returns timestamptz
language sql stable set search_path = public as $$
  select private.quote_office_due(p_at, null)
$$;

-- The due times the choices give now, for the tiles of End the meeting and Finish later ("24 hours: Fri 4:31
-- pm"): today (while it is before own_today), tomorrow (the next working day at own_tomorrow), his default, and
-- the office's for its hours, the longest first.
create or replace function public.quote_due_times() returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'today', case when now() < private.local_at(private.local_day(now()), coalesce((d->>'own_today')::time, '19:00'))
                  then private.local_at(private.local_day(now()), coalesce((d->>'own_today')::time, '19:00')) end,
    'tomorrow', private.local_at(private.working_day_from(private.local_day(now()) + 1), coalesce((d->>'own_tomorrow')::time, '12:00')),
    'own_default', private.quote_due(now()),
    'office', (select jsonb_agg(jsonb_build_object('hours', h, 'at', private.quote_office_due(now(), h)) order by h desc)
                 from (select distinct h from unnest(array[coalesce((d->>'office_hours')::int, 24)]
                       || coalesce((select array_agg((x #>> '{}')::int) from jsonb_array_elements(d->'urgent_hours') x), array[2, 6])) h) u))
    from (select coalesce(private.crm()->'quote_due', '{}'::jsonb) as d) s
$$;

-- ============================================================ 4. the quote file and its numbers
create or replace function private.fy_of(p_day date) returns text
language sql immutable as $$
  select to_char(make_date(y, 1, 1), 'YY') || '-' || to_char(make_date(y + 1, 1, 1), 'YY')
    from (select extract(year from p_day)::int - case when extract(month from p_day) < 4 then 1 else 0 end as y) x
$$;

-- The lead's quote file number, given once at the first save (STG/Q/26-27/0124): the counter of the financial
-- year, starting at Settings' next number in its year, so Arka starts above Quote Maker's last one.
create or replace function private.quote_file_for(p_lead uuid, p_at timestamptz) returns text
language plpgsql security definer set search_path = public as $$
declare
  n      jsonb := coalesce(private.quote_settings()->'numbers', '{}');
  v_no   text;
  v_fy   text := private.fy_of(private.local_day(p_at));
  v_from int := case when n->>'next_fy' = v_fy then greatest(coalesce((n->>'next')::int, 1), 1) else 1 end;
  v_n    int;
begin
  select quote_file_no into v_no from public.leads where id = p_lead for update;
  if v_no is not null then return v_no; end if;
  insert into public.quote_counters as c (fy, last) values (v_fy, v_from)
  on conflict (fy) do update set last = greatest(c.last, v_from - 1) + 1
  returning last into v_n;
  v_no := coalesce(nullif(btrim(n->>'prefix'), ''), 'STG/Q') || '/' || v_fy || '/'
          || lpad(v_n::text, greatest(coalesce((n->>'digits')::int, 4), length(v_n::text)), '0');
  update public.leads set quote_file_no = v_no where id = p_lead;
  return v_no;
end $$;

-- A quote's number: the file, the option's letter after a hyphen, and Rev n for a changed sent quote.
create or replace function private.quote_no_for(p_file text, p_letter text, p_revision int) returns text
language sql immutable as $$
  select p_file || coalesce('-' || p_letter, '') || case when coalesce(p_revision, 1) > 1 then ' Rev ' || p_revision else '' end
$$;

-- The old part columns, from the parts of the quote screen, so the requirement of Build 16 reads the same line.
create or replace function private.parts_columns(p jsonb, p_type text) returns jsonb
language sql immutable as $$
  select jsonb_build_object(
    'panel_brand', coalesce(p->'panel'->>'brand', p->'panel'->>'text'),
    'panel_watt', coalesce(p->'panel'->>'watt', case when (p->'panel'->>'typed')::boolean then p->'panel'->>'text' end),
    'panel_cell', case when p->'panel'->>'cell' in ('mono_perc', 'topcon') then p->'panel'->>'cell' end,
    'panel_module', case when (p->'panel'->>'bifacial')::boolean then 'glass_glass_bifacial' end,
    'panel_dcr', (p->'panel'->>'dcr')::boolean,
    'panel_count', (p->'panel'->>'count')::int,
    'panel_in_list', case when p ? 'panel' then not coalesce((p->'panel'->>'typed')::boolean, false) end,
    'inverter_brand', coalesce(p->'inverter'->>'brand', p->'inverter'->>'text'),
    'inverter_model', p->'inverter'->>'label',
    'inverter_kw', (p->'inverter'->>'kw')::numeric,
    'inverter_type', case p->'inverter'->>'type' when 'on_grid' then 'on_grid_string' when 'hybrid' then 'hybrid' when 'micro' then 'micro' end,
    'inverter_in_list', case when p ? 'inverter' then not coalesce((p->'inverter'->>'typed')::boolean, false) end,
    'structure_material', case p->'structure'->>'material' when 'hdg' then 'hdg' when 'zam' then 'zam' when 'pregi' then 'gi' end,
    'structure_mounting', case when p->'structure'->>'mounting' in ('standard', 'elevated') then p->'structure'->>'mounting' end,
    'structure_height', case when p->'structure'->>'height' in ('4x6', '6x8', '8x10', 'custom') then p->'structure'->>'height' end)
  || case when p_type in ('hybrid', 'off_grid') then jsonb_build_object(
    'battery_brand', coalesce(p->'battery'->>'brand', p->'battery'->>'text'),
    'battery_model', p->'battery'->>'label',
    'battery_type', case p->'battery'->>'chem' when 'lithium' then 'lfp' when 'lead_acid' then 'tubular' end,
    'battery_kwh', round((p->'battery'->>'kwh')::numeric * coalesce((p->'battery'->>'count')::numeric, 1), 2),
    'battery_in_list', case when p ? 'battery' then not coalesce((p->'battery'->>'typed')::boolean, false) end)
  else '{}'::jsonb end
$$;

-- ============================================================ 5. saving an option (both halves)
-- As before (Build 15), with the quote screen's keys: parts (the old part columns follow from it, unless sent
-- too), kit_id, price, discount, terms, pdf_kind, asked. A new line takes the next letter of the lead; the lead
-- takes its quote file number at the first save. data.copy_of names the option a new one starts from.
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
    'notes', 'site_check_id',
    'parts', 'kit_id', 'price', 'discount', 'terms', 'pdf_kind', 'asked'];
  v       public.leads%rowtype := private.lead_for_work(p_by, p_lead);
  r       public.requirement_lines%rowtype;
  c       public.requirement_lines%rowtype;
  v_in    jsonb;
  v_old   jsonb;
  v_diff  jsonb;
  v_new   boolean := p_line is null;
  v_let   text;
begin
  perform private.need(p_how in ('call', 'visit', 'whatsapp', 'office'), 'invalid_value');
  select coalesce(jsonb_object_agg(key, value), '{}') into v_in from jsonb_each(coalesce(p_data, '{}')) where key = any (v_keys);
  perform private.need(not (v_in ? 'parts') or jsonb_typeof(v_in->'parts') = 'object', 'invalid_value');
  perform private.need(not (v_in ? 'terms') or jsonb_typeof(v_in->'terms') = 'object', 'invalid_value');
  if v_in ? 'parts' then
    v_in := (select coalesce(jsonb_object_agg(key, value), '{}') from jsonb_each(
               private.parts_columns(v_in->'parts', coalesce(v_in->>'system_type', (select system_type from public.requirement_lines where id = p_line))))
             where not (v_in ? key)) || v_in;
  end if;
  if v_new then
    v_let := (select case when count(*) = 0 then null when max(coalesce(letter, 'A')) < 'Z' then chr(ascii(max(coalesce(letter, 'A'))) + 1) end
                from public.requirement_lines where lead_id = p_lead);
    perform private.need(v_let is not null or not exists (select 1 from public.requirement_lines where lead_id = p_lead), 'invalid_value');
    if (p_data->>'copy_of') is not null then
      select * into c from public.requirement_lines where id = (p_data->>'copy_of')::uuid and lead_id = p_lead;
      if not found then raise exception 'not_found'; end if;
      v_in := (select coalesce(jsonb_object_agg(key, value), '{}') from jsonb_each(to_jsonb(c))
                where key = any (v_keys) and key not in ('active', 'site_check_id', 'price', 'discount')) || v_in;
    end if;
    insert into public.requirement_lines (lead_id, name, basis, made_by, made_how, made_at, updated_by, updated_at, discom,
                                          roof_type, sanctioned_kw, phase, monthly_units, monthly_bill, pay_way, loan_bank, decides_by, letter)
    values (p_lead, 'New line', 'before_survey', p_by, p_how, p_at, p_by, p_at, v.discom, v.roof_type, v.sanctioned_kw, v.phase,
            v.monthly_units, v.monthly_bill, case when v.pay_way in ('own_funds', 'bank_loan') then v.pay_way end, v.loan_bank,
            v.decides_by, v_let)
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
  perform private.need(coalesce((v_in->>'discount')::numeric, 0) = 0 or private.can(p_by, 'discount.unlimited')
                       or (v_in->>'discount')::numeric <= private.discount_limit(p_by), 'discount_over_limit');
  execute format('update public.requirement_lines l set (%s) = (select %s from jsonb_populate_record(l, $1) x) where l.id = $2',
                 array_to_string(v_keys, ', '), (select string_agg('x.' || k, ', ') from unnest(v_keys) k))
    using v_in, r.id;
  select * into r from public.requirement_lines where id = r.id;
  select coalesce(jsonb_object_agg(key, jsonb_build_array(o.value, n.value)), '{}') into v_diff
    from jsonb_each(v_old) o join jsonb_each(to_jsonb(r)) n using (key)
   where o.value is distinct from n.value and key = any (v_keys);
  perform private.quote_file_for(p_lead, p_at);
  -- Short or Full alone is how the quote is printed, not a change of the option: no new version, so a sent quote
  -- stays the same quote (Send again), not Rev 2
  if not v_new and (v_diff - 'pdf_kind') = '{}' and nullif(btrim(p_data->>'name'), '') is null then return r; end if;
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
  -- a change of the price or terms alone is not a change of what the customer wants: no log line for it
  if v_new or exists (select 1 from jsonb_object_keys(v_diff) k where k not in ('price', 'discount', 'terms', 'pdf_kind')) then
    perform private.log_event(p_by, p_at, 'requirement', case when v_new then 'Requirement added by ' else 'Requirement updated by ' end
              || private.staff_name(p_by) || ': ' || r.name, p_lead => p_lead, p_ref_table => 'requirement_lines', p_ref_id => r.id,
              p_detail => jsonb_build_object('version', r.version, 'changes', v_diff - 'parts' - 'terms', 'how', p_how));
  end if;
  -- a sent quote of this line is out of date: the quote task comes back as Revise the quote
  if not v_new and exists (select 1 from public.quotes where line_id = r.id and line_version < r.version and status = 'sent'
                            and state = 'current') then
    perform private.quote_revise_task(p_by, p_at, p_lead, 'Requirement changed: '
              || coalesce((select string_agg(replace(k, '_', ' '), ', ' order by k) from jsonb_object_keys(v_diff - 'parts' - 'terms') k), 'its name'), false);
  end if;
  perform private.quote_progress_refresh(p_lead, p_at);
  return r;
end $$;

-- ============================================================ 6. a quote that goes out: its number and its copy
-- What changed from one quote of an option to its revision, for the message and for the file: "HDG to ZAM;
-- ₹2,95,000 to ₹3,02,000". A quote made before Build 17 keeps Build 15's words.
create or replace function private.part_words(p jsonb, p_part text) returns text
language sql immutable as $$
  select case p_part
    when 'panel' then nullif(concat_ws(' ', coalesce(p->'panel'->>'brand', p->'panel'->>'text'),
                        case when p->'panel'->>'watt' is not null then (p->'panel'->>'watt') || ' W' end), '')
                      || coalesce(' x ' || (p->'panel'->>'count'), '')
    when 'inverter' then nullif(concat_ws(' ', coalesce(p->'inverter'->>'brand', p->'inverter'->>'text'),
                           case when p->'inverter'->>'kw' is not null then trim_scale((p->'inverter'->>'kw')::numeric)::text || ' kW' end), '')
    when 'battery' then nullif(concat_ws(' ', coalesce(p->'battery'->>'brand', p->'battery'->>'text'),
                          case when p->'battery'->>'kwh' is not null then trim_scale(round((p->'battery'->>'kwh')::numeric
                            * coalesce((p->'battery'->>'count')::numeric, 1), 2))::text || ' kWh' end), '')
    when 'structure' then coalesce(case p->'structure'->>'material' when 'zam' then 'ZAM' when 'hdg' then 'HDG' when 'pregi' then 'Pre-GI'
                                                                 when 'alu' then 'aluminium rails' end, p->'structure'->>'text')
    when 'earthing' then nullif(concat_ws(' ', p->'earthing'->>'pits',
                           case p->'earthing'->>'rod' when 'copper' then 'copper bonded' when 'gi' then 'GI' end, 'pits'), 'pits')
  end
$$;

create or replace function private.quote_changes_b17(p_old uuid, p_new uuid) returns text
language plpgsql stable security definer set search_path = public as $$
declare
  a     public.quotes%rowtype;
  b     public.quotes%rowtype;
  v     text[] := '{}';
  v_t1  text;
  v_t2  text;
  k     text;
begin
  select * into a from public.quotes where id = p_old;
  select * into b from public.quotes where id = p_new;
  if a.parts is null or b.parts is null then return private.quote_changes(p_old, p_new); end if;
  if a.system_kw is distinct from b.system_kw then
    v := v || (trim_scale(a.system_kw)::text || ' kW to ' || trim_scale(b.system_kw)::text || ' kW');
  end if;
  v_t1 := (select x.data->>'system_type' from public.requirement_versions x where x.line_id = a.line_id and x.version = a.line_version);
  v_t2 := (select x.data->>'system_type' from public.requirement_versions x where x.line_id = b.line_id and x.version = b.line_version);
  if v_t1 is distinct from v_t2 and v_t1 is not null and v_t2 is not null then
    v := v || (private.system_word(v_t1) || ' to ' || private.system_word(v_t2));
  end if;
  foreach k in array array['panel', 'inverter', 'battery', 'structure', 'earthing'] loop
    if private.part_words(a.parts, k) is distinct from private.part_words(b.parts, k) then
      v := v || (coalesce(private.part_words(a.parts, k), 'no ' || k) || ' to ' || coalesce(private.part_words(b.parts, k), 'no ' || k));
    end if;
  end loop;
  if a.net_cost is distinct from b.net_cost then v := v || (private.inr(a.net_cost) || ' to ' || private.inr(b.net_cost)); end if;
  return case when cardinality(v) = 0 then 'no change' else array_to_string(v, '; ') end;
end $$;

-- The quote of an option, ready for its PDF: checked (quote_incomplete, with what is missing in its detail), then
-- numbered and copied from the line. A draft never sent is simply changed; a sent quote whose line has not changed
-- is given back as it is (Send again); a sent quote whose line changed goes out as the next revision (Rev 2), the
-- old one Replaced, with what changed worked out. Marking it sent is quote_mark_sent, as before.
create or replace function private.quote_issue(p_by uuid, p_at timestamptz, p_line uuid, p_data jsonb default '{}')
returns public.quotes
language plpgsql security definer set search_path = public as $$
declare
  l      public.requirement_lines%rowtype;
  q      public.quotes%rowtype;
  n      public.quotes%rowtype;
  d      jsonb := coalesce(p_data, '{}');
  v_miss text[] := '{}';
  v_file text;
  v_rev  int := 1;
  v_net  numeric;
  v_kit  text;
begin
  select * into l from public.requirement_lines where id = p_line for update;
  if not found then raise exception 'not_found'; end if;
  perform private.lead_for_work(p_by, l.lead_id);
  perform private.need(l.active, 'invalid_value');
  if l.system_kw is null then v_miss := v_miss || 'size'::text; end if;
  if l.system_type is null then v_miss := v_miss || 'type'::text; end if;
  if jsonb_typeof(l.parts->'panel') is distinct from 'object' or coalesce((l.parts->'panel'->>'count')::int, 0) <= 0 then
    v_miss := v_miss || 'panels'::text;
  end if;
  if jsonb_typeof(l.parts->'inverter') is distinct from 'object' then v_miss := v_miss || 'inverter'::text; end if;
  if l.system_type = 'hybrid' and jsonb_typeof(l.parts->'battery') is distinct from 'object' then v_miss := v_miss || 'battery'::text; end if;
  if coalesce(l.price, 0) <= 0 then v_miss := v_miss || 'price'::text; end if;
  if cardinality(v_miss) > 0 then raise exception 'quote_incomplete' using detail = array_to_string(v_miss, ','); end if;
  perform private.need(coalesce(l.discount, 0) <= l.price, 'invalid_value');
  perform private.need(coalesce(l.discount, 0) = 0 or private.can(p_by, 'discount.unlimited') or l.discount <= private.discount_limit(p_by),
                       'discount_over_limit');
  v_file := private.quote_file_for(l.lead_id, p_at);
  v_net := l.price - coalesce(l.discount, 0);
  v_kit := (select name from public.quote_kits where id = l.kit_id);
  select * into q from public.quotes where line_id = l.id and state = 'current' order by version desc limit 1 for update;
  if found and q.status = 'not_sent' then
    update public.quotes set line_version = l.version, parts = l.parts, terms = l.terms, pdf_kind = l.pdf_kind, system_kw = l.system_kw,
           kit = coalesce(v_kit, kit), price = l.price, discount = coalesce(l.discount, 0),
           discount_by = case when coalesce(l.discount, 0) > 0 then p_by end, net_cost = v_net, requirement_changed = false,
           note = coalesce(nullif(btrim(d->>'note'), ''), note)
     where id = q.id returning * into q;
    perform private.quote_progress_refresh(l.lead_id, p_at);
    return q;
  end if;
  if found and q.status in ('sent', 'booked') and q.line_version = l.version then
    return q;
  end if;
  if found then v_rev := q.revision + 1; end if;
  insert into public.quotes (lead_id, line_id, line_version, version, quote_no, status, is_estimate, system_kw, kit, price, discount,
                             discount_by, net_cost, note, made_by, made_at, option, revision, replaces, state, parts, terms, pdf_kind)
  values (l.lead_id, l.id, l.version, (select coalesce(max(version), 0) + 1 from public.quotes where lead_id = l.lead_id),
          private.quote_no_for(v_file, l.letter, v_rev), 'not_sent', not exists (select 1 from public.surveys where lead_id = l.lead_id),
          l.system_kw, v_kit, l.price, coalesce(l.discount, 0), case when coalesce(l.discount, 0) > 0 then p_by end, v_net,
          nullif(btrim(d->>'note'), ''), p_by, p_at, l.letter, v_rev, q.id, 'current', l.parts, l.terms, l.pdf_kind)
  returning * into n;
  if q.id is not null then
    update public.quotes set state = 'replaced' where id = q.id;
    update public.quotes set changes = private.quote_changes_b17(q.id, n.id) where id = n.id returning * into n;
  end if;
  perform private.log_event(p_by, p_at, 'quote', 'Quote ' || n.quote_no || case when n.is_estimate then ' (estimate)' else '' end
            || ' made by ' || private.staff_name(p_by) || ': ' || l.name || coalesce(', ' || private.inr(n.net_cost), '')
            || coalesce(' (' || n.changes || ')', ''),
            p_lead => l.lead_id, p_ref_table => 'quotes', p_ref_id => n.id,
            p_detail => jsonb_strip_nulls(jsonb_build_object('action', 'made', 'quote_no', n.quote_no, 'option', n.option,
              'revision', n.revision, 'replaces', n.replaces, 'changes', n.changes)));
  perform private.quote_progress_refresh(l.lead_id, p_at);
  perform private.lead_refresh(l.lead_id);
  return n;
end $$;

create or replace function public.quote_issue(p_line uuid, p_data jsonb default '{}') returns public.quotes
language sql security definer set search_path = public as $$
  select private.quote_issue(public.current_staff_id(), now(), p_line, p_data)
$$;

-- When one option is booked, the customer's other quotes close as Not chosen, with no reason asked.
create or replace function private.quotes_booked_others() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status = 'booked' and old.status is distinct from 'booked' then
    update public.quotes set status = 'lost', note = coalesce(note, 'Not chosen')
     where lead_id = new.lead_id and id <> new.id and state = 'current' and status in ('not_sent', 'sent');
  end if;
  return new;
end $$;
drop trigger if exists quotes_booked_others on public.quotes;
create trigger quotes_booked_others after update of status on public.quotes
  for each row execute function private.quotes_booked_others();

-- ============================================================ 7. who makes the quote, and by when (request R53)
-- A quote request (as in Build 16), now with due_hours (24 by default: the same time the next working day; 6 or 2:
-- office hours, urgent) and the option it is for (line_id). An old phone's urgent true alone is 2 hours.
create or replace function private.quote_request_add(p_by uuid, p_at timestamptz, p_lead uuid, p_data jsonb default '{}',
  p_booking uuid default null) returns public.quote_requests
language plpgsql security definer set search_path = public as $$
declare
  v       public.leads%rowtype := private.lead_for_work(p_by, p_lead);
  d       jsonb := coalesce(p_data, '{}');
  v_desk  uuid := private.quote_desk_owner();
  v_hours int;
  v_due   timestamptz;
  v_line  uuid := nullif(d->>'line_id', '')::uuid;
  v_task  uuid;
  r       public.quote_requests%rowtype;
begin
  perform private.need(jsonb_typeof(d) = 'object', 'invalid_value');
  perform private.need(not exists (select 1 from public.quote_requests x where x.lead_id = p_lead and x.state in ('asked', 'making')),
                       'request_open');
  perform private.need(coalesce(d->>'send_by', 'asker') in ('asker', 'maker'), 'invalid_value');
  perform private.need((d->>'budget') is null or (d->>'budget')::numeric >= 0, 'invalid_value');
  perform private.need((d->>'due_hours') is null or (d->>'due_hours')::int between 1 and 240, 'invalid_value');
  perform private.need(v_line is null or exists (select 1 from public.requirement_lines where id = v_line and lead_id = p_lead), 'not_found');
  perform private.need(v_desk is not null, 'no_quote_desk');
  v_hours := coalesce((d->>'due_hours')::int, case when coalesce((d->>'urgent')::boolean, false) then 2 end,
                      (private.crm()->'quote_due'->>'office_hours')::int, 24);
  v_due := private.quote_office_due(p_at, v_hours);
  insert into public.quote_requests (lead_id, booking_id, asked_by, asked_at, maker_id, due_at, urgent, budget, send_by, note, line_id, due_hours)
  values (p_lead, p_booking, p_by, p_at, v_desk, v_due, v_hours < 24, (d->>'budget')::numeric, coalesce(d->>'send_by', 'asker'),
          nullif(btrim(d->>'note'), ''), v_line, v_hours)
  returning * into r;
  v_task := private.quote_task(p_by, p_at, p_lead, v_desk, v_due);
  update public.tasks set ref_table = 'quote_requests', ref_id = r.id, due_at = v_due,
         reason = case when r.urgent then 'Urgent quote request from ' else 'Quote request from ' end || private.staff_name(p_by)
   where id = v_task;
  update public.quote_requests set task_id = v_task where id = r.id returning * into r;
  perform private.log_event(p_by, p_at, 'quote', 'Quote request to ' || private.staff_name(v_desk) || ', due '
            || private.day_words(private.local_day(v_due)) || ' at ' || private.clock(v_due)
            || case when r.urgent then ', urgent (' || v_hours || ' hours)' else '' end,
            p_lead => p_lead, p_note => r.note, p_ref_table => 'quote_requests', p_ref_id => r.id);
  perform private.lead_refresh(p_lead);
  return r;
end $$;

-- Finish later, away from a visit (request R53): who = me (his own task, due_at or today 7 pm by the rule above) or
-- office (a quote request: due_hours, note, budget, send_by), with the option it is for (line_id).
-- Returns {task, request, due_at}.
create or replace function public.quote_finish_later(p_lead uuid, p_data jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  me     uuid := public.current_staff_id();
  d      jsonb := coalesce(p_data, '{}');
  v      public.leads%rowtype := private.lead_for_work(me, p_lead);
  v_due  timestamptz;
  v_task uuid;
  r      public.quote_requests%rowtype;
begin
  perform private.need(jsonb_typeof(d) = 'object' and d->>'who' in ('me', 'office'), 'invalid_value');
  if d->>'who' = 'me' then
    perform private.need((d->>'line_id') is null or exists (select 1 from public.requirement_lines where id = (d->>'line_id')::uuid
                                                              and lead_id = p_lead), 'not_found');
    v_due := coalesce((d->>'due_at')::timestamptz, private.quote_due(now()));
    perform private.need(v_due > now(), 'date_in_past');
    v_task := private.quote_task(me, now(), p_lead, me, v_due);
    update public.tasks set owner_id = me, due_at = v_due, reason = coalesce(nullif(btrim(d->>'note'), ''), reason) where id = v_task;
    perform private.log_event(me, now(), 'quote', 'Quote to finish: ' || private.staff_name(me) || ', due '
              || private.day_words(private.local_day(v_due)) || ' at ' || private.clock(v_due), p_lead => p_lead,
              p_note => nullif(btrim(d->>'note'), ''), p_ref_table => 'tasks', p_ref_id => v_task);
    perform private.lead_refresh(p_lead);
    return jsonb_build_object('task', v_task, 'due_at', v_due);
  end if;
  r := private.quote_request_add(me, now(), p_lead, jsonb_strip_nulls(jsonb_build_object('note', d->>'note', 'budget', d->'budget',
         'send_by', d->>'send_by', 'due_hours', d->'due_hours', 'urgent', d->'urgent', 'line_id', d->>'line_id')));
  return jsonb_build_object('request', r.id, 'task', r.task_id, 'due_at', r.due_at);
end $$;

-- End the meeting (Build 16), with the due times of request R53: quote me or now takes quote_due_at (his pick;
-- else today 7 pm until 5 pm, then tomorrow 12 pm); quote office takes due_hours (24 by default, urgent 6 or 2)
-- and line_id, the option the office is to quote.
create or replace function public.meeting_end(p_booking uuid, p_data jsonb) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  me      uuid := public.current_staff_id();
  d       jsonb := coalesce(p_data, '{}');
  b       public.survey_bookings%rowtype;
  v       public.leads%rowtype;
  s       public.surveys%rowtype;
  r       public.quote_requests%rowtype;
  v_close boolean := coalesce((d->>'close')::boolean, false);
  v_quote text := nullif(d->>'quote', '');
  v_ready text := nullif(d->>'ready', '');
  v_on    date := nullif(d->>'decides_on', '')::date;
  v_next  timestamptz;
  v_np    text := nullif(d->'no_photos'->>'reason', '');
  v_task  uuid;
begin
  perform private.need(jsonb_typeof(d) = 'object', 'invalid_value');
  select * into b from public.survey_bookings where id = p_booking for update;
  if not found then raise exception 'not_found'; end if;
  perform private.need(b.executive_id = me or private.can(me, 'leads.assign') or private.can(me, 'leads.all'), 'not_allowed');
  perform private.need(b.meeting_started_at is not null, 'meeting_not_started');
  perform private.need(b.status in ('pencilled', 'confirmed') or (b.status = 'met' and not exists (select 1 from public.surveys x where x.booking_id = b.id)),
                       'visit_not_open');
  perform private.need(v_quote is null or v_quote in ('now', 'me', 'office'), 'invalid_value');
  perform private.need(v_ready is null or v_ready in ('ready', 'needs_time', 'not_now'), 'invalid_value');
  perform private.need(v_np is null or v_np in ('price_first', 'roof_locked', 'another_day', 'other'), 'invalid_value');
  perform private.need(nullif(d->>'quote_due_at', '') is null or (d->>'quote_due_at')::timestamptz > now(), 'date_in_past');
  if not v_close then
    perform private.need(exists (select 1 from public.requirement_lines q where q.lead_id = b.lead_id and q.active), 'requirement_required');
    perform private.need((v_np is not null and (v_np <> 'other' or nullif(btrim(d->'no_photos'->>'words'), '') is not null))
                         or (jsonb_array_length(coalesce(d->'photos'->'house_front', '[]')) >= 1
                             and jsonb_array_length(coalesce(d->'photos'->'roof_corners', '[]')) >= 2
                             and jsonb_array_length(coalesce(d->'photos'->'meter_bill', '[]')) >= 1), 'photos_required');
  end if;
  if b.meeting_ended_at is null then
    update public.survey_bookings set meeting_ended_at = now(), status = 'met', updated_at = now() where id = b.id returning * into b;
    perform private.log_event(me, now(), 'survey', 'Meeting ended, ' || greatest(1, round(extract(epoch from (now() - b.meeting_started_at)) / 60))::int || ' min'
              || case when b.verified then ', verified' else ', not verified' end, p_lead => b.lead_id, p_result => 'met',
              p_ref_table => 'survey_bookings', p_ref_id => b.id);
  end if;
  if v_ready = 'needs_time' and v_on is not null then
    perform private.need(v_on >= private.local_day(now()), 'invalid_value');
    update public.leads set decides_by = v_on where id = b.lead_id;
    v_next := private.local_at(private.working_day_from(v_on), '11:00');
  elsif v_ready = 'not_now' then
    v_next := private.local_at(private.working_day_from(private.local_day(now()) + 30), '11:00');
  end if;
  if v_close or (v_quote is null and v_next is null) then
    v_next := coalesce(v_next, private.office_add(now(), 60));
  end if;
  -- the office's quote first: its task is the next step survey_record looks for
  if v_quote = 'office' then
    r := private.quote_request_add(me, now(), b.lead_id,
           jsonb_strip_nulls(jsonb_build_object('note', d->>'quote_note', 'budget', d->'budget', 'urgent', d->'urgent',
                                                'send_by', d->>'send_by', 'due_hours', d->'due_hours', 'line_id', d->>'line_id')), b.id);
  end if;
  s := private.survey_record(me, now(), b.id,
         jsonb_strip_nulls(jsonb_build_object('result', coalesce(nullif(d->>'result', ''), 'feasible'),
           'keen', case v_ready when 'ready' then 'hot' when 'needs_time' then 'warm' when 'not_now' then 'cold' end,
           'notes', nullif(btrim(d->>'notes'), ''), 'photos', coalesce(d->'photos', '{}'::jsonb))),
         case when v_quote in ('now', 'me') then 'me' else 'none' end, v_next);
  update public.surveys set no_photos_reason = case when v_close then null else v_np end,
         no_photos_words = case when v_close or v_np is null then null else nullif(btrim(d->'no_photos'->>'words'), '') end,
         ready = v_ready
   where id = s.id returning * into s;
  if v_np is not null and not v_close then
    perform private.log_event(me, now(), 'survey', 'No photos: the customer did not allow them ('
              || case v_np when 'price_first' then 'wants the price first' when 'roof_locked' then 'the roof is locked or cannot be reached'
                           when 'another_day' then 'asked us to come another day' else btrim(d->'no_photos'->>'words') end || ')',
              p_lead => b.lead_id, p_ref_table => 'surveys', p_ref_id => s.id);
  end if;
  select id into v_task from public.tasks where lead_id = b.lead_id and kind = 'quote' and status = 'open' limit 1;
  if v_quote in ('now', 'me') and v_task is not null and nullif(d->>'quote_due_at', '') is not null then
    perform private.need((d->>'quote_due_at')::timestamptz > now(), 'date_in_past');
    update public.tasks set due_at = (d->>'quote_due_at')::timestamptz where id = v_task;
  end if;
  return jsonb_build_object('survey', s.id, 'quote', v_quote, 'request', r.id, 'task', v_task);
end $$;

-- ============================================================ 8. typed in quotes (Settings, Quote Maker, Products)
-- The parts typed as Not in our list in the last p_days days, by what was typed (case and spaces aside), with how
-- often and on how many leads; what the office has already decided (product_aliases) is left out.
create or replace function public.product_typed_list(p_days int default 7)
returns table (category text, typed text, words text, times int, leads int, last_at timestamptz, last_by text)
language plpgsql stable security definer set search_path = public as $$
declare v_from timestamptz := now() - make_interval(days => greatest(coalesce(p_days, 7), 1));
begin
  perform private.products_editor();
  return query
  with t as (
    select x.key as cat, btrim(x.value->>'text') as w, l.lead_id, l.updated_at as at, l.updated_by as by
      from public.requirement_lines l cross join lateral jsonb_each(l.parts) x
     where l.updated_at >= v_from and x.key in ('panel', 'inverter', 'battery', 'structure', 'cable', 'box', 'earthing')
       and jsonb_typeof(x.value) = 'object' and coalesce((x.value->>'typed')::boolean, false) and nullif(btrim(x.value->>'text'), '') is not null
    union all
    select 'extra', btrim(e->>'text'), l.lead_id, l.updated_at, l.updated_by
      from public.requirement_lines l
      cross join lateral jsonb_array_elements(case when jsonb_typeof(l.parts->'extras') = 'array' then l.parts->'extras' else '[]'::jsonb end) e
     where l.updated_at >= v_from and coalesce((e->>'typed')::boolean, false) and nullif(btrim(e->>'text'), '') is not null)
  select t.cat, private.typed_norm(t.w), min(t.w), count(*)::int, count(distinct t.lead_id)::int, max(t.at),
         (array_agg(private.staff_name(t.by) order by t.at desc))[1]
    from t
   where not exists (select 1 from public.product_aliases a where a.category = t.cat and a.typed = private.typed_norm(t.w))
   group by t.cat, private.typed_norm(t.w)
   order by count(*) desc, max(t.at) desc;
end $$;

-- ============================================================ 9. the lead list carries the quote file number (appended)
create or replace view public.lead_list with (security_invoker = true) as
select l.id, l.customer_id, l.name, l.phones, l.second_contact_name, l.second_contact_phone, l.address, l.area, l.lat, l.lng, l.source,
       l.campaign, l.ad, l.utm, l.referrer_customer_id, l.referrer_name, l.form_answers, l.own_house, l.name_on_bill, l.names_match,
       l.monthly_bill, l.monthly_units, l.discom, l.consumer_no, l.connection_type, l.sanctioned_kw, l.phase, l.roof_type,
       l.shadow_free_sqft, l.floors, l.pay_way, l.loan_bank, l.customer_age, l.aadhaar_mobile_linked, l.running_emis,
       l.loan_precheck_done, l.decider, l.decides_by, l.wanted_by, l.wants, l.fit, l.suggested_kw, l.owner_id, l.telecaller_id,
       l.stage, l.status, l.temperature, l.dots, l.dots_why, l.dots_word, l.next_step, l.next_step_at, l.next_step_owner,
       l.close_reason, l.competitor, l.competitor_price, l.revive_on, l.won_at, l.created_at, l.created_by, l.updated_at,
       l.bill_photo_path, l.worry,
       o.name as owner_name, t.name as telecaller_name,
       (select label from public.stage_names where pipeline = 'lead' and key = l.stage) as stage_label,
       exists (select 1 from public.help_requests h where h.lead_id = l.id and h.status = 'open') as help_open,
       g.next_task_id, g.next_action, g.next_kind, g.next_reason, coalesce(g.next_is_late, false) as next_is_late, g.next_cadence,
       g.next_cadence_step, g.next_cadence_of, coalesce(g.next_tries, 0) as next_tries, coalesce(g.enquiries, 0) as enquiries,
       g.last_source, g.last_activity_at, g.visit_id, g.visit_at, g.visit_status, g.quote_no, g.quote_valid_until, g.access,
       case when l.status in ('open', 'later') then array_remove(array[
         case when l.monthly_bill is null and l.monthly_units is null then 'monthly_bill' end,
         case when l.own_house is null then 'own_house' end,
         case when l.sanctioned_kw is null then 'sanctioned_kw' end,
         case when l.discom is null then 'discom' end,
         case when l.pay_way = 'not_asked' then 'pay_way' end,
         case when nullif(btrim(l.decider), '') is null then 'decider' end,
         case when l.decides_by is null then 'decides_by' end], null) else '{}'::text[] end as missing,
       m.check_id, m.check_at, m.check_owner_name, coalesce(m.check_late, false) as check_late, m.next_owner_name,
       l.landmark, l.best_time, l.files_erased_at,
       l.rating, l.rating_why, l.last_talk_at,
       l.size_wanted_kw, l.system_type, l.structure, l.registry, l.bill_same_name, l.applicant_over_age, l.itr, l.precheck,
       l.decides_when, l.first_call_at,
       l.close_reason_key, l.close_facts,
       vf.visit_state, coalesce(vf.quote_before_visit, false) as quote_before_visit,
       l.pin_source, l.pin_text, l.pin_set_by, l.pin_set_at, l.pin_confirmed_at,
       l.quote_file_no
  from public.leads l
  left join public.staff o on o.id = l.owner_id
  left join public.staff t on t.id = l.telecaller_id
  left join lateral public.lead_summary(l.id) g on true
  left join lateral public.lead_more(l.id) m on true
  left join lateral public.lead_visit_facts(l.id) vf on true;
grant select on public.lead_list to authenticated;

-- ============================================================ 10. grants
do $do$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('quote_issue', 'quote_finish_later', 'product_typed_list', 'meeting_end', 'quote_due_times')
  loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end
$do$;
revoke execute on function private.setting_spec(text) from public, anon, authenticated;
revoke execute on function private.setting_spec_b16(text) from public, anon, authenticated;
revoke execute on function private.quote_settings() from public, anon, authenticated;
revoke execute on function private.quote_due(timestamptz) from public, anon, authenticated;
revoke execute on function private.quote_office_due(timestamptz, int) from public, anon, authenticated;
revoke execute on function private.quote_request_due(timestamptz) from public, anon, authenticated;
revoke execute on function private.fy_of(date) from public, anon, authenticated;
revoke execute on function private.quote_file_for(uuid, timestamptz) from public, anon, authenticated;
revoke execute on function private.quote_no_for(text, text, int) from public, anon, authenticated;
revoke execute on function private.parts_columns(jsonb, text) from public, anon, authenticated;
revoke execute on function private.requirement_save(uuid, timestamptz, uuid, uuid, jsonb, text) from public, anon, authenticated;
revoke execute on function private.part_words(jsonb, text) from public, anon, authenticated;
revoke execute on function private.quote_changes_b17(uuid, uuid) from public, anon, authenticated;
revoke execute on function private.quote_issue(uuid, timestamptz, uuid, jsonb) from public, anon, authenticated;
revoke execute on function private.quotes_booked_others() from public, anon, authenticated;
revoke execute on function private.quote_request_add(uuid, timestamptz, uuid, jsonb, uuid) from public, anon, authenticated;
