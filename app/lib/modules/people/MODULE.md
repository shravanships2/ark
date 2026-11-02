# People

Everyone in the team: their photo, roles, attendance settings and login. Those with `people.manage`
(Shravan, CEO) add people, give roles, change names, phone numbers and photos, make logins, set new
passwords and turn logins off; the others see the team (from Profile, with `team.follow`). Roles and who
holds them change through the database functions (`staff_set_roles`, `staff_add`, `staff_update`,
`staff_set_photo`); logins through the `staff-admin` server function, which holds the server key.

## Routes

| Path | Screen |
| --- | --- |
| `/more/people` | `PeopleScreen`: the list (a table on Windows) with photo, roles, phone, check-in and login |
| `/more/people/new`, `/settings/people/new` | `PersonScreen` without an id: a new person (name, phone, roles, checks in) |
| `/more/people/:id`, `/settings/people/:id` | `PersonScreen`: the photo, name, roles, attendance and login |

`people_routes.dart` gives `personRoutes(base:, backWord:)` for both lists.

## Files

| File | What it does |
| --- | --- |
| `people_repository.dart` | `Person`, `Role`, `RightInfo`, `RecipeStepInfo`, `StaffPhotos`; every read and call; the error codes in plain words; the providers and `refreshPeople` |
| `people_screen.dart` | The list |
| `person_screen.dart` | One person, or a new one |
| `people_actions.dart` | The login sheets: make a login, a new password (shown once to pass on), a new phone number, turn a login off or on; `cleanMobile` |
| `people_photo.dart` | Picking a photo (the camera on the phone, a file on Windows), making it a small JPEG, `PersonAvatar` (the photo or the initials, by staff id or by name) and `ProfilePhoto` (the big one with the camera button) |
| `people_routes.dart` | The person routes under a list |

## Photos

A photo is taken or chosen, turned the right way up and made at most 512 px on its long side (about
40 KB), then uploaded to the private `profile-photos` bucket at `<staff id>/p<time>.jpg` and set with
`staff_set_photo`; the old file is removed. Everyone in the team reads the bucket; the app asks for links
good for a day (`staffPhotosProvider`) and shows the initials while a photo loads or when there is none.
A person changes their own photo from Profile; People change anyone's. Photos show on People, the person
and role pages, Roles and Settings, Profile, Home (the header and Team today), the Windows sidebar and
the people on a job.
