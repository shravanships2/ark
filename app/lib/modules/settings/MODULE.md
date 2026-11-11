# Roles and Settings

The roles editor, the steps of each stage with their proof, and the settings: sales (the follow-ups, tries a
day, response times, the default telecaller, the WhatsApp messages), the office pin and the company details
for receipts. On Windows it is the sidebar's last page; on the phone it opens from Profile. `people.manage`
changes roles; `settings.edit` changes the steps and the settings; the others see who does what. The database
decides every rule: these screens read `roles`, `rights`, `staff`, `job_step_recipe` and `settings` and call
`role_save`, `role_remove`, `recipe_step_update`, `recipe_step_add`, `recipe_step_remove`, `settings_update`
and `office_set` (contract: `docs/build-14.md`, 4.1 to 4.4).

## Routes

`settings_routes.dart` gives `settingsRoutes` (Windows) and `moreSettingsRoute` (the phone, under
`/more`, so the More tab stays lit).

| Path | Screen |
| --- | --- |
| `/settings`, `/more/settings` | `SettingsScreen`: the roles with who holds them, the people (archived ones as one line), Steps of each stage, the Settings group and what comes next |
| `/settings/roles/new`, `/more/settings/roles/new` | `RoleScreen` without an id: a new role, its name, the ticks of another role to start from |
| `/settings/roles/:id`, `/more/settings/roles/:id` | `RoleScreen`: the name, the ticks in four areas, the people with the role and the steps it does on jobs |
| `/settings/steps`, `/more/settings/steps` | `StepsScreen`: the nine job stages with their steps (kind, who, days, proof); a step opens `StepSheet` |
| `/settings/sales`, `/more/settings/sales` | `SalesSettingsScreen`: every number the follow-ups run on, the default telecaller, the WhatsApp messages |
| `/settings/office`, `/more/settings/office` | `OfficeScreen`: the office pin, its radius and its name |
| `/settings/company`, `/more/settings/company` | `CompanyScreen`: the company details printed on receipts |
| `/settings/people/:id` | the person page (People module), so Windows stays on this page |

## Files

| File | What it does |
| --- | --- |
| `settings_screen.dart` | Roles and Settings, phone and Windows |
| `role_screen.dart` | One role, phone and Windows; Save, Add the role, Remove this role |
| `steps_screen.dart` | Steps of each stage, phone and Windows |
| `step_sheet.dart` | One step, or a new one: what is done, its kind (new and the team's own steps), who does it, the days, optional, the proof; for a new step which jobs and where it goes; Take this step out for the team's own steps |
| `proof_editor.dart` | The Proof section of a step (hold and drag to order) and `ProofFieldSheet`, one field |
| `proof_rules.dart` | `ProofField` as `job_step_recipe.proof` keeps it, and the editor's rules (keys, checks, locked fields) |
| `sales_settings_screen.dart` | Sales settings, phone and Windows |
| `settings_sheets.dart` | `SettingSheet` (any sales setting, from `salesGroups`), `TelecallerSheet`, `TemplateSheet` (a WhatsApp message with its preview), `NavSaveWord` |
| `office_screen.dart` | The office pin: Set to where I am now (`core/location.dart`), Type or paste the pin, Open in Maps, the radius, the name |
| `company_screen.dart` | Company details for receipts |
| `settings_models.dart` | The settings with their defaults (`crmDefaults`, `SalesSettings`), the patches for `settings_update`, the WhatsApp fields and example, `CompanyDetails`, `parseLatLng` |
| `settings_repository.dart` | Reads a settings row, `settings_update`, `office_set`; the error codes in plain words; `settingValueProvider` (live), `salesSettingsProvider`, `companyProvider` |
| `settings_words.dart` | The words: a role's icon and colour, who holds it, ticks, a step's line, why a role stays, the login tag, the sales settings items (`salesGroups`) and the words of their numbers |
| `settings_routes.dart` | The routes above |

## The rules on screen

- The role editor lists only `role` rights (`rights.scope`); the `person` rights (Watch the sales team's leads,
  and tasks) are switched on a person's page in People. The owner role's locked rights (`rights.owner_locked`:
  Every lead, Every job, All money, People and roles, Settings) show a lock and cannot be unticked; the
  database refuses it anyway (`owner_keeps_rights`).
- Remove this role works only for a role nobody holds, that does no step on jobs and that the rules do not
  name. Otherwise the page says why.
- A step's kind (Do, Check, Ask) changes only on the team's own steps; Arka's own steps show theirs with a
  lock (`built_in_step`).
- Proof (note 18): each field is a photo (at least so many), a number (with its unit), a text (any, digits
  only, a set number of digits, or a pattern), a date, a pick from a list, or yes or no; required or optional.
  A locked field (Arka's rules need it) keeps its kind, stays required, keeps its photos and its check, and
  cannot be taken off; its words can change and it can ask for more photos. Saved with `p_proof` (the whole
  list, only when it changed) and `p_kind` (only on the team's own steps).
- `settings_update` merges top-level keys, so a sheet sends its whole top-level key (all of `cadences` for one
  cadence's days), from the saved value with the defaults filled in. `invalid_value` names the key it refused.
- WhatsApp messages: `{name}`, `{staff}`, `{company}`, `{visit}`, `{quote_no}` and `{valid_until}` fill in
  (`fillTemplate`); the sheet shows the message filled with an example and warns about a field Arka cannot
  fill. At most 1000 letters.
- Office pin: `office_set` takes 50 to 1000 m; the pin comes from the phone (or the PC), or pasted from Maps.
- Company details: nothing is filled in by Arka; an empty field stays off the receipt.

## Live

`settingValueProvider` watches `settings` (its key); People and the rights watch `staff`, `staff_roles` and
`staff_rights`. `roles` and `job_step_recipe` joined the live feed (`liveTables`) at the merge of Build 14; the
roles editor and the steps still read again after a change on this device and on a pull.

## Not here yet

- Office hours, holidays, survey slots and prices (sprint 3e).
