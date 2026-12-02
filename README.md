# mobile-deploy

CLI engine that simplifies Flutter mobile CI/CD configuration for GitLab and Fastlane.

## Status

**Phase 9 complete.** Post-phase: secure auth, deploy harden, UX polish,
Play tracks / TestFlight groups / flavors UX, and pipeline rollback helpers.

See [docs/SMOKE.md](docs/SMOKE.md), [docs/INSTALL.md](docs/INSTALL.md), and
[docs/FUTURE.md](docs/FUTURE.md).

## Requirements

- Dart SDK `^3.13.7`

## Install

```bash
dart pub get
dart run bin/mobile_deploy.dart --help
```

Activate globally from this package:

```bash
dart pub global activate --source path .
mobile-deploy --help
```

More packaging/CI notes: [docs/INSTALL.md](docs/INSTALL.md). Real-project
checklist: [docs/SMOKE.md](docs/SMOKE.md).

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
mobile-deploy setup --android-distribution beta --android-flavor prod
mobile-deploy setup --ios-scheme Runner --testflight-groups "QA,Beta"
mobile-deploy setup --match-git-url git@gitlab.com:org/certs.git
mobile-deploy auth login
mobile-deploy auth login --host https://gitlab.example.com
mobile-deploy auth login --allow-insecure-storage
mobile-deploy auth logout
```

### GitLab auth notes

- MVP auth uses a Personal Access Token (PAT).
- Tokens are never printed.
- By default, tokens are stored in OS secure storage (Keychain / Credential
  Manager / libsecret) via `native_storage`.
- Plaintext fallback (`~/.mobile-deploy/credentials.json`) requires
  `--allow-insecure-storage` or interactive confirmation when secure storage
  is unavailable.
- Do not store tokens in `mobile_deploy.yaml`.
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
diagnostics. Credential storage and GitLab auth arrive in Phase 4.

## License

Proprietary / TBD.
