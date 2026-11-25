-- Build 16, part G1 (note 33; docs/leads-visits-quotes.md, section 9, Part G): push notifications through
-- Firebase, so the phone rings when Arka is closed. What rings stays short: a new lead, a missed call from
-- a customer, time to leave for a visit, a quote request on the desk; and Call on the tablet makes her own
-- phone dial. Each phone registers its Firebase token; the database's job hands the server function push
-- the notifications still to send each minute (pg_cron through pg_net, with the hook token, as retention
-- does), and the function sends them with the Firebase service account, which lives only in its secrets.

-- ============================================================ 1. the phones
create table if not exists public.push_devices (
  token       text primary key,
  staff_id    uuid not null references public.staff (id) on delete cascade,
  platform    text not null default 'android' check (platform in ('android', 'windows')),
  updated_at  timestamptz not null default now()
);
create index if not exists push_devices_staff on public.push_devices (staff_id);
alter table public.push_devices enable row level security;
revoke all on public.push_devices from anon, authenticated;
grant select on public.push_devices to authenticated;
create policy push_devices_own on public.push_devices for select to authenticated using (staff_id = public.current_staff_id());

-- pushed_at: when the server function sent it to the person's phones.
alter table public.notifications add column if not exists pushed_at timestamptz;

insert into private.hooks (name, token) values ('push', replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''))
on conflict (name) do nothing;

-- The kinds that ring (the phone's own policy says the same, calls/notify_policy.dart).
create or replace function private.push_kinds() returns text[]
language sql immutable as $$
  select array['new_lead', 'missed_call', 'time_to_leave', 'quote_request', 'dial']
$$;

-- ============================================================ 2. register a phone
create or replace function public.push_register(p_token text, p_platform text default 'android') returns void
language plpgsql security definer set search_path = public as $$
declare me uuid := public.current_staff_id();
begin
  perform private.need(me is not null, 'not_allowed');
  perform private.need(length(coalesce(p_token, '')) between 20 and 4096, 'invalid_value');
  perform private.need(p_platform in ('android', 'windows'), 'invalid_value');
  insert into public.push_devices (token, staff_id, platform, updated_at) values (p_token, me, p_platform, now())
  on conflict (token) do update set staff_id = excluded.staff_id, platform = excluded.platform, updated_at = now();
end $$;

create or replace function public.push_unregister(p_token text) returns void
language sql security definer set search_path = public as $$
  delete from public.push_devices where token = p_token and staff_id = public.current_staff_id()
$$;

-- ============================================================ 3. Call on the tablet makes her phone dial
-- A dial notice for the person herself, about the lead; her phone dials when it gets it. Returns true when
-- she has a phone registered (else the tablet shows the number, as before).
create or replace function public.dial_on_phone(p_lead uuid, p_phone text) returns boolean
language plpgsql security definer set search_path = public as $$
declare
  me uuid := public.current_staff_id();
  l  public.leads%rowtype := private.lead_for_work(me, p_lead, false);
begin
  perform private.need(p_phone ~ '^\+?[0-9]{6,15}$', 'invalid_value');
  if not exists (select 1 from public.push_devices d where d.staff_id = me and d.platform = 'android') then return false; end if;
  insert into public.notifications (to_staff, kind, title, body, ref_table, ref_id)
  values (me, 'dial', 'Call ' || l.name, p_phone, 'leads', l.id);
  return true;
end $$;

-- ============================================================ 4. a quote request rings its maker
create or replace function private.quote_request_ring() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.maker_id is not null and (tg_op = 'INSERT' or new.maker_id is distinct from old.maker_id) and new.state in ('asked', 'making') then
    perform private.notify(public.current_staff_id(), new.maker_id, 'quote_request',
              'Quote request: ' || (select name from public.leads where id = new.lead_id),
              'From ' || coalesce(private.staff_name(new.asked_by), 'the field') || ', due ' || private.day_words(private.local_day(new.due_at))
              || ' at ' || private.clock(new.due_at), 'leads', new.lead_id);
  end if;
  return new;
end $$;

drop trigger if exists quote_requests_ring on public.quote_requests;
create trigger quote_requests_ring after insert or update of maker_id on public.quote_requests
  for each row execute function private.quote_request_ring();

-- ============================================================ 5. time to leave, and the job each minute
-- The call before leaving that just fell due gives its owner a time_to_leave notice, once.
create or replace function private.push_time_to_leave(p_at timestamptz default now()) returns int
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  insert into public.notifications (to_staff, kind, title, body, ref_table, ref_id)
  select t.owner_id, 'time_to_leave', 'Time to call before you leave', coalesce(t.title, '') || coalesce(' · ' || t.reason, ''), 'leads', t.lead_id
    from public.tasks t
   where t.kind = 'call_before_visit' and t.status = 'open' and t.owner_id is not null
     and t.due_at <= p_at and t.due_at > p_at - interval '10 minutes'
     and not exists (select 1 from public.notifications x where x.kind = 'time_to_leave' and x.to_staff = t.owner_id
                       and x.ref_id = t.lead_id and x.created_at > p_at - interval '2 hours');
  get diagnostics n = row_count;
  return n;
end $$;

-- What the server function sends: the ringing notices of the last 15 minutes not sent yet, with the
-- person's phones, at most p_limit.
create or replace function private.push_pending(p_at timestamptz, p_limit int default 100)
returns table (id uuid, to_staff uuid, kind text, title text, body text, ref_table text, ref_id uuid, tokens text[])
language sql stable security definer set search_path = public as $$
  select n.id, n.to_staff, n.kind, n.title, n.body, n.ref_table, n.ref_id,
         array(select d.token from public.push_devices d where d.staff_id = n.to_staff and d.platform = 'android')
    from public.notifications n
   where n.pushed_at is null and n.read_at is null and n.kind = any (private.push_kinds())
     and n.created_at > p_at - interval '15 minutes'
     and exists (select 1 from public.push_devices d where d.staff_id = n.to_staff and d.platform = 'android')
   order by n.created_at
   limit greatest(1, least(coalesce(p_limit, 100), 500))
$$;

create or replace function public.push_due(p_token text, p_limit int default 100) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform private.hook_check('push', p_token);
  perform private.push_time_to_leave(now());
  return jsonb_build_object('push', coalesce((select jsonb_agg(to_jsonb(p)) from private.push_pending(now(), p_limit) p), '[]'::jsonb));
end $$;

-- After sending: the notices sent, and the tokens Firebase said are gone.
create or replace function public.push_done(p_token text, p_ids uuid[], p_gone text[] default '{}') returns jsonb
language plpgsql security definer set search_path = public as $$
declare n int;
begin
  perform private.hook_check('push', p_token);
  update public.notifications set pushed_at = now() where id = any (coalesce(p_ids, '{}')) and pushed_at is null;
  get diagnostics n = row_count;
  delete from public.push_devices where token = any (coalesce(p_gone, '{}'));
  return jsonb_build_object('sent', n);
end $$;

-- The function gives its own address on each call, so the job knows where to call.
create or replace function public.push_hook(p_url text) returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  perform private.need(p_url ~ '^https://[A-Za-z0-9.-]+(:[0-9]+)?/functions/v1/push$', 'invalid_value');
  update private.hooks set url = p_url, updated_at = now() where name = 'push' and url is distinct from p_url;
  return jsonb_build_object('url', p_url);
end $$;

-- Each minute: time to leave, then a call to the function only when something waits to be sent.
create or replace function private.push_kick() returns bigint
language plpgsql security definer set search_path = public as $$
declare
  h     private.hooks%rowtype;
  v_url text;
  v_id  bigint;
begin
  perform private.push_time_to_leave(now());
  if not exists (select 1 from private.push_pending(now(), 1)) then return null; end if;
  select * into h from private.hooks where name = 'push';
  if not found then return null; end if;
  v_url := h.url;
  if v_url is null and to_regclass('vault.decrypted_secrets') is not null then
    execute $q$select rtrim(decrypted_secret, '/') || '/functions/v1/push' from vault.decrypted_secrets
                where name = 'project_url' limit 1$q$ into v_url;
  end if;
  if v_url is null or to_regprocedure('net.http_post(text, jsonb, jsonb, jsonb, integer)') is null then return null; end if;
  execute 'select net.http_post(url := $1, body := $2, headers := $3, timeout_milliseconds := 30000)'
     into v_id using v_url, '{"action": "send"}'::jsonb, jsonb_build_object('Content-Type', 'application/json', 'x-arka-token', h.token);
  return v_id;
end $$;

do $do$
begin
  if exists (select 1 from pg_available_extensions where name = 'pg_net') then
    create extension if not exists pg_net;
  end if;
  if exists (select 1 from pg_available_extensions where name = 'pg_cron') then
    create extension if not exists pg_cron;
    perform cron.schedule('arka-push', '* * * * *', 'select private.push_kick()');
  end if;
end
$do$;

-- ============================================================ 6. grants
do $do$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('push_register', 'push_unregister', 'dial_on_phone')
  loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('push_due', 'push_done', 'push_hook')
  loop
    execute format('revoke execute on function %s from public, anon, authenticated', f);
    execute format('grant execute on function %s to service_role', f);
  end loop;
end
$do$;
revoke execute on function private.push_kinds() from public, anon, authenticated;
revoke execute on function private.quote_request_ring() from public, anon, authenticated;
revoke execute on function private.push_time_to_leave(timestamptz) from public, anon, authenticated;
revoke execute on function private.push_pending(timestamptz, int) from public, anon, authenticated;
revoke execute on function private.push_kick() from public, anon, authenticated;
