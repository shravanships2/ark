# Roles and Settings

The roles editor (sprint 3a) and, later, the rest of Settings (sprint 3e). On Windows it is the
sidebar's last page; on the phone it opens from Profile. Only someone with `people.manage` changes
anything here; the others see who does what. The database decides every rule
(`supabase/migrations/20261102110000_roles_editor.sql`, contract in `supabase/SCHEMA.md`, People and
roles): these screens read `roles`, `rights`, `staff` and `job_step_recipe` and call `role_save` and
`role_remove`.

## Routes

`settings_routes.dart` gives `settingsRoutes` (Windows) and `moreSettingsRoute` (the phone, under
`/more`, so the More tab stays lit).

| Path | Screen |
| --- | --- |
| `/settings`, `/more/settings` | `SettingsScreen`: the roles with who holds them and how many ticks, the people with their roles and login, and what comes to this page next |
| `/settings/roles/new`, `/more/settings/roles/new` | `RoleScreen` without an id: a new role, its name, the ticks of another role to start from |
| `/settings/roles/:id`, `/more/settings/roles/:id` | `RoleScreen`: the name, the ticks in four areas (Leads, Jobs, Money, Team and Settings), the people with the role and the steps it does on jobs |
| `/settings/steps`, `/more/settings/steps` | `StepsScreen`: Steps of each stage, the nine job stages with their steps (kind, who, days); a step opens `StepSheet` |
| `/settings/people/:id` | the person page (People module), so Windows stays on this page |

## Files

| File | What it does |
| --- | --- |
| `settings_screen.dart` | Roles and Settings, phone and Windows |
| `role_screen.dart` | One role, phone and Windows; Save, Add the role, Remove this role |
| `steps_screen.dart` | Steps of each stage, phone and Windows |
| `step_sheet.dart` | One step, or a new one: what is done, who does it (a role, or one named person in its place), the days, only when needed; for a new step its kind, which jobs and where it goes; Take this step out for the team's own steps |
| `settings_words.dart` | The words: a role's icon and colour, who holds it, how many ticks, what it adds, a step's line and who does it, why a role cannot be removed, the login tag |
| `settings_routes.dart` | The routes above |

## The rules on screen

- The ticks are the `rights` list, in its areas and order. Everyone sees the leads and jobs they have a
  step or a task on; a role adds what it ticks. The page says so.
- The owner role's People and roles and Settings ticks are locked on ("The owner role always keeps
  this"); the database refuses the change anyway (`owner_keeps_people`).
- Remove this role works only for a role nobody holds, that does no step on jobs and that the rules do not
  name (owner, manager, sales executive, installation lead). Otherwise the page says why.
- A role's steps come from `job_step_recipe` (the steps not given to one named person); each opens the
  step sheet.
- The step recipe is changed with `recipe_step_update`, `recipe_step_add` and `recipe_step_remove`
  (`settings.edit`). A change reaches the running jobs: a new owner takes the open steps and their tasks
  (the sheet's "Move the open ones too", on by default), a new step joins the jobs that have not passed
  its stage, a step taken out leaves the jobs where it is still open. Arka's own steps stay (the rules
  wait for them); only the team's own steps can be taken out.

## Not here yet

- Office hours, holidays, the office pin, survey slots, follow-up cadence, prices, messages and the rest of
  Settings (sprint 3e).
