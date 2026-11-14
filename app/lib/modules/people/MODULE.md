# People

Everyone in the team: their photo, roles, the rights given to them alone, attendance with the backup for
leave cover, their login, and leaving the team. Those with `people.manage` (the CEO) add people, give
roles, switch the person rights, set backups, change names, phone numbers and photos, make logins, set new
passwords, turn logins off, and archive, restore or delete people; the others see the team (from Profile,
with `tasks.watch`, `leads.watch` or View everything). View everything (`view.all`, the Founder) opens every
person read only: the switches show their state and save nothing, and no login, archive or delete action
shows. The Operations manager holds neither People and roles nor View everything: he changes no role, right or
login (Build 15, "13 Nov 2026: roles and their powers"). Changes go through the database functions (`staff_set_roles`,
`staff_add`, `staff_update`, `staff_set_photo`, `staff_set_right`, `staff_set_backup`, `staff_archive`,
`staff_restore`, `staff_delete`); logins through the `staff-admin` server function, which holds the server key.

## Routes

| Path | Screen |
| --- | --- |
| `/more/people` | `PeopleScreen`: the list (a table on Windows) with photo, roles, phone, check-in and login; archived people apart at the bottom; read only without `people.manage` |
| `/more/people/new`, `/settings/people/new` | `PersonScreen` without an id: a new person (name, phone, roles, checks in, the person rights, a backup) |
| `/more/people/:id`, `/settings/people/:id` | `PersonScreen`: the photo, name, roles, For this person only, attendance and the backup, login, leaving the team |

`people_routes.dart` gives `personRoutes(base:, backWord:)` for both lists.

## Files

| File | What it does |
| --- | --- |
| `people_repository.dart` | `Person` (with `backupId`, `archivedAt`), `Role`, `RightInfo` (with `scope` and `ownerLocked`), `RecipeStepInfo` (with `proof`), `StaffPhotos`; every read and call; the error codes in plain words; the providers (live) and `refreshPeople`; `teamOf` and `lockedOn` |
| `people_screen.dart` | The list |
| `person_screen.dart` | One person, or a new one |
| `people_archive.dart` | `ArchiveSheet` (the name typed, who takes the open leads and tasks), `DeleteSheet` (Archive instead when there is history), `BackupSheet` |
| `people_actions.dart` | The login sheets: make a login, a new password (shown once to pass on), a new phone number, turn a login off or on; `cleanMobile` |
| `people_photo.dart` | Picking a photo (the camera on the phone, a file on Windows), making it a small JPEG, `PersonAvatar` and `ProfilePhoto` |
| `people_routes.dart` | The person routes under a list |

## Rights of one person (note 22)

`rights` with scope `person` are switched on a person's page, never ticked on a role: Watch the sales team's
leads (`leads.watch`) and Watch the sales team's tasks (`tasks.watch`), each with its line from the rights
table. They are read from `staff_rights` (`personRightsProvider`) and saved with Save (`staff_set_right`, one
call per switch changed). `myRightsProvider` counts both a person's role rights and their own rights, as
`private.can` does, so every screen that asks for a right sees them.

## Leave cover

A person who checks in can have a backup (`staff_set_backup`, `backup_self` refused). When they have not
checked in an hour after the office opens, their calls and WhatsApp follow-ups due that day go to the backup
until they check in (the database's `apply_cover`). Picked in a sheet, saved with Save.

## Leaving the team (note 4)

- **Archive** (`staff_archive`): the name typed to confirm; their open leads and tasks go to the person picked
  (needed when they have any: the sheet counts them, and the database refuses without one,
  `handover_required`). Archived people are out of every picker (`teamOf`, `Person.inTeam`), listed apart on
  People, and their name stays on the history. Not for yourself (`keep_your_own`) or the last owner
  (`owner_needed`).
- **Restore** (`staff_restore`): back in the team with their roles.
- **Delete** (`staff_delete`): only for someone with no work at all; with any history the database refuses
  (`has_history`) and the sheet offers Archive instead.

## Photos

A photo is taken or chosen, turned the right way up and made at most 512 px on its long side (about
40 KB), then uploaded to the private `profile-photos` bucket at `<staff id>/p<time>.jpg` and set with
`staff_set_photo`; the old file is removed. Everyone in the team reads the bucket; the app asks for links
good for a day (`staffPhotosProvider`) and shows the initials while a photo loads or when there is none.

## Live

`peopleProvider` watches `staff` and `staff_roles`, `personRightsProvider` `staff_rights`, `myRightsProvider`
the signed-in person's `staff_roles` and `staff_rights`, `passwordRequestsProvider` the password
notifications. `roles` is not in the live feed.

## The roles of Build 15

The role names come from the database: CEO (key `owner`, the "Shravan (Manager)" login archived), Founder
(`founder`: View everything, Everyone's attendance, Approve attendance), Operations manager (`manager`: the
jobs, the money and the approvals, no leads). The error words name the CEO (`owner_keeps_rights`,
`owner_needed`); `lockedOn` still reads the CEO role by its key.
