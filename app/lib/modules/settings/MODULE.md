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
| `/settings/people/:id` | the person page (People module), so Windows stays on this page |

## Files

| File | What it does |
| --- | --- |
| `settings_screen.dart` | Roles and Settings, phone and Windows |
| `role_screen.dart` | One role, phone and Windows; Save, Add the role, Remove this role |
| `settings_words.dart` | The words: a role's icon and colour, who holds it, how many ticks, what it adds, a step's line, why a role cannot be removed, the login tag |
| `settings_routes.dart` | The routes above |

## The rules on screen

- The ticks are the `rights` list, in its areas and order. Everyone sees the leads and jobs they have a
  step or a task on; a role adds what it ticks. The page says so.
- The owner role's People and roles and Settings ticks are locked on ("The owner role always keeps
  this"); the database refuses the change anyway (`owner_keeps_people`).
- Remove this role works only for a role nobody holds, that does no step on jobs and that the rules do not
  name (owner, manager, sales executive, installation lead). Otherwise the page says why.
- A role's steps come from `job_step_recipe` (the steps not given to one named person); changing who
  does a step is the step recipe, next in this sprint.

## Not here yet

- The step recipe editor (next in sprint 3a).
- Office hours, holidays, the office pin, survey slots, follow-up cadence, prices, messages and the rest of
  Settings (sprint 3e).
