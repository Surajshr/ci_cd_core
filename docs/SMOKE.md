# Smoke checklist (real project)

Use this after `init` / `setup` on a real Flutter + GitLab repo before trusting
`mobile-deploy deploy`.

Narrative guide (what / how / live / future): [GUIDE.md](GUIDE.md).  
Setup prompt meanings + 403 / keystore / Match / runners: [SETUP_PROMPTS.md](SETUP_PROMPTS.md).

If this is a **new device**, install the CLI first
([INSTALL.md](INSTALL.md) → “New machine”, or [GUIDE.md](GUIDE.md) →
“New laptop / new device”), then log in on that machine:

```bash
mobile-deploy auth login
# Self-hosted example:
# mobile-deploy auth login --host https://repo.ekbana.info
```

Use a **Personal** access token with the **`api`** scope. See
[GUIDE.md](GUIDE.md) → “GitLab auth (PAT)”.

## 1. Local readiness

```bash
mobile-deploy doctor -C path/to/app
mobile-deploy validate -C path/to/app
mobile-deploy validate --remote -C path/to/app
```

Expect: Flutter project detected, `mobile_deploy.yaml` present, GitLab auth OK,
`.gitlab-ci.yml` + `fastlane/Fastfile` present, `gitlab.project_id` set.

## 2. Secrets (GitLab CI variables only)

Android:

- `GOOGLE_PLAY_JSON_KEY` (file, protected) — Play service account JSON (text)
- `ANDROID_KEYSTORE` (file, protected) — upload keystore; when provisioned by
  `mobile-deploy setup`, the file is **base64-encoded** (CI decodes it)
- `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` (masked, protected)

iOS:

- `APP_STORE_CONNECT_API_KEY_ID`, `APP_STORE_CONNECT_API_ISSUER_ID` (masked, protected)
- `APP_STORE_CONNECT_API_KEY` (file `.p8`, protected)
- `MATCH_GIT_URL`, `MATCH_PASSWORD` (recommended)

Never put these in `mobile_deploy.yaml` or commit them.

## 3. Runners

- Android job tag defaults to `linux` — runner must have Flutter + Android SDK + Java
- iOS job tag defaults to `macos` — runner must have Xcode + Flutter + Fastlane
- Prefer a committed `Gemfile` (from `Gemfile.example`) for reproducible Fastlane

## 4. Dry-run then deploy

```bash
mobile-deploy deploy --platform android --dry-run -C path/to/app
mobile-deploy deploy --platform android --wait -C path/to/app
```

Optional:

```bash
mobile-deploy deploy --platform ios --wait --wait-timeout 60
mobile-deploy deploy --platform all --wait
```

## 5. Failure triage

- Pipeline created but job stuck pending → runner tags / shared runners
- Android upload fails → Play JSON key path, track permissions, AAB path/flavor
- iOS codesign fails → Match vars / certificates; ASC API key file path
- Fastlane missing → install via `Gemfile` + `bundle install` on the runner

## 6. Security reminder

Pipeline jobs can read CI variables. Masking is not full isolation. Prefer
protected branches + protected variables for deploy refs.
