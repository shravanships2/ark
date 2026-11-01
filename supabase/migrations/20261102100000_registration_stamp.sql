-- Arka: the Registration stage as Bharat's notes have it (confirmed 1 Nov).
-- Akansha registers on the portal and makes the agreement; Pankaj gets it stamped at Torrent or DVVNL;
-- Akansha uploads the stamped agreement, does the feasibility report from the sales executive's survey
-- photos (with the bank quotation on loan jobs), and approves the agreement from the consumer login last.

-- 1. The recipe. Positions move out of the way first because (stage, position) is unique.
update public.job_step_recipe set position = position + 100 where stage = 'registration';

insert into public.job_step_recipe (key, stage, position, kind, title, role_key, applies_to, optional, due_days, skip_for) values
 ('agreement_made',    'registration', 2, 'do', 'Agreement made', 'doc_coordinator', 'all', false, 1, '{}'),
 ('agreement_stamped', 'registration', 3, 'do', 'Agreement stamped at Torrent or DVVNL', 'inventory', 'all', false, 2, '{}');

update public.job_step_recipe set position = 1 where key = 'portal_register';
update public.job_step_recipe set position = 4, title = 'Stamped agreement uploaded on the portal' where key = 'agreement_sent';
update public.job_step_recipe set position = 5,
       title = 'Feasibility report with the survey photos (bank quotation on loan jobs)' where key = 'feasibility_report';
update public.job_step_recipe set position = 6 where key = 'agreement_approved';

-- 2. Jobs that already exist get the two new steps and the new titles and order. Jobs past Registration
-- get them as done, so the stage reads complete; the demo data is reloaded separately.
insert into public.job_steps (job_id, recipe_key, stage, position, kind, title, optional, owner_id, status, done_at, note)
select j.id, r.key, r.stage, r.position, r.kind, r.title, r.optional, coalesce(r.staff_id, private.first_with_role(r.role_key)),
       case when j.stage in ('booking', 'registration') then 'todo' else 'done' end,
       case when j.stage in ('booking', 'registration') then null else j.stage_since end,
       case when j.stage in ('booking', 'registration') then null else 'Added by the 1 Nov process fix' end
  from public.jobs j cross join public.job_step_recipe r
 where r.key in ('agreement_made', 'agreement_stamped')
   and not exists (select 1 from public.job_steps s where s.job_id = j.id and s.recipe_key = r.key);

update public.job_steps s set position = r.position, title = r.title
  from public.job_step_recipe r
 where r.key = s.recipe_key and s.stage = 'registration';

-- 3. Jobs in Registration now get the tasks for the new open steps (the others already have theirs).
do $$
declare s record;
begin
  for s in select st.id, st.title, st.owner_id, st.job_id, j.job_no, c.name, r.due_days
             from public.job_steps st
             join public.jobs j on j.id = st.job_id
             join public.customers c on c.id = j.customer_id
             join public.job_step_recipe r on r.key = st.recipe_key
            where st.recipe_key in ('agreement_made', 'agreement_stamped') and st.status = 'todo'
              and j.stage = 'registration' and j.state <> 'cancelled' and st.owner_id is not null loop
    perform private.task_new(null, now(), 'job_step', s.title || ': ' || s.job_no || ', ' || s.name,
                             now() + make_interval(days => s.due_days), s.owner_id,
                             p_job => s.job_id, p_reason => 'Registration', p_ref_table => 'job_steps', p_ref_id => s.id);
  end loop;
end $$;
