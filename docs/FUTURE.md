# Future Work

Tracked follow-ups beyond the completed Phase 1–9 CLI plan.

## Secure credential storage

### Status (done)

- [x] OS-backed `CredentialStore` via `native_storage` (`OsSecureCredentialStore`)
  - macOS Keychain
  - Windows Credential Manager / Security APIs
  - Linux libsecret / Secret Service
- [x] Secure storage is the **default** for `auth login`
- [x] Plaintext file storage remains opt-in only (`--allow-insecure-storage` or
      interactive confirmation when secure storage is unavailable)
- [x] Existing login/logout/status flows keep working with mocks in tests
- [x] Tokens never appear in logs, exceptions, or `mobile_deploy.yaml`

Fallback location (insecure only): `~/.mobile-deploy/credentials.json`

### Still optional later

- [ ] OAuth login in addition to PAT
- [ ] Automatic one-time migration prompt when only legacy plaintext credentials exist
- [ ] Store-level Play track demotion / TestFlight build expire (beyond pipeline retry)
- [ ] Web dashboard integration

### Forever rules

- no token printing
- no secrets in `mobile_deploy.yaml`
- pipeline secret guidance via GitLab masked/protected CI variables
- warnings that job code can still read CI variables
