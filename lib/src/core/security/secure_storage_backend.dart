import 'package:native_storage/native_storage.dart';

/// Thin backend so OS secure storage can be mocked in unit tests.
abstract class SecureStorageBackend {
  void write(String key, String value);

  String? read(String key);

  void delete(String key);
}

/// Production backend backed by `native_storage` secure APIs.
class NativeSecureStorageBackend implements SecureStorageBackend {
  NativeSecureStorageBackend({
    // native_storage requires namespace like `word(.word)*` (no hyphens).
    String namespace = 'mobile_deploy',
    String scope = 'credentials',
  }) : _storage = NativeSecureStorage(namespace: namespace, scope: scope);

  final NativeSecureStorage _storage;

  @override
  void write(String key, String value) {
    _storage.write(key, value);
  }

  @override
  String? read(String key) => _storage.read(key);

  @override
  void delete(String key) {
    _storage.delete(key);
  }
}

/// In-memory secure backend for tests.
class MemorySecureStorageBackend implements SecureStorageBackend {
  final Map<String, String> _values = {};

  @override
  void write(String key, String value) {
    _values[key] = value;
  }

  @override
  String? read(String key) => _values[key];

  @override
  void delete(String key) {
    _values.remove(key);
  }
}
