# mobile-deploy — Project Guide

Version **0.14.0**. CLI for Flutter mobile CI/CD with **GitLab** and **Fastlane**.

This guide covers what we built, how to use it, how to run it on a live project,
and what is planned next.

| Doc | Purpose |
|-----|---------|
| [INSTALL.md](INSTALL.md) | Install, packaging, exit codes |
| [SETUP_PROMPTS.md](SETUP_PROMPTS.md) | Every `setup` prompt explained + common errors |
| [SMOKE.md](SMOKE.md) | Real-project checklist |
| [FUTURE.md](FUTURE.md) | Deferred / roadmap items |

---

## 1. What we built

### Product goal

A modular Dart CLI (`mobile-deploy`) that:

1. Detects a Flutter project
2. Creates/updates `mobile_deploy.yaml` (no secrets)
3. Authenticates to GitLab (PAT → OS secure storage by default)
4. Generates `.gitlab-ci.yml`, Fastlane files, and signing examples
5. Provisions GitLab CI variables (masked/protected guidance)
6. Validates readiness (`validate` / `doctor` / `status`)
7. Triggers deploy pipelines (`deploy`, optional `--wait`)
8. Retries/cancels pipelines (`rollback` — pipeline-level only)

### Architecture

```text
bin/ → Commands → Workflows → Services
                      ↓
         Integrations | Generators | Validators
                      ↑
    Core (logging, errors, terminal, fs, process, security)
```

| Layer | Role |
|-------|------|
| **Commands** | Args, flags, exit codes |
| **Workflows** | Multi-step flows (`setup`, `deploy`, `rollback`) |
| **Services** | Detection, config, generation, validation, diagnostics |
| **Integrations** | GitLab REST (auth, projects, variables, pipelines) |
| **Generators** | Templates → CI / Fastlane / signing examples |
| **Core** | Logging with secret redaction, credential stores |

### Delivery history

| Stage | Version | What shipped |
|-------|---------|--------------|
| Phases 1–9 | up to ~0.9 | CLI foundation, detection, config, GitLab, generators, setup, validate/doctor, Android + iOS deploy paths |
| Step 1 | 0.10.0 | OS secure credential storage (`native_storage`) |
| Step 2 | 0.11.0 | `deploy --wait`, CI/Fastlane harden, deploy readiness, `SMOKE.md` |
| Step 3 | 0.12.0 | Status/doctor UX, non-interactive defaults, exit codes, `INSTALL.md` |
| Step 4 | 0.13.0 | Play tracks, TestFlight groups, flavor/scheme UX, `deploy --track`, `rollback` |

Git checkpoints on `main` (for revert):

- `8961554` — Phases 1–9 + secure auth + deploy harden
- `a9a142f` — Step 3 UX polish
- `60c9703` — Step 4 product depth

### Security rules (always)

- Never print tokens
- Never store secrets in `mobile_deploy.yaml`
- Prefer OS secure storage for local PATs
- Put Play / keystore / ASC / Match secrets in **GitLab CI variables** (masked + protected)
- Pipeline jobs can still read CI variables — treat deploy branches carefully

---

## 2. How to use it

### Install

```bash
# From this repository
dart pub get
dart run bin/mobile_deploy.dart --help

# Or activate globally
dart pub global activate --source path .
mobile-deploy --help
```

Details: [INSTALL.md](INSTALL.md).

### New laptop / new device (first-time setup)

There is **no** pub.dev binary yet. On every new machine you must install the
CLI from this GitHub repo once, then use it against any Flutter app.

```bash
# 1) Install Dart SDK ^3.13.7 on the machine

# 2) Get the CLI source (clone once per machine — not into each Flutter app)
git clone https://github.com/Surajshr/ci_cd_core.git
cd ci_cd_core
git checkout main   # or docs/project-documentation if you need latest docs branch

# 3) Install dependencies and put `mobile-deploy` on PATH
dart pub get
dart pub global activate --source path .

# 4) Confirm
mobile-deploy --version
mobile-deploy --help
```

Notes:

- You only clone **ci_cd_core** to install the tool. You do **not** copy this
  repo into every Flutter project.
- Auth credentials do **not** travel with the clone. On the new machine run
  `mobile-deploy auth login` again (OS secure storage is per device).
- Optional instead of git: download the ZIP from GitHub, unzip, then the same
  `dart pub get` + `dart pub global activate --source path .` steps.

### New live Flutter project (same or new machine)

After the CLI is installed on the machine:

```bash
# 1) Open the Flutter app (your app repo — not ci_cd_core)
cd path/to/your/flutter/app

# 2) If this machine is new, log in once (use --host for self-hosted GitLab)
mobile-deploy auth login
# mobile-deploy auth login --host https://repo.ekbana.info

# 3) Bootstrap this app
mobile-deploy status
mobile-deploy init
mobile-deploy setup
# commit generated .gitlab-ci.yml / fastlane/ when ready

# 4) Ensure GitLab CI variables exist for this GitLab project
#    (Play JSON, keystore, ASC key, Match, etc.)

# 5) Verify and deploy
mobile-deploy doctor
mobile-deploy validate --remote
mobile-deploy deploy --platform android --dry-run
mobile-deploy deploy --platform android --wait
```

If the app already has `mobile_deploy.yaml` + CI/Fastlane from another machine,
you usually only need: install CLI → `auth login` → `doctor` / `deploy`.

Full live checklist: [SMOKE.md](SMOKE.md).

### Create a GitLab runner from the CLI (Mac still registers locally)

You prepare Xcode / Flutter / Fastlane / `gitlab-runner` **on the Mac yourself**.
The CLI can create the runner **in GitLab** and print the one-time register command:

```bash
# PAT must include create_runner scope (and api).
mobile-deploy auth login --host https://repo.ekbana.info

cd path/to/flutter/app   # needs mobile_deploy.yaml with gitlab.project_id
mobile-deploy runner create --platform ios
# tags default to macos,ios — matches generated iOS jobs

# Or Android Linux runner:
# mobile-deploy runner create --platform android

# Or shared group runner:
# mobile-deploy runner create --group-id 123 --platform ios
```

Copy the printed token and run the shown `gitlab-runner register ...` **on the Mac**,
then start the runner service. The CLI does not install software on the Mac.

### GitLab auth (PAT) — gitlab.com and self-hosted

Default host is **`https://gitlab.com`**. If your GitLab is self-hosted (for
example `https://repo.ekbana.info`), you **must** pass `--host` or login will
fail with “GitLab rejected the personal access token” even when the token is valid.

```bash
# gitlab.com (default)
mobile-deploy auth login

# Self-hosted example
mobile-deploy auth login --host https://repo.ekbana.info
```

**Create the token here (correct place):**

- Avatar (top right) → **Preferences / Edit profile** → **Access Tokens** /
  **Personal access tokens**
- Do **not** use only Project → Settings → Access Tokens for CLI login

**Scopes to check:**

| Scope | Needed? |
|-------|---------|
| **`api`** | **Yes** — required for login, setup, variables, pipelines |
| `read_user` | Optional (fine to include) |
| **`create_runner`** | Required for `mobile-deploy runner create` |
| `manage_runner` | Optional |
| `read_api` alone | Usually **not** enough for setup/deploy |

After login succeeds, the host + token are stored locally (OS secure storage by
default). You do not need to pass `--host` on later commands unless you log out
and log in again to a different instance.

### Typical developer flow

```bash
cd path/to/flutter/app

# 1) Inspect
mobile-deploy status
mobile-deploy doctor

# 2) Create local config (no secrets)
mobile-deploy init

# 3) Log in to GitLab (PAT; stored in OS keychain / Credential Manager / libsecret)
mobile-deploy auth login
# Self-hosted (required when not on gitlab.com):
# mobile-deploy auth login --host https://repo.ekbana.info

# 4) Configure project, generate CI/Fastlane, optionally provision variables
mobile-deploy setup
# Confused by a prompt? See docs/SETUP_PROMPTS.md (Play JSON, keystore, ASC, Match, …)
# Non-interactive example:
# mobile-deploy setup --no-interactive --project-id 123 \
#   --android-distribution beta --android-flavor prod \
#   --ios-scheme Runner --testflight-groups "QA,Beta" \
#   --skip-variables

# 5) Confirm readiness
mobile-deploy validate
mobile-deploy validate --remote
mobile-deploy doctor --strict

# 6) Deploy
mobile-deploy deploy --platform android --dry-run
mobile-deploy deploy --platform android --wait
mobile-deploy deploy --platform android --track beta --wait
mobile-deploy deploy --platform ios --wait --wait-timeout 60
mobile-deploy deploy --platform all --wait

# 7) Pipeline helpers (not store-level rollback)
mobile-deploy rollback                 # retry latest failed on deploy branch
mobile-deploy rollback --pipeline-id 99
mobile-deploy rollback --cancel
```

### Config file: `mobile_deploy.yaml`

Generated by `init` / updated by `setup`. Example shape:

```yaml
version: 1
project:
  name: my_app
  platform: flutter
gitlab:
  project_id: 12345
  branch: main
deployment:
  ios:
    enabled: true
    scheme: Runner
    distribution: testflight
    lane: beta
    testflight_groups:
      - QA
  android:
    enabled: true
    flavor: prod          # optional
    distribution: beta    # internal | alpha | beta | production
    lane: beta
build:
  build_number: pipeline_id
```

**Do not** put tokens, keystore passwords, JSON keys, or `.p8` contents here.

### Commands at a glance

| Command | Purpose |
|---------|---------|
| `status` | Project inspection + deploy readiness hints |
| `init` | Create `mobile_deploy.yaml` from detection |
| `auth login` / `logout` | GitLab PAT session |
| `setup` | Select project, generate files, provision vars |
| `validate` / `doctor` | Local (+ optional remote) checks; `--strict` for CI |
| `deploy` | Trigger GitLab pipeline; `--wait`, `--track` |
| `rollback` | Retry or cancel a pipeline |
| `runner create` | Create GitLab runner config; print Mac `gitlab-runner register` command |

### Useful flags

| Flag | Where | Meaning |
|------|-------|---------|
| `-C path` | most commands | Project directory |
| `--dry-run` | init/setup/deploy/rollback | Preview without writes / triggers |
| `--no-interactive` | setup | Require flags instead of prompts |
| `--token` | auth login | Required when stdin is not a TTY |
| `--allow-insecure-storage` | auth login | Opt-in plaintext credential file |
| `--platform` | deploy | `android` \| `ios` \| `all` |
| `--track` | deploy | One-shot Play track override |
| `--wait` | deploy | Poll until pipeline finishes |
| `--strict` | doctor | Non-zero exit on failures |

---

## 3. Using it on a live project

Follow this sequence on a real Flutter app with a GitLab remote.

### Prerequisites

- Flutter app with Android and/or iOS modules
- GitLab project + PAT with API access
- Runners tagged appropriately (default CI tags: `linux` for Android, `macos` for iOS)
- Store credentials ready (Play JSON, upload keystore, ASC API key, optional Match repo)

### Step-by-step

1. **Install CLI** on your machine ([INSTALL.md](INSTALL.md)).
2. **In the app repo:** `mobile-deploy init` then `mobile-deploy auth login`.
3. **Run setup** (interactive is fine the first time):

   ```bash
   mobile-deploy setup
   ```

   What each secret/prompt means (and what you can skip):
   **[SETUP_PROMPTS.md](SETUP_PROMPTS.md)**.

   Commit generated files (`.gitlab-ci.yml`, `fastlane/`, examples) when ready.
   Prefer renaming `Gemfile.example` → `Gemfile` and committing it.

4. **Provision secrets** as GitLab CI/CD variables (or via setup prompts/flags):

   | Platform | Variables |
   |----------|-----------|
   | Android | `GOOGLE_PLAY_JSON_KEY` (file), `ANDROID_KEYSTORE` (file), passwords/alias (masked) |
   | iOS | `APP_STORE_CONNECT_API_KEY_ID`, `APP_STORE_CONNECT_API_ISSUER_ID`, `APP_STORE_CONNECT_API_KEY` (file `.p8`); recommend `MATCH_GIT_URL`, `MATCH_PASSWORD` |

   Mark deploy-related variables **protected** (and masked where applicable).

5. **Verify:**

   ```bash
   mobile-deploy doctor -C .
   mobile-deploy validate --remote -C .
   ```

6. **Dry-run, then deploy:**

   ```bash
   mobile-deploy deploy --platform android --dry-run
   mobile-deploy deploy --platform android --wait
   ```

7. **If a pipeline fails:** fix the job, then:

   ```bash
   mobile-deploy rollback
   ```

   Note: this retries the GitLab pipeline. It does **not** demote a Play track or
   expire a TestFlight build in App Store Connect.

### Full checklist

See [SMOKE.md](SMOKE.md) for runner tags, failure triage, and security reminders.

### CI agents using the CLI

Prefer flags and no persisted PAT when possible:

```bash
mobile-deploy auth login --token "$GITLAB_TOKEN" --allow-insecure-storage
mobile-deploy doctor --strict -C "$APP_DIR"
mobile-deploy deploy --platform android --dry-run -C "$APP_DIR"
```

---

## 4. Future plan

Tracked in [FUTURE.md](FUTURE.md). Summary:

| Priority | Item | Notes |
|----------|------|-------|
| High | Real-project smoke on production apps | Catch signing/runner issues unit tests miss |
| Medium | OAuth login (in addition to PAT) | Better UX for hosted GitLab |
| Medium | One-time migration prompt for legacy plaintext credentials | Safer upgrades |
| Later | Store-level Play demotion / TestFlight expire | Beyond pipeline retry |
| Later | Web dashboard / backend platform | CLI remains the engine |
| Later | Broader packaging (pub.dev, GitHub Releases, Homebrew-style) | Easier installs |

### Non-goals for now

- Putting secrets in git or `mobile_deploy.yaml`
- Silent plaintext credential storage
- Claiming store rollback when only pipeline retry/cancel is implemented

---

## 5. Development

```bash
dart analyze
dart test
```

Repository: [https://github.com/Surajshr/ci_cd_core](https://github.com/Surajshr/ci_cd_core)
