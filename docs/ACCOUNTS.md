# Accounts to create

Make every account in ST Green Energy's name. Where a site lets you sign in with Google, use the new
Google account from step 1. Keep every password in one password manager that Shravan can also open.

Never paste a password, key or token into a chat, including this one with Claude. Each one goes only
into the place named below.

## Needed now, for sprint 3a

### 1. A new Google account

1. The app's own Google account is developerstgreen@gmail.com. The current Google Drive stays as it is.
2. Turn on 2-step verification with Shravan's phone.
3. Its Google Drive (15 GB free) will hold job documents and photos, starting with the upload test in
   this sprint.

### 2. GitHub: the code and the builds

1. Sign up at github.com with developerstgreen@gmail.com, on the Free plan.
2. Create a private repository named `ark`. Leave it empty.
3. Connect GitHub to Claude: in Claude's Settings, under Connectors, connect GitHub and give it
   access to the `ark` repository. Then say so in the chat; Claude pushes the code and the first
   build runs.

Build time: the Free plan includes a monthly allowance for private repositories. Builds run only when
the app's code changes, and a newer push cancels an older build, so the allowance is enough at our
pace. If it ever runs out, builds wait for the next month; nothing is charged unless a payment method
is added.

### 3. Supabase: the database

1. Sign up at supabase.com with the new Google account or with GitHub, on the Free plan.
2. Create an organization named ST Green Energy and a project named `arka-test`, in the Mumbai region.
   This is the test database. A second project, `arka-live`, is made at rollout for the real team.
3. Let Supabase generate the database password and save it in the password manager.
4. In the project's Authentication settings, turn off new user sign-ups (the Database workflow also
   keeps them off). Leave email confirmation as it is. Staff never sign up; Shravan makes their
   logins.

A Free project is paused after a week with no use. Daily check-ins keep it awake, and a paused
project can be restored from the dashboard.

### 4. Put the Supabase keys into GitHub

In the `ark` repository on GitHub: Settings, then Secrets and variables, then Actions.

On the Secrets tab, add each of these with New repository secret:

| Name | Where to find it in Supabase |
| --- | --- |
| `SUPABASE_URL` | Project settings: the project URL |
| `SUPABASE_PUBLISHABLE_KEY` | Project settings, API keys: the publishable key (older projects call it the anon key) |
| `SUPABASE_ACCESS_TOKEN` | Your account menu, Access tokens: make one named GitHub |
| `SUPABASE_DB_PASSWORD` | The database password from step 3 |

On the Variables tab, add with New repository variable:

| Name | Value |
| --- | --- |
| `SUPABASE_PROJECT_REF` | The part of the dashboard address after `/project/` |

The next push, or Actions, Database, Run workflow, creates the database with the team, the roles and
the Settings.

### 5. The first login: Shravan's

One time only, in the Supabase dashboard:

1. SQL editor, run this with Shravan's 10-digit mobile number in place of the zeros:
   ```sql
   update public.staff set phone = '0000000000' where name = 'Shravan';
   ```
2. Authentication, Users, Add user, Create new user: the email is the same 10 digits followed by
   `@staff.stgreenenergy.in` (no mail is ever sent there), and a password for Shravan. Tick Auto
   Confirm User: an unconfirmed login cannot be used. The login joins Shravan's staff row by itself.
3. On GitHub, open the repository's Releases (right side of its main page), then Latest test build,
   and download `arka-android.apk` on the office phone and install it (Android asks once to allow
   installs from that app). A build made before step 4 opens on "not connected"; in that case run
   Actions, App, Run workflow, and use the new build.
4. Open Arka, log in with Shravan's phone number and password, and check in.

Until the People screen arrives later in this sprint, repeat steps 1 and 2 for each person, with
their name and their own number.

Optional now: the office pin, so check-ins far from the office count as away. Until it is set, nobody
counts as away. Take the office's latitude and longitude from Google Maps, then in the SQL editor:

```sql
update public.settings
   set value = jsonb_set(value, '{office}',
       '{"name": "Office", "lat": 27.00000, "lng": 78.00000, "radius_m": 150}')
 where key = 'attendance';
```

### 6. The Android signing key

Without it, each new test build has to replace the old app by uninstalling it first. With it, a new
build installs over the old one. Do this once, before the app goes onto staff phones:

1. On GitHub: Actions, Make the Android signing key, Run workflow.
2. When it finishes, download `arka-signing-key` from its Artifacts (it is kept one day).
3. Add two repository secrets: `ARKA_KEYSTORE_BASE64` with the whole content of
   `ARKA_KEYSTORE_BASE64.txt`, and `ARKA_KEY_PASSWORD` with the content of
   `ARKA_KEY_PASSWORD.txt`.
4. Save `arka.jks` and the password in the password manager, then delete the downloaded files.
   Never run the workflow again: a new key means everyone reinstalls.

## Needed later, each before its sprint

- **Firebase** (before sprint 3c, for phone notifications): a Firebase project on the new Google
  account, with an Android app whose package name is `in.stgreenenergy.arka`.
- **Make.com and Agentive's Telephony API** (before sprint 3b): the website form webhook, and call
  history with click-to-call.
- **WhatsApp Business on Meta, with the updates SIM; access to the domain's DNS** (before sprint 3d):
  customer messages and the tracking page.
- **Google Play Console** (optional, before the pilot): a one-time registration fee; an organization
  account also needs a D-U-N-S number. Its internal testing track lets staff get updates from the Play
  Store. Until then the APK from GitHub is installed by hand.

The package name `in.stgreenenergy.arka` comes from the app's name. Settle the name before Firebase
and Play Console, because the package name cannot change once the app is on the Play Store.
