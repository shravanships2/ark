-- Build 20, request R73, note 106: "I couldn't delete the quotation, there is no option for that."
-- One option of the customer's quote file goes, in one of two ways:
--   never sent: Remove. The option leaves the file and its unsent draft goes; nothing reached the customer.
--   sent: Withdraw, with the reason. The customer has the PDF, so the quote stays on record: it closes as lost
--   with the note "Withdrawn: <reason>", and the option leaves the file.
-- A booked option cannot go (quote_booked): the job stands on it. The option's letter is never given again
-- (requirement_save counts the removed options too). A quote request still open for the option is called off.

alter table public.requirement_lines
  add column removed_at timestamptz,
  add column removed_by uuid references public.staff(id),
  add column removed_reason text;

create or replace function private.quote_option_remove(p_by uuid, p_at timestamptz, p_line uuid, p_reason text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  r        public.requirement_lines%rowtype;
  q        record;
  v_sent   boolean;
  v_reason text := nullif(btrim(left(coalesce(p_reason, ''), 300)), '');
  v_drafts uuid[];
  v_what   text;
begin
  select * into r from public.requirement_lines where id = p_line;
  if not found then raise exception 'not_found'; end if;
  perform private.lead_for_work(p_by, r.lead_id);
  select * into r from public.requirement_lines where id = p_line for update;
  perform private.need(r.active, 'not_found');
  perform private.need(not exists (select 1 from public.quotes where line_id = r.id and status = 'booked'), 'quote_booked');
  v_sent := exists (select 1 from public.quotes where line_id = r.id and status = 'sent');
  perform private.need(not v_sent or v_reason is not null, 'reason_required');
  update public.requirement_lines set active = false, removed_at = p_at, removed_by = p_by, removed_reason = v_reason where id = r.id;
  if v_sent then
    update public.quotes set status = 'lost', note = 'Withdrawn: ' || v_reason where line_id = r.id and status = 'sent';
  end if;
  select coalesce(array_agg(id), '{}') into v_drafts from public.quotes where line_id = r.id and status = 'not_sent';
  -- a quote request for this option, still open or made and waiting to go, is called off with its tasks
  for q in update public.quote_requests set state = 'cancelled', cancel_reason = 'The option was removed', done_at = p_at, updated_at = p_at
            where state in ('asked', 'making', 'ready') and (line_id = r.id or quote_id = any (v_drafts)) returning id, task_id loop
    perform private.task_close(p_by, p_at, q.task_id, 'cancelled', 'Quote request called off: the option was removed');
    update public.tasks set status = 'cancelled', outcome = 'The option was removed', done_by = p_by, done_at = p_at
     where ref_table = 'quote_requests' and ref_id = q.id and status = 'open';
  end loop;
  delete from public.quotes where id = any (v_drafts);
  v_what := 'Option ' || coalesce(r.letter, 'A') || ', ' || r.name;
  perform private.log_event(p_by, p_at, 'quote',
            v_what || case when v_sent then ', withdrawn by ' else ', removed by ' end || private.staff_name(p_by)
            || coalesce(': ' || v_reason, ''),
            p_lead => r.lead_id, p_ref_table => 'requirement_lines', p_ref_id => r.id,
            p_detail => jsonb_build_object('how', case when v_sent then 'withdrawn' else 'removed' end, 'letter', coalesce(r.letter, 'A')));
  perform private.quote_progress_refresh(r.lead_id, p_at);
  return jsonb_build_object('line', r.id, 'letter', coalesce(r.letter, 'A'), 'how', case when v_sent then 'withdrawn' else 'removed' end);
end $$;

create or replace function public.quote_option_remove(p_line uuid, p_reason text default null) returns jsonb
language sql security definer set search_path = public as $$
  select private.quote_option_remove(public.current_staff_id(), now(), p_line, p_reason)
$$;

revoke execute on function private.quote_option_remove(uuid, timestamptz, uuid, text) from public, anon, authenticated;
revoke execute on function public.quote_option_remove(uuid, text) from public, anon;
grant execute on function public.quote_option_remove(uuid, text) to authenticated;
