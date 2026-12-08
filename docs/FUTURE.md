# Future Work

Roadmap beyond the completed Phase 1–9 plan and post-phase Steps 1–4 (`0.13.0`).
Full product narrative: [GUIDE.md](GUIDE.md).

## Done (do not re-plan)

- [x] Modular Dart CLI (`mobile-deploy`) for Flutter + GitLab + Fastlane
- [x] Detection, `mobile_deploy.yaml`, generators, setup/validate/doctor/status
- [x] Android Play + iOS TestFlight deploy paths
- [x] OS-backed credential storage (`native_storage`) as default for `auth login`
- [x] Plaintext credential file only after explicit opt-in
- [x] `deploy --wait`, CI/Fastlane hardening, smoke + install docs
- [x] UX polish (status/doctor, exit codes, non-interactive login)
- [x] Play tracks, TestFlight groups, flavor/scheme UX, `deploy --track`, pipeline `rollback`
- [x] `runner create` — GitLab API runner config + printed Mac register command

## Planned next

### Near-term (validate in production)

- [ ] Run [SMOKE.md](SMOKE.md) on at least one real Android + one real iOS GitLab project
- [ ] Tune runner tags / Fastlane/Match docs from those failures

### Auth & credentials

- [ ] OAuth login in addition to PAT
- [ ] Automatic one-time migration prompt when only legacy plaintext credentials exist

### Distribution depth

- [ ] Store-level Play track demotion / previous-version rollback helpers
- [ ] TestFlight build expire / more group management beyond Fastlane `groups:`

### Platform product

- [ ] Web dashboard / backend that drives this CLI as the engine
- [ ] Broader packaging: pub.dev, GitHub Releases, Homebrew-style tap

## Forever rules

- no token printing
- no secrets in `mobile_deploy.yaml`
- pipeline secret guidance via GitLab masked/protected CI variables
- warnings that job code can still read CI variables
- honest stubs: do not claim store rollback when only pipeline retry/cancel exists
