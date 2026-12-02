import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../errors/app_exception.dart';
import '../filesystem/app_file_system.dart';

/// Abstraction over local credential persistence.
///
/// Implementations must never log secret values.
abstract class CredentialStore {
  /// Whether secrets are stored using a platform-secure mechanism.
  bool get isSecure;

  Future<void> write(String key, String value);

  Future<String?> read(String key);

  Future<void> delete(String key);
}

/// In-memory store for tests.
class MemoryCredentialStore implements CredentialStore {
  final Map<String, String> _values = {};

  @override
  bool get isSecure => true;

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> delete(String key) async {
    _values.remove(key);
  }
}

/// Explicit plaintext file fallback.
///
/// Must only be used after the user opts in. Never silent.
class InsecureFileCredentialStore implements CredentialStore {
  InsecureFileCredentialStore({
    AppFileSystem? fileSystem,
    String? filePath,
  })  : _fs = fileSystem ?? const IoFileSystem(),
        _filePath = filePath ?? defaultPath();

  final AppFileSystem _fs;
  final String _filePath;

  static String defaultPath() {
    final home = Platform.environment['HOME'] ??
        Platform.environment['USERPROFILE'] ??
        Directory.systemTemp.path;
    return p.join(home, '.mobile-deploy', 'credentials.json');
  }

  @override
  bool get isSecure => false;

  @override
  Future<void> write(String key, String value) async {
    final data = _readAll();
    data[key] = value;
    _writeAll(data);
  }

  @override
  Future<String?> read(String key) async {
    return _readAll()[key];
  }

  @override
  Future<void> delete(String key) async {
    final data = _readAll();
    if (data.remove(key) != null) {
      _writeAll(data);
    }
  }

  Map<String, String> _readAll() {
    final contents = _fs.readAsString(_filePath);
    if (contents == null || contents.trim().isEmpty) {
      return <String, String>{};
    }
    try {
      final decoded = jsonDecode(contents);
      if (decoded is! Map) {
        return <String, String>{};
      }
      return {
        for (final entry in decoded.entries)
          entry.key.toString(): entry.value.toString(),
      };
    } on FormatException {
      throw ConfigException(
        'Corrupt credential store file.',
        details: _filePath,
      );
    }
  }

  void _writeAll(Map<String, String> data) {
    final encoded = const JsonEncoder.withIndent('  ').convert(data);
    _fs.writeAsString(_filePath, '$encoded\n');
  }
}

/// Keys used by Mobile Deploy credential storage.
abstract final class CredentialKeys {
  static const gitlabToken = 'gitlab.token';
  static const gitlabBaseUrl = 'gitlab.base_url';
  static const gitlabUsername = 'gitlab.username';
}
