# Roles and Settings

The roles editor, the steps of each stage with their proof, and the settings: sales (the follow-ups, tries a
day, response times and the Needs attention limits, the default telecaller, the WhatsApp messages), office
hours and holidays, the office pin, the places that name location stops, the company details for receipts, and
the Google Drive connection test. On Windows it is the sidebar's last page; on the phone it opens from Profile.
`people.manage` changes roles; `settings.edit` changes the steps and the settings; View everything (`view.all`,
the Founder) opens every role, person and setting to read, with no button that changes anything; the others
see who does what. The database decides every rule: these screens read `roles`, `rights`, `staff`,
`job_step_recipe`, `settings`, `holidays` and `places` and call `role_save`, `role_remove`,
`recipe_step_update`, `recipe_step_add`, `recipe_step_remove`, `settings_update`, `office_set` and `place_save`,
and the server function `drive` (contracts: `docs/build-14.md` 4.1 to 4.4, `docs/build-15.md` 4.1 and 4.3).

## Routes

`settings_routes.dart` gives `settingsRoutes` (Windows) and `moreSettingsRoute` (the phone, under
`/more`, so the More tab stays lit). `settingsRoutes` also carries the attendance module's `attendanceRoutes`
(`/attendance`), since the router takes this list.

| Path | Screen |
| --- | --- |
| `/settings`, `/more/settings` | `SettingsScreen`: the roles with who holds them, the people (archived ones as one line), Steps of each stage, the Settings group and what comes next |
| `/settings/roles/new`, `/more/settings/roles/new` | `RoleScreen` without an id: a new role, its name, the ticks of another role to start from |
| `/settings/roles/:id`, `/more/settings/roles/:id` | `RoleScreen`: the name, the ticks in four areas, the people with the role and the steps it does on jobs |
| `/settings/steps`, `/more/settings/steps` | `StepsScreen`: the nine job stages with their steps (kind, who, days, proof); a step opens `StepSheet` |
| `/settings/sales`, `/more/settings/sales` | `SalesSettingsScreen`: every number the follow-ups run on, the Needs attention limits, the default telecaller, the WhatsApp messages |
| `/settings/hours`, `/more/settings/hours` | `HoursScreen`: office hours, the grace, how much a late check-in counts, the days off, the late-day notices, and the holidays |
| `/settings/office`, `/more/settings/office` | `OfficeScreen`: the office pin, its radius and its name |
| `/settings/places`, `/more/settings/places` | `PlacesScreen`: the office, the DISCOM offices, bank branches and other places, each with its pin and radius |
| `/settings/company`, `/more/settings/company` | `CompanyScreen`: the company details printed on receipts |
| `/settings/drive`, `/more/settings/drive` | `DriveScreen`: whether the Drive connection is set up, and the test upload with its link |
| `/settings/people/:id` | the person page (People module), so Windows stays on this page |

## Files

| File | What it does |
| --- | --- |
| `settings_screen.dart` | Roles and Settings, phone and Windows |
| `role_screen.dart` | One role, phone and Windows; Save, Add the role, Remove this role; the note on View everything |
| `steps_screen.dart` | Steps of each stage, phone and Windows |
| `step_sheet.dart` | One step, or a new one: what is done, its kind (new and the team's own steps), who does it, the days, optional, the proof; for a new step which jobs and where it goes; Take this step out for the team's own steps |
| `proof_editor.dart` | The Proof section of a step (hold and drag to order), `ProofFieldSheet` (one field) and `ChecklistItemSheet` (one item of a checklist) |
| `proof_rules.dart` | `ProofField` as `job_step_recipe.proof` keeps it, `ChecklistItem`, the document kinds an item can stand for, and the editor's rules (keys, checks, locked fields) |
| `sales_settings_screen.dart` | Sales settings, phone and Windows |
| `settings_sheets.dart` | `SettingSheet` (any setting with its parts as chips: sales into `crm`, office hours into `attendance`), `TelecallerSheet`, `TemplateSheet` (a WhatsApp message with its preview), `NavSaveWord` |
| `hours_screen.dart` | Office hours and holidays, phone and Windows; `HolidaySheet` (the day, the name, common names at a tap) |
| `office_hours.dart` | The office hours lines (`hoursItems`) with their checks, the day names, and the holiday helpers (`Holiday`, words, ahead and passed) |
| `office_screen.dart` | The office pin: Set to where I am now (`core/location.dart`), Type or paste the pin, Open in Maps, the radius, the name |
| `places_screen.dart` | Places, phone and Windows; `PlaceSheet` (kind, name, pin, radius; Take it off the list) |
| `places.dart` | `Place` as `places` holds it, `PlaceDraft`, the kinds in words, the checks, the places to suggest (the office from the pin, the Torrent and DVVNL offices) |
| `company_screen.dart` | Company details for receipts |
| `drive_screen.dart` | Google Drive: the status, Test the upload (`settings.edit`), the link to open or copy |
| `drive.dart` | `DriveStatus` and `DriveTest` read from the server function's answers, and its error codes in plain words |
| `settings_models.dart` | The settings with their defaults (`crmDefaults` with the quote and technical check limits, `SalesSettings`; `attendanceDefaults`, `AttendanceSettings`; both `SettingValues`), the patches for `settings_update`, the WhatsApp fields and example, `CompanyDetails`, `parseLatLng`, clock times |
| `settings_repository.dart` | Reads a settings row, `settings_update`, `office_set`, the holidays, `place_save` and the places, the `drive` function; the error codes in plain words; `settingValueProvider` (live), `salesSettingsProvider`, `attendanceSettingsProvider`, `companyProvider`, `holidaysProvider`, `placesProvider`, `driveStatusProvider` |
| `settings_words.dart` | The words: a role's icon and colour (the Founder too), who holds it, ticks, a step's line, why a role stays, the CEO's locks, View everything, the login tag, the sales settings items (`salesGroups`) and the words of their numbers (office minutes as working days) |
| `settings_routes.dart` | The routes above |

## The rules on screen

- The role editor lists only `role` rights (`rights.scope`); the `person` rights (Watch the sales team's leads,
  and tasks) are switched on a person's page in People. Build 15 adds two rights from the base migration:
  View everything (read only), under Team and Settings, and Give tasks and plan trips, under Jobs. The CEO role
  (key `owner`) keeps its locked rights (`rights.owner_locked`, today Every lead, Every job, All money, People
  and roles, Settings): they show a lock and cannot be unticked; the database refuses it anyway
  (`owner_keeps_rights`). A role with View everything says what it means: every screen and record, read only;
  its other ticks are what it may change (the Founder approves attendance).
- The role names come from the database: the base migration renames Owner to CEO and Manager to Operations
  manager, and adds the Founder. The keys stay, so every rule keeps working.
- View everything opens Roles and Settings, every role, every person and every setting to read: no Save, no Add,
  no Remove, no switch that saves, no pin buttons; a sheet opens with Close only.
- Remove this role works only for a role nobody holds, that does no step on jobs and that the rules do not
  name. Otherwise the page says why.
- A step's kind (Do, Check, Ask) changes only on the team's own steps; Arka's own steps show theirs with a
  lock (`built_in_step`).
- Proof (note 18): each field is a photo (at least so many), a number (with its unit), a text (any, digits
  only, a set number of digits, or a pattern), a date, a pick from a list, yes or no, or (Build 15) a checklist:
  `{"key", "label", "type": "checklist", "required", "items": [{"key", "label", "document_kind"}]}`. Each item
  is a paper ticked present on the job (the DVVNL file, the bank file); with a document kind the job shows "in
  Arka" beside it when the job has that document. Required means every item ticked. Items are added, changed,
  taken off and held and dragged into order; their keys come from their words and never change. A locked
  checklist keeps its items (keys, order, documents); their words can change. Saved with `p_proof` (the whole
  list, only when it changed) and `p_kind` (only on the team's own steps).
- `settings_update` merges top-level keys, so a sheet sends its whole top-level key (all of `cadences` for one
  cadence's days, all of `sla` for one limit), from the saved value with the defaults filled in. `invalid_value`
  names the key it refused.
- The Needs attention limits (note 27): a quote overdue (`sla.quote_late_minutes`) and a technical check overdue
  (`sla.check_late_minutes`), 540 office minutes each, shown as "1 working day" of today's office hours; the sheet
  offers 1, 2 and 4 office hours and 1 to 3 working days.
- Office hours (`settings.attendance`): `office_start`, `office_end` (at least 4 hours after it), `grace_minutes`,
  `late_counts_minutes`, `weekly_off` (0 Sunday to 6 Saturday, ascending, at least one working day),
  `notice_after_late_days` and `alert_after_late_days` (the alert on the notice's day or later), each through
  `settings_update` with the key `attendance`. The office pin in the same setting changes only through
  `office_set`.
- Holidays are rows of `holidays` (`day`, `name`), which every working-day rule reads
  (`private.is_working_day`). There is no database function for them: the page writes the table under its own
  policy (`holidays_write`, `settings.edit`); a day already on the list is refused (primary key). A past day may
  be added (a forgotten holiday still corrects the month).
- Places (note 46): `place_save(p_place, p_kind, p_name, p_lat, p_lng, p_radius_m, p_active)`; kinds `office`,
  `discom`, `bank`, `other`; 50 to 1000 m; a pin from the phone, or pasted from Maps. Take it off the list saves
  it with `p_active` false: the stops that already name it keep the name.
- Google Drive (sprint 3a): the server function `drive` answers `{"action": "status"}` (whether the secrets are
  set) and `{"action": "test"}` (`settings.edit`: a small text file uploaded to the folder, its link returned).
  The secrets live on the server (GitHub, `docs/ACCOUNTS.md`), never in the app. The page reads the answer's
  yes or no, the missing secrets and the link whatever their exact keys.
- WhatsApp messages: `{name}`, `{staff}`, `{company}`, `{visit}`, `{quote_no}` and `{valid_until}` fill in
  (`fillTemplate`); the sheet shows the message filled with an example and warns about a field Arka cannot
  fill. At most 1000 letters.
- Office pin: `office_set` takes 50 to 1000 m; the pin comes from the phone (or the PC), or pasted from Maps.
- Company details: nothing is filled in by Arka; an empty field stays off the receipt.

## Live

`settingValueProvider` watches `settings` (its key); People and the rights watch `staff`, `staff_roles` and
`staff_rights`. `roles` and `job_step_recipe` joined the live feed (`liveTables`) at the merge of Build 14; the
roles editor and the steps still read again after a change on this device and on a pull. `holidays` and
`places` are not in the live feed: their providers read again on a resync (the app back in front, a
reconnect, a pull) and after a change on this device. The Drive status is asked when its page opens.

## Not here yet

- Survey slots and prices (sprint 3e).
