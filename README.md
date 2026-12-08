# mobile-deploy

CLI engine that simplifies Flutter mobile CI/CD configuration for **GitLab** and **Fastlane**.

**Current version:** `0.14.0`  
**Repository:** [https://github.com/Surajshr/ci_cd_core](https://github.com/Surajshr/ci_cd_core)

## Documentation

| Doc | Description |
|-----|-------------|
| **[docs/GUIDE.md](docs/GUIDE.md)** | What we built, how to use it, live projects, future plan |
| **[docs/SETUP_PROMPTS.md](docs/SETUP_PROMPTS.md)** | What each setup prompt means + common errors |
| [docs/INSTALL.md](docs/INSTALL.md) | Install, packaging, exit codes |
| [docs/SMOKE.md](docs/SMOKE.md) | Real-project smoke checklist |
| [docs/FUTURE.md](docs/FUTURE.md) | Roadmap and security forever-rules |
| [docs/README.md](docs/README.md) | Docs index |

## Status

Phases **1–9** and post-phase Steps **1–4** are complete:

- Secure OS credential storage
- Deploy wait + CI/Fastlane hardening
- Status/doctor UX and install docs
- Play tracks, TestFlight groups, flavors/schemes, pipeline rollback

## Quick start

```bash
dart pub get
dart run bin/mobile_deploy.dart --help

# Or activate globally
dart pub global activate --source path .
mobile-deploy --help
```

### New laptop / another live project

```bash
# Once per machine — install CLI from this repo
git clone https://github.com/Surajshr/ci_cd_core.git
cd ci_cd_core && dart pub get && dart pub global activate --source path .

# Then in your Flutter app (any project)
cd path/to/flutter/app
mobile-deploy auth login --host https://repo.ekbana.info   # or omit --host for gitlab.com
mobile-deploy init && mobile-deploy setup   # skip if already configured
mobile-deploy doctor
mobile-deploy deploy --platform android --wait
```

Full walkthrough: [docs/GUIDE.md](docs/GUIDE.md)
(sections **New laptop / new device** and **New live Flutter project**).

## Requirements

- Dart SDK `^3.13.7`

## Commands

```bash
mobile-deploy --help
mobile-deploy --version
mobile-deploy status
mobile-deploy status -C path/to/flutter/app
mobile-deploy init
mobile-deploy init --dry-run
mobile-deploy init --force
mobile-deploy setup
mobile-deploy setup --dry-run
mobile-deploy setup --force
mobile-deploy setup --no-interactive --project-id 123 --skip-variables
mobile-deploy setup --android-key-file ./play.json
mobile-deploy setup --android-keystore-file ./upload.jks --android-key-alias upload
mobile-deploy setup --android-distribution beta --android-flavor prod
mobile-deploy setup --ios-scheme Runner --testflight-groups "QA,Beta"
mobile-deploy setup --match-git-url git@gitlab.com:org/certs.git
mobile-deploy validate
mobile-deploy validate --remote
mobile-deploy doctor
mobile-deploy doctor --remote
mobile-deploy doctor --strict
mobile-deploy deploy --platform android
mobile-deploy deploy --platform android --track beta
mobile-deploy deploy --platform android --wait
mobile-deploy deploy --platform ios --wait --wait-timeout 60
mobile-deploy deploy --platform all --dry-run
mobile-deploy deploy --ref main
mobile-deploy rollback
mobile-deploy rollback --pipeline-id 99
mobile-deploy rollback --cancel
mobile-deploy runner create --platform ios
mobile-deploy runner create --platform android
mobile-deploy runner create --group-id 123 --platform ios
mobile-deploy auth login
mobile-deploy auth login --host https://repo.ekbana.info
mobile-deploy auth login --allow-insecure-storage
mobile-deploy auth logout
```

### GitLab auth notes

- MVP auth uses a **Personal** Access Token (PAT) with the **`api`** scope
  (User Settings → Personal access tokens — not only a project token).
- Default host is `https://gitlab.com`. For self-hosted GitLab you **must** pass
  `--host`, e.g. `mobile-deploy auth login --host https://repo.ekbana.info`.
- Tokens are never printed.
- By default, tokens are stored in OS secure storage (Keychain / Credential
  Manager / libsecret) via `native_storage`.
- Plaintext fallback (`~/.mobile-deploy/credentials.json`) requires
  `--allow-insecure-storage` or interactive confirmation when secure storage
  is unavailable.
- Do not store tokens in `mobile_deploy.yaml`.
- Full notes: [docs/GUIDE.md](docs/GUIDE.md) → “GitLab auth (PAT)”.
- Deferred follow-ups (OAuth, etc.): [docs/FUTURE.md](docs/FUTURE.md).

## Global options

| Option | Description |
|--------|-------------|
| `-h`, `--help` | Show usage |
| `-v`, `--version` | Print version |
| `--verbose` | Enable debug logging |
| `--no-color` | Disable ANSI colors |

## Architecture (high level)

```text
Commands  →  Workflows  →  Services  →  Integrations / Generators / Validators
                ↑
              Core (logging, errors, terminal, filesystem, process, security)
```

Commands parse arguments and delegate. Business logic lives in services and
workflows. External systems are behind interfaces for testability.

## Development

```bash
dart analyze
dart test
```

## Security

Secrets must never appear in `mobile_deploy.yaml`, logs, exceptions, or
diagnostics. Prefer GitLab masked/protected CI variables for deploy secrets.

## License

Proprietary / TBD.
