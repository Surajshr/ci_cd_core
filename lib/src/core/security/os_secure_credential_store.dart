import '../errors/app_exception.dart';
import 'credential_store.dart';
import 'secure_storage_backend.dart';

/// OS-backed credential store (Keychain / Credential Manager / libsecret).
///
/// Uses `native_storage` secure APIs. Never logs secret values.
class OsSecureCredentialStore implements CredentialStore {
  OsSecureCredentialStore({SecureStorageBackend? backend})
      : _backend = backend ?? NativeSecureStorageBackend();

  final SecureStorageBackend _backend;

  @override
  bool get isSecure => true;

  @override
  Future<void> write(String key, String value) async {
    try {
      _backend.write(_nativeKey(key), value);
    } catch (error) {
      throw AuthException(
        'Failed to write credentials to OS secure storage.',
        details:
            'Re-run with --allow-insecure-storage to use a local plaintext '
            'fallback under ~/.mobile-deploy (not recommended), or fix OS '
            'keychain/credential-manager access.',
        cause: error,
      );
    }
  }

  @override
  Future<String?> read(String key) async {
    try {
      return _backend.read(_nativeKey(key));
    } catch (error) {
      throw AuthException(
        'Failed to read credentials from OS secure storage.',
        details: 'Try logging in again, or clear corrupted secure entries.',
        cause: error,
      );
    }
  }

  @override
  Future<void> delete(String key) async {
    try {
      _backend.delete(_nativeKey(key));
    } catch (error) {
      throw AuthException(
        'Failed to delete credentials from OS secure storage.',
        cause: error,
      );
    }
  }

  /// native_storage keys are safer without dots.
  String _nativeKey(String key) => key.replaceAll('.', '_');
}

/// Prefers OS secure storage; can opt into plaintext writes after consent.
///
/// Reads check secure storage first, then the insecure file (migration /
/// mixed environments). Deletes clear both backends.
class PreferOsSecureCredentialStore implements CredentialStore {
  PreferOsSecureCredentialStore({
    CredentialStore? secure,
    CredentialStore? insecure,
  })  : _secure = secure ?? OsSecureCredentialStore(),
        _insecure = insecure ?? InsecureFileCredentialStore();

  final CredentialStore _secure;
  final CredentialStore _insecure;
  bool _preferInsecureWrites = false;

  /// After explicit user consent, persist via plaintext file store.
  void enableInsecureWrites() {
    _preferInsecureWrites = true;
  }

  bool get prefersInsecureWrites => _preferInsecureWrites;

  @override
  bool get isSecure => !_preferInsecureWrites && _secure.isSecure;

  @override
  Future<void> write(String key, String value) async {
    if (_preferInsecureWrites) {
      await _insecure.write(key, value);
      return;
    }
    await _secure.write(key, value);
  }

  @override
  Future<String?> read(String key) async {
    try {
      final secureValue = await _secure.read(key);
      if (secureValue != null && secureValue.isNotEmpty) {
        return secureValue;
      }
    } catch (_) {
      // Fall through to insecure file (legacy / unavailable keychain).
    }
    return _insecure.read(key);
  }

  @override
  Future<void> delete(String key) async {
    // Best-effort clear on both so logout cannot leave a leftover copy.
    Object? secureError;
    Object? insecureError;
    try {
      await _secure.delete(key);
    } catch (error) {
      secureError = error;
    }
    try {
      await _insecure.delete(key);
    } catch (error) {
      insecureError = error;
    }
    if (secureError != null && insecureError != null) {
      throw AuthException(
        'Failed to delete credentials from local stores.',
        cause: secureError,
      );
    }
  }
}

/// Factory for the CLI default credential store.
CredentialStore createDefaultCredentialStore() {
  return PreferOsSecureCredentialStore();
}
