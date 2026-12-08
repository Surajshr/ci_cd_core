# Setup prompts & common confusion

Plain-language help for `mobile-deploy setup` (and related auth/runner steps).
Every prompt can be **skipped** with Enter if you are not ready — setup still
finishes; you can add secrets later in GitLab → **Settings → CI/CD → Variables**.

Related: [GUIDE.md](GUIDE.md) · [SMOKE.md](SMOKE.md) · [INSTALL.md](INSTALL.md)

---

## Before setup: login

### Self-hosted GitLab (e.g. `https://repo.ekbana.info`)

Default host is `https://gitlab.com`. If your company GitLab is different, login
**must** include `--host` or you get “GitLab rejected the personal access token”
even with a valid token:

```bash
mobile-deploy auth login --host https://repo.ekbana.info
```

### Where to create the token

- Correct: avatar → **Preferences / Edit profile** → **Personal access tokens**
- Not enough alone: Project → Settings → Access Tokens (for daily CLI login)

### Token scopes

| Scope | Needed for |
|-------|------------|
| **`api`** | Login, setup, list projects, pipelines, variables |
| **`create_runner`** | `mobile-deploy runner create` only |
| Runner scopes alone | **Not** enough for login |

---

## During `setup`: project & platforms

| Prompt | Meaning | Typical choice |
|--------|---------|----------------|
| Select GitLab project | Which GitLab repo gets CI variables / pipelines | Your real app project (e.g. `koklass/koklass-raptor`) |
| Deployment branch | Branch that deploy jobs run on | Your release/dev branch (e.g. `dalle/dev`) |
| Google Play track | Play Console track for uploads | `internal` for first tests |
| iOS Xcode scheme | Scheme Fastlane / Xcode builds | e.g. `development` / `Runner` |
| TestFlight groups | Optional tester groups for upload | Leave empty if unsure |

---

## Step 9: secret prompts (the confusing ones)

### Path to Google Play JSON key file

**What:** Google Play **service account** `.json` key (API access to Play Console).  
**Used as:** GitLab file variable `GOOGLE_PLAY_JSON_KEY`.  
**Skip if:** Android-only dry runs, or you will upload the JSON in GitLab UI later.  
**Need it for:** Real Play Store / internal testing uploads from CI.

### Path to Android upload keystore (`.jks` / `.keystore`)

**What:** Binary signing keystore for release AABs (e.g. `android/app/upload-key.jks`).  
**Used as:** GitLab file variable `ANDROID_KEYSTORE` (CLI **base64-encodes** it; CI decodes).  
**Skip if:** You are not ready to sign in CI.  
**Note:** This is **not** a text file. Older CLI versions failed reading `.jks` as UTF-8; use `0.13.1+`.

### Android keystore password

**What:** Password that unlocks the `.jks` file (set when the keystore was created with `keytool`).  
**Used as:** `ANDROID_KEYSTORE_PASSWORD` (masked).  
**Skip if:** You will set it in GitLab UI later. Without it, signed release builds fail in CI.

### Android key alias

**What:** Name of the key **inside** the keystore (e.g. `upload`, `key0`).  
**Used as:** `ANDROID_KEY_ALIAS`.  
**Skip if:** Same as above — set later in GitLab if unknown.

### Android key password

**What:** Password for that key entry (often **the same** as the keystore password).  
**Used as:** `ANDROID_KEY_PASSWORD`.

### App Store Connect API Key ID

**What:** Key ID from App Store Connect → Users and Access → Integrations → App Store Connect API.  
**Used as:** `APP_STORE_CONNECT_API_KEY_ID`.  
**Access role when creating the key:** prefer **App Manager** (Admin also works; Developer is often too weak for TestFlight metadata).  
**Skip if:** Android-only for now.

### App Store Connect Issuer ID

**What:** Issuer ID shown on the same App Store Connect API keys page (a UUID).  
**Used as:** `APP_STORE_CONNECT_API_ISSUER_ID`.  
**Skip if:** Skipping iOS uploads.

### Path to App Store Connect `.p8` key file

**What:** Private key file downloaded once when you created the ASC API key (`AuthKey_XXXX.p8`).  
**Used as:** GitLab file variable `APP_STORE_CONNECT_API_KEY`.  
**Skip if:** Skipping iOS. Keep the `.p8` secret; Apple will not re-download it.

### Fastlane Match git URL (certs repo)

**What:** URL of a **separate private Git repo** that stores encrypted iOS certs/profiles (Fastlane Match).  
**Not:** Your Flutter app repo.  
**Not:** The GitLab **Runners** page (runners are build machines).  
**Used as:** `MATCH_GIT_URL`.  
**Example:** `git@repo.ekbana.info:group/ios-certificates.git`  
**Skip if:** No Match repo yet, or Android-only. iOS CI signing may fail until Match (or another signing setup) exists.

### Fastlane Match encryption password

**What:** Passphrase used to encrypt/decrypt the Match certs repo.  
**Used as:** `MATCH_PASSWORD`.  
**Skip if:** You skipped Match URL.

---

## Runners vs Match (easy to mix up)

| Thing | What it is | Where you see it |
|-------|------------|------------------|
| **GitLab Runner** | Mac/Linux **machine** that runs CI jobs | Settings → CI/CD → Runners (`macos` / `linux` tags) |
| **Match git URL** | Private **Git repo** of signing certs | A certificates repository URL |

- iOS jobs need a runner tagged **`macos`** (Xcode only on Mac).
- Android jobs need a runner tagged **`linux`**.
- A **project** runner only serves the project it is assigned to (e.g. a Farmshop runner will not run koklass-raptor jobs unless shared via group/instance or re-assigned).

### Automate runner **creation** in GitLab (Mac still registers locally)

You install Xcode / Flutter / Fastlane / `gitlab-runner` on the Mac yourself.
The CLI can create the runner config in GitLab and print the register command:

```bash
# PAT needs create_runner + api
mobile-deploy runner create --platform ios
```

Then on the Mac run the printed `gitlab-runner register ...` and start the service.

---

## Common errors

### `GitLab rejected the personal access token`

- Wrong host (forgot `--host https://repo.ekbana.info`)
- Token missing **`api`** scope
- Typo / truncated paste
- Project token used instead of **Personal** access token

### `Unable to read secret file for ANDROID_KEYSTORE`

- Path wrong, **or**
- Old CLI reading `.jks` as text — upgrade to **0.13.1+** (base64 keystore support)

### `GitLab access forbidden` during step 9 (variables)

Setup already created/updated local CI files. Only **writing CI/CD variables** failed.

- You need **Maintainer** or **Owner** on that GitLab project (Developer cannot manage variables).
- Or re-run with skip and add variables in the UI:

```bash
mobile-deploy setup --skip-variables --force
```

Then: GitLab project → **Settings → CI/CD → Variables**.

### Generation shows `unchanged`

Files already exist from a previous setup. Use `--force` to overwrite (backups are created).

### Ctrl+C on a path prompt (“Terminate batch job”)

On Windows, pasting a path that confuses the shell can interrupt the process. Re-run
`mobile-deploy setup` and paste carefully, or pass flags:

```bash
mobile-deploy setup --android-keystore-file "C:\path\to\upload-key.jks"
```

---

## Suggested first-time path (Android first)

1. `mobile-deploy auth login --host https://YOUR-GITLAB`
2. `mobile-deploy init` (in the Flutter app)
3. `mobile-deploy setup` — pick project/branch/track; **skip** Play JSON / ASC / Match if not ready; add keystore + passwords if you have them
4. If variables 403 → get Maintainer, or `--skip-variables` and set vars in UI
5. Commit generated `.gitlab-ci.yml` + `fastlane/`
6. Ensure a **`linux`** runner exists for Android
7. `mobile-deploy doctor` → `deploy --platform android --dry-run` → `--wait`
8. Later: Mac + `runner create --platform ios` + ASC + Match for TestFlight

---

## Quick “skip or fill?” cheat sheet

| Prompt | Android now | iOS later |
|--------|-------------|-----------|
| Play JSON | Fill or skip (needed for Play upload) | — |
| Keystore + passwords/alias | Fill for signed CI builds | — |
| ASC Key ID / Issuer / `.p8` | Skip | Fill (App Manager key) |
| Match URL / password | Skip | Fill when certs repo exists |
| Runner | Need `linux` runner | Need `macos` runner (+ optional `runner create`) |
