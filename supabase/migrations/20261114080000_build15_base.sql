-- Build 15 base (docs/build-15.md, section 4.0). Only additions, so every part of Build 15 builds on it:
-- the two new rights, the Founder role, the role names CEO and Operations manager, and the new kinds the
-- parts share (tasks, timeline lines, documents, recipe variants). The rights each role keeps or loses
-- (the Operations manager loses the leads) and the read-only reach of View everything are set in
-- 20261114090000_roles_and_reach.sql.

-- ---------------------------------------------------------------- rights

insert into public.rights (key, area, position, label, detail)
select 'view.all', 'team', coalesce((select max(position) from public.rights where area = 'team'), 0) + 1,
       'View everything (read only)',
       'Every lead, job, task, payment, document and attendance record, with no button that changes anything'
where not exists (select 1 from public.rights where key = 'view.all');

insert into public.rights (key, area, position, label, detail)
select 'tasks.give', 'jobs', coalesce((select max(position) from public.rights where area = 'jobs'), 0) + 1,
       'Give tasks and plan trips',
       'Give an outside task of a job to another person, and put other people''s tasks on a trip'
where not exists (select 1 from public.rights where key = 'tasks.give');

-- ---------------------------------------------------------------- roles

-- The names Bharat uses (13 Nov 2026); the keys stay, so every rule written for them keeps working.
update public.roles set name = 'CEO' where key = 'owner' and name = 'Owner';
update public.roles set name = 'Operations manager' where key = 'manager' and name = 'Manager';

-- The Founder (Sonveer): sees everything, read only, and approves attendance requests.
do $$
begin
  if not exists (select 1 from public.roles where key = 'founder') then
    update public.roles set position = position + 1 where position >= 2;
    insert into public.roles (key, name, rights, is_system, position)
    values ('founder', 'Founder', array['view.all', 'attendance.view_all', 'attendance.approve'], false, 2);
  end if;
end $$;

-- Give tasks and plan trips: the CEO, the Operations manager and the Document coordinator (13 Nov 2026).
update public.roles set rights = array_append(rights, 'tasks.give')
 where key in ('owner', 'manager', 'doc_coordinator') and not ('tasks.give' = any (rights));

-- ---------------------------------------------------------------- kinds shared by the Build 15 parts

-- Tasks: `issue` (fix a problem found at a bank, DISCOM or portal), `check` (check an outside wait on its
-- date), `message` (a customer's message passed on from the status card).
alter table public.tasks drop constraint if exists tasks_kind_check;
alter table public.tasks add constraint tasks_kind_check check (kind = any (array[
  'first_call', 'understand_call', 'follow_up', 'call_back', 'call_before_visit', 'visit', 'assign_visit',
  'quote', 'help_request', 'site_check', 'collection', 'cheque_bounced', 'job_step', 'document', 'fix',
  'cancel_paperwork', 'stock_return', 'refund', 'service', 'other', 'whatsapp', 'meeting', 'find_number',
  'issue', 'check', 'message']));

-- Timeline lines: `issue` (raised, given, resolved), `wait` (a wait started, a check with its answer),
-- `given` (a task given to someone else), `trip` (a trip planned or done), `message` (a message passed on).
alter table public.timeline drop constraint if exists timeline_kind_check;
alter table public.timeline add constraint timeline_kind_check check (kind = any (array[
  'created', 'details', 'call', 'visit', 'note', 'stage', 'status', 'assigned', 'help', 'survey',
  'site_check', 'requirement', 'quote', 'task', 'won', 'step', 'person', 'document', 'payment', 'loan',
  'cancel', 'ticket', 'whatsapp', 'office_visit', 'enquiry', 'reminder', 'next_action',
  'issue', 'wait', 'given', 'trip', 'message']));

-- Documents in the DVVNL file and the bank file (12 and 13 Nov 2026).
alter table public.documents drop constraint if exists documents_kind_check;
alter table public.documents add constraint documents_kind_check check (kind = any (array[
  'aadhaar_front', 'aadhaar_back', 'pan', 'bill', 'passbook', 'bank_stamp_page', 'photo', 'ownership_proof',
  'loan_papers', 'income_proof', 'co_borrower_kyc', 'jan_samarth_etoken', 'sanction_letter',
  'loan_agreement', 'quotation', 'feasibility_report', 'agreement', 'wcr', 'satisfaction_letter',
  'dcr_certificate', 'handover_sheet',
  'digital_approval_letter', 'feasibility_approval', 'e_token', 'acknowledgement_letter',
  'empanelment_letter', 'pre_photo', 'post_photo', 'jcr', 'margin_receipt']));

-- Recipe steps for Torrent jobs only (DVVNL ones already have `dvvnl`).
alter table public.job_step_recipe drop constraint if exists job_step_recipe_applies_to_check;
alter table public.job_step_recipe add constraint job_step_recipe_applies_to_check check (applies_to = any (array[
  'all', 'own_funds', 'bank_loan', 'dvvnl', 'torrent', 'no_survey', 'off']));
