# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.14.0] - 2026-12-08

### Added

- `mobile-deploy runner create` — creates a GitLab project/group runner via API
  and prints the one-time token + `gitlab-runner register` command for the Mac.
  Requires PAT scope `create_runner`.

## [0.13.1] - 2026-12-08

### Fixed

- `setup` can provision binary Android keystores (`.jks` / `.keystore`) by
  base64-encoding them into the GitLab `ANDROID_KEYSTORE` file variable.
- Generated Android CI job decodes base64 keystores (with raw-file fallback).

## [0.13.0] - 2026-12-02

### Added

- Google Play tracks: `internal`, `alpha`, `beta`, `production`.
- Optional `deployment.ios.testflight_groups` + setup `--testflight-groups`.
- Setup flavor/scheme/track prompts and flags (`--android-flavor`,
  `--android-distribution`, `--ios-scheme`).
- `deploy --track` one-shot Play track override via `ANDROID_PLAY_TRACK`.
- `rollback` command to retry/cancel GitLab pipelines (honest: not store-level).

## [0.12.0] - 2026-12-02

### Added

- `status` deploy readiness section with concrete next actions.
- Validation/doctor summary counts and next-step hints.
- `doctor --strict` for CI (non-zero on failures).
- Non-interactive `auth login` requires `--token`.
- Install/packaging notes (`docs/INSTALL.md`) and clearer exit codes.

### Changed

- Distinct exit codes: config `65`, not-implemented `70` (no longer shared `78`).

## [0.11.0] - 2026-12-02

### Added

- `deploy --wait` with `--wait-timeout` / `--poll-interval` pipeline polling.
- Deploy readiness validator (project id, CI/Fastlane files, auth).
- `Gemfile.example` for reproducible Fastlane installs.
- Real-project smoke checklist (`docs/SMOKE.md`).

### Changed

- Hardened CI scripts: fail-fast on missing Play/ASC secrets, stricter shell,
  failure artifacts for AAB/IPA paths.
- iOS Fastlane lane runs Match (optional) then `flutter build ipa` then TestFlight.

## [0.10.0] - 2026-12-02

### Added

- OS secure credential storage by default (`native_storage`: Keychain /
  Credential Manager / libsecret).
- `PreferOsSecureCredentialStore` with explicit plaintext fallback only after
  `--allow-insecure-storage` or interactive confirmation.

### Changed

- `auth login` reports secure OS storage when credentials are persisted safely.

## [0.9.0] - 2026-12-01

### Added

- Phase 9 iOS deployment path (App Store Connect API, Match, TestFlight).
- iOS signing examples (`Matchfile.example`, `ios_signing_env.example`).
- Hardened iOS Fastlane lane: ASC API key, optional Match, IPA upload.
- GitLab CI iOS job builds `ipa` on macOS runners before Fastlane.
- `mobile-deploy deploy --platform ios` and `--platform all`.
- Setup flags for Match (`--match-git-url`, `--match-password`).

## [0.8.0] - 2026-12-01

### Added

- Phase 8 Android deployment path.
- Android signing example generators (`key.properties.example`, Gradle snippets).
- Hardened Android Fastlane internal Play upload lane (AAB + track).
- GitLab CI Android job prepares keystore from CI file variables and builds
  `appbundle` before Fastlane.
- Working `mobile-deploy deploy --platform android` (pipeline trigger + dry-run).
- Setup flags for Android keystore CI variable provisioning.

## [0.7.0] - 2026-12-01

### Added

- Phase 7 end-to-end `setup` workflow orchestration.
- GitLab project selection and deployment branch configuration.
- Idempotent GitLab CI variable provisioning (file + masked secrets).
- Non-interactive flags: `--project-id`, `--branch`, `--skip-variables`,
  `--commit`, `--android-key-file`, `--ios-key-id`, `--ios-issuer-id`,
  `--ios-key-file`.
- Setup summary output with dry-run support for generation and provisioning.

## [0.6.0] - 2026-12-01

### Added

- Phase 6 validation framework with composable validators.
- Working `mobile-deploy validate` (project, config, auth, CI/Fastlane, runners).
- Working `mobile-deploy doctor` read-only diagnostics for local tooling.
- Validation report formatter with pass/warn/fail recommendations.

## [0.5.0] - 2026-12-01

### Added

- Phase 5 template engine and file generation framework.
- GitLab CI generator for Flutter Android/iOS deploy jobs.
- Fastlane generator (`Fastfile` + `Appfile`) for internal/TestFlight lanes.
- Dry-run, overwrite protection, backups, and simple diffs.
- `mobile-deploy setup` now generates local CI/Fastlane files (GitLab variable
  provisioning still Phase 7).
- Future-work doc for OS secure credential storage (`docs/FUTURE.md`).

## [0.4.0] - 2026-12-01

### Added

- Phase 4 GitLab integration layer (client, auth, projects, variables,
  repository files, pipelines).
- Personal access token login/logout with secret-safe handling.
- Credential store abstraction with explicit insecure file fallback.
- Idempotent CI/CD variable provisioning helpers.
- Mock HTTP unit tests for GitLab services.
- `status` now reports local GitLab authentication state.

## [0.3.0] - 2026-12-01

### Added

- Phase 3 configuration engine for `mobile_deploy.yaml`.
- Typed configuration models with schema versioning.
- Parse, validate, serialize, save, and migration architecture.
- Secret-key rejection for project configuration files.
- Working `mobile-deploy init` (`--force`, `--dry-run`, `-C`).
- `status` now reports whether Mobile Deploy config is present.

## [0.2.0] - 2026-12-01

### Added

- Phase 2 project detection engine (Flutter, Android, iOS, Git, CI/CD).
- Typed `ProjectInfo` model and related detection models.
- `ProjectDetectionService` and read-only `ProjectInspectionService`.
- Working `mobile-deploy status` command with `--directory` / `-C`.
- Filesystem and process abstractions for testable detection.
- Fixtures and unit tests for detectors and inspection output.

## [0.1.0] - 2026-12-01

### Added

- Phase 1 CLI foundation: command runner, help, and version.
- Core logging with secret redaction.
- Structured application errors and exit codes.
- Terminal helpers for consistent console output.
- Stub command surface for future phases (`init`, `setup`, `validate`,
  `status`, `doctor`, `deploy`, `auth login`, `auth logout`).
