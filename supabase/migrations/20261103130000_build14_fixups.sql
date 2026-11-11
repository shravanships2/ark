-- Arka Build 14 (db-leads): the fixes that need every Build 14 migration in place.
--
-- * lead_mark_won (the public function) still named leads.sales_team, which the lead access migration
--   replaced: the same function, with New leads in its place. Recording Won still needs full access to the
--   lead (private.lead_mark_won, through lead_for_work).
-- * Leave cover (contract 4.2) is ended by the people functions as they are: check-in clears cover_id and
--   cover_until on the person's open tasks, and archiving a person clears the tasks they cover and the
--   backup_id that names them (20261103120000_people_and_places.sql). The tests check both; nothing to
--   redefine.

create or replace function public.lead_mark_won(p_lead uuid, p_price numeric, p_pay_way text, p_token numeric default null,
  p_token_mode text default null, p_receipt_path text default null, p_bank_amount numeric default null, p_quote uuid default null,
  p_segment text default 'residential', p_variant text default 'standard') returns public.jobs
language plpgsql security definer set search_path = public as $$
begin
  if not (public.has_right('leads.all') or public.has_right('leads.assign') or public.has_right('leads.assigned')
          or public.has_right('leads.new')) then raise exception 'not_allowed'; end if;
  return private.lead_mark_won(public.current_staff_id(), now(), p_lead, p_price, p_pay_way, p_token, p_token_mode, p_receipt_path,
                               p_bank_amount, p_quote, p_segment, p_variant);
end $$;

revoke execute on function public.lead_mark_won(uuid, numeric, text, numeric, text, text, numeric, uuid, text, text) from public, anon;
grant execute on function public.lead_mark_won(uuid, numeric, text, numeric, text, text, numeric, uuid, text, text) to authenticated;
