# Install & packaging

Narrative guide (what / how / live / future): [GUIDE.md](GUIDE.md).  
Setup prompts & errors: [SETUP_PROMPTS.md](SETUP_PROMPTS.md).

## Requirements

- Dart SDK `^3.13.7`
- Network access to your GitLab instance for auth/setup/deploy

## New machine (clone once, then activate)

On a laptop/device that does not have `mobile-deploy` yet:

```bash
# Requires Dart SDK ^3.13.7
git clone https://github.com/Surajshr/ci_cd_core.git
cd ci_cd_core
dart pub get
dart pub global activate --source path .
mobile-deploy --version
```

Ensure the pub cache `bin` directory is on your `PATH`.

Then use the CLI inside your Flutter apps (do not clone this repo into each app):

```bash
cd path/to/flutter/app
# gitlab.com:
mobile-deploy auth login
# self-hosted (example):
# mobile-deploy auth login --host https://repo.ekbana.info
mobile-deploy init          # if the app is not configured yet
mobile-deploy setup
mobile-deploy doctor
mobile-deploy deploy --platform android --dry-run
```

**Self-hosted GitLab:** default host is `https://gitlab.com`. Always pass
`--host https://your-gitlab` (e.g. `https://repo.ekbana.info`) or login fails
with a rejected-token error. Create a **Personal** access token with the **`api`**
scope (User Settings → Personal access tokens). Details:
[GUIDE.md](GUIDE.md) → “GitLab auth (PAT)”.

See [GUIDE.md](GUIDE.md) → “New laptop / new device” and “New live Flutter project”.

## Local run (from this repo)

```bash
dart pub get
dart run bin/mobile_deploy.dart --help
dart run bin/mobile_deploy.dart --version
```

## Global activate (path)

```bash
dart pub global activate --source path .
mobile-deploy --help
```

Ensure the pub cache `bin` directory is on your `PATH`.

## CI / non-interactive

Prefer explicit flags (no prompts):

```bash
mobile-deploy auth login --token "$GITLAB_TOKEN" --allow-insecure-storage
mobile-deploy setup --no-interactive --project-id 123 --skip-variables -C "$APP_DIR"
mobile-deploy validate -C "$APP_DIR"
mobile-deploy doctor --strict -C "$APP_DIR"
mobile-deploy deploy --platform android --dry-run -C "$APP_DIR"
```

Notes:

- Without a TTY, `auth login` requires `--token`.
- OS secure storage is default on developer machines; CI agents often need
  `--allow-insecure-storage` (or inject tokens only into GitLab CI variables and
  avoid persisting a CLI login).

## Useful exit codes

| Code | Meaning |
|------|---------|
| 0 | Success |
| 1 | General failure (e.g. deploy wait finished failed) |
| 64 | Usage / bad arguments |
| 65 | Config / validation failure |
| 70 | Not implemented |
| 74 | IO failure |
| 75 | Network / remote API / wait timeout |
| 77 | Auth failure |

## Smoke after install

See [SMOKE.md](SMOKE.md) for a real Flutter + GitLab checklist.
