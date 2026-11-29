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

### 6b. The token that lets the app see new builds (Build 19, request R72)

The repository is private, so the app cannot read its releases on GitHub by itself. The server function
`release` reads them with a read-only token and gives each signed-in phone or PC the newest build. Once:

1. On GitHub, signed in as the owner of `shravanships2/ark`: the profile picture, **Settings**, **Developer
   settings**, **Personal access tokens**, **Fine-grained tokens**, **Generate new token**.
2. Name `Arka updates`; expiration a year (set a reminder to renew it); resource owner `shravanships2`;
   **Only select repositories**: `ark`; **Repository permissions**: **Contents**, **Read-only** (Metadata
   read-only comes with it). Nothing else.
3. **Generate token** and copy it.
4. In the repository: **Settings**, **Secrets and variables**, **Actions**, **New repository secret**: name
   `RELEASES_TOKEN`, the token as the value.
5. **Actions**, **Database**, **Run workflow** (on `main`): this run passes the token to the server. Until it
   runs, the app cannot see new builds.

With 6 and 6b done, Arka offers each new build on the phone and the PC and installs it over the old one.

### 7. Google Drive: the connection for documents and photos

Arka writes to the Drive of developerstgreen@gmail.com through four values kept in GitHub. Do these
steps in a browser signed in as developerstgreen@gmail.com only; a private window is the safe way.
Google renames these pages now and then: the words to look for are in bold.

1. **The folder.** In Google Drive, make a folder named `Arka` and open it. The part of the address
   after `/folders/` is the folder id.
2. **The project.** Open console.cloud.google.com, make a project named `Arka` and select it.
3. **The Drive API.** Type **Google Drive API** in the console's search box, open it and press
   **Enable**.
4. **The consent screen.** Open **Google Auth Platform** (older screens say **OAuth consent screen**)
   and start the setup: app name `Arka`, support email developerstgreen@gmail.com, audience
   **External**, the same email as the contact.
5. **In production.** On the **Audience** page press **Publish app** and confirm, so the status reads
   **In production**. Left in **Testing**, Google ends the connection every 7 days. No verification is
   needed: only this one account ever signs in.
6. **The client.** On the **Clients** page (older screens: **Credentials**, **Create credentials**,
   **OAuth client ID**) make a client: application type **Web application**, name `Arka`, and under
   **Authorized redirect URIs** add `https://developers.google.com/oauthplayground`. Save the client ID
   and the client secret in the password manager.
7. **The refresh token.** Open developers.google.com/oauthplayground.
   - Press the gear icon at the top right, tick **Use your own OAuth credentials**, set **OAuth flow**
     to **Server-side** and **Access type** to **Offline**, and enter the client ID and client secret.
   - In **Step 1**, type `https://www.googleapis.com/auth/drive` in the box for your own scopes and
     press **Authorize APIs**. Sign in as developerstgreen@gmail.com. Google may warn that it has not
     verified the app: choose **Advanced**, follow the link that goes on to Arka, and allow.
   - In **Step 2**, press **Exchange authorization code for tokens**. Save the **Refresh token** in the
     password manager.
   - If Google answers `redirect_uri_mismatch`, wait a few minutes after step 6 and try again.
8. **Close the door.** Back on the client's page, replace `https://developers.google.com/oauthplayground`
   with `http://localhost` under **Authorized redirect URIs** and save. The refresh token keeps working.
9. **Into GitHub.** In the `ark` repository: Settings, Secrets and variables, Actions, then New
   repository secret, four times:

| Name | Value |
| --- | --- |
| `GOOGLE_CLIENT_ID` | The client ID from step 6 |
| `GOOGLE_CLIENT_SECRET` | The client secret from step 6 |
| `GOOGLE_REFRESH_TOKEN` | The refresh token from step 7 |
| `DRIVE_FOLDER_ID` | The folder id from step 1 |

10. **Test.** Once Build 15 is out: Actions, Database, Run workflow (it passes the four values to the
    server). Then in Arka open Settings, the Google Drive page, and run the test. A small text file
    appears in the `Arka` folder and Arka shows its link.

The scope in step 7 lets Arka write into the folder made by hand in step 1. This account is used for
Arka only, so nothing else is exposed. If the test says Google did not accept the refresh token, do
step 7 again and replace the `GOOGLE_REFRESH_TOKEN` secret.

## Needed later, each before its sprint

- **Firebase** (before sprint 3c, for phone notifications): a Firebase project on the new Google
  account, with an Android app whose package name is `in.stgreenenergy.arka`.
- **Make.com and Agentive's Telephony API** (before sprint 3b): the website form webhook, and call
  history with click-to-call.
- **The lead intake token** (before the website or Make.com sends leads to Arka): a long random token,
  40 or more letters and digits from the password manager's generator, saved as the GitHub secret
  `LEAD_INTAKE_TOKEN`. The sender posts each enquiry to
  `https://<project ref>.supabase.co/functions/v1/lead-intake` with the token in the header
  `x-arka-token`. Until the secret is set the intake stays off.
- **WhatsApp Business on Meta, with the updates SIM; access to the domain's DNS** (before sprint 3d):
  customer messages and the tracking page.
- **Google Play Console** (optional, before the pilot): a one-time registration fee; an organization
  account also needs a D-U-N-S number. Its internal testing track lets staff get updates from the Play
  Store. Until then the APK from GitHub is installed by hand.

The package name `in.stgreenenergy.arka` comes from the app's name. Settle the name before Firebase
and Play Console, because the package name cannot change once the app is on the Play Store.
