import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../errors/app_exception.dart';

/// Filesystem abstraction for detection, configuration, and tests.
abstract class AppFileSystem {
  /// Whether [path] exists as a file or directory.
  bool exists(String path);

  /// Whether [path] is an existing directory.
  bool isDirectory(String path);

  /// Whether [path] is an existing file.
  bool isFile(String path);

  /// Reads a UTF-8 file, or `null` if missing / unreadable.
  String? readAsString(String path);

  /// Reads raw file bytes, or `null` if missing / unreadable.
  Uint8List? readAsBytes(String path);

  /// Writes UTF-8 [contents] to [path], creating parents as needed.
  void writeAsString(String path, String contents);

  /// Copies [source] to [destination], overwriting if needed.
  void copyFile(String source, String destination);

  /// Lists immediate child names (not full paths). Empty if missing.
  List<String> listNames(String path);

  /// Joins path segments using the active style.
  String join(String part1, [String? part2, String? part3, String? part4]);
}

/// Production filesystem backed by `dart:io`.
class IoFileSystem implements AppFileSystem {
  const IoFileSystem();

  @override
  bool exists(String path) =>
      FileSystemEntity.typeSync(path) != FileSystemEntityType.notFound;

  @override
  bool isDirectory(String path) => Directory(path).existsSync();

  @override
  bool isFile(String path) => File(path).existsSync();

  @override
  String? readAsString(String path) {
    final file = File(path);
    if (!file.existsSync()) {
      return null;
    }
    try {
      return file.readAsStringSync();
    } on FileSystemException {
      return null;
    }
  }

  @override
  Uint8List? readAsBytes(String path) {
    final file = File(path);
    if (!file.existsSync()) {
      return null;
    }
    try {
      return file.readAsBytesSync();
    } on FileSystemException {
      return null;
    }
  }

  @override
  void writeAsString(String path, String contents) {
    try {
      final file = File(path);
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(contents);
    } on FileSystemException catch (error) {
      throw IoException(
        'Failed to write file.',
        details: path,
        cause: error,
      );
    }
  }

  @override
  void copyFile(String source, String destination) {
    try {
      final dest = File(destination);
      dest.parent.createSync(recursive: true);
      File(source).copySync(destination);
    } on FileSystemException catch (error) {
      throw IoException(
        'Failed to copy file.',
        details: '$source -> $destination',
        cause: error,
      );
    }
  }

  @override
  List<String> listNames(String path) {
    final directory = Directory(path);
    if (!directory.existsSync()) {
      return const [];
    }
    try {
      return directory
          .listSync(followLinks: false)
          .map((entity) => p.basename(entity.path))
          .toList()
        ..sort();
    } on FileSystemException {
      return const [];
    }
  }

  @override
  String join(String part1, [String? part2, String? part3, String? part4]) {
    return p.join(part1, part2, part3, part4);
  }
}

/// In-memory filesystem for unit tests.
class MemoryFileSystem implements AppFileSystem {
  MemoryFileSystem({
    Map<String, String>? files,
    Map<String, List<int>>? binaryFiles,
    Set<String>? directories,
  })  : _files = {
          for (final entry in (files ?? {}).entries)
            _normalize(entry.key): entry.value,
        },
        _binaryFiles = {
          for (final entry in (binaryFiles ?? {}).entries)
            _normalize(entry.key): Uint8List.fromList(entry.value),
        },
        _directories = {
          for (final dir in directories ?? const <String>{}) _normalize(dir),
        } {
    for (final filePath in _files.keys) {
      _ensureParentDirs(filePath);
    }
    for (final filePath in _binaryFiles.keys) {
      _ensureParentDirs(filePath);
    }
    for (final dir in List<String>.from(_directories)) {
      _ensureParentDirs(dir, includeSelf: true);
    }
  }

  final Map<String, String> _files;
  final Map<String, Uint8List> _binaryFiles;
  final Set<String> _directories;

  static String _normalize(String path) =>
      p.normalize(path).replaceAll('\\', '/');

  void addFile(String path, String contents) {
    writeAsString(path, contents);
  }

  void addDirectory(String path) {
    final normalized = _normalize(path);
    _directories.add(normalized);
    _ensureParentDirs(normalized, includeSelf: true);
  }

  void _ensureParentDirs(String path, {bool includeSelf = false}) {
    var current = includeSelf ? path : p.dirname(path);
    while (current.isNotEmpty && current != '.' && current != '/') {
      _directories.add(_normalize(current));
      final parent = p.dirname(current);
      if (parent == current) {
        break;
      }
      current = parent;
    }
  }

  @override
  bool exists(String path) {
    final normalized = _normalize(path);
    return _files.containsKey(normalized) ||
        _binaryFiles.containsKey(normalized) ||
        _directories.contains(normalized);
  }

  @override
  bool isDirectory(String path) => _directories.contains(_normalize(path));

  @override
  bool isFile(String path) {
    final normalized = _normalize(path);
    return _files.containsKey(normalized) ||
        _binaryFiles.containsKey(normalized);
  }

  @override
  String? readAsString(String path) => _files[_normalize(path)];

  @override
  Uint8List? readAsBytes(String path) {
    final normalized = _normalize(path);
    final binary = _binaryFiles[normalized];
    if (binary != null) {
      return binary;
    }
    final text = _files[normalized];
    if (text == null) {
      return null;
    }
    return Uint8List.fromList(utf8.encode(text));
  }

  /// Adds a binary file for tests (e.g. Android keystore bytes).
  void addBinaryFile(String path, List<int> bytes) {
    final normalized = _normalize(path);
    _binaryFiles[normalized] = Uint8List.fromList(bytes);
    _files.remove(normalized);
    _ensureParentDirs(normalized);
  }

  @override
  void writeAsString(String path, String contents) {
    final normalized = _normalize(path);
    _files[normalized] = contents;
    _binaryFiles.remove(normalized);
    _ensureParentDirs(normalized);
  }

  @override
  void copyFile(String source, String destination) {
    final bytes = readAsBytes(source);
    if (bytes == null) {
      throw IoException(
        'Failed to copy file.',
        details: '$source -> $destination',
      );
    }
    final text = readAsString(source);
    if (text != null) {
      writeAsString(destination, text);
      return;
    }
    addBinaryFile(destination, bytes);
  }

  @override
  List<String> listNames(String path) {
    final normalized = _normalize(path);
    if (!_directories.contains(normalized) &&
        !_files.keys.any((f) => p.dirname(f) == normalized)) {
      final hasChildren = _files.keys.any((f) => p.dirname(f) == normalized) ||
          _directories.any((d) => p.dirname(d) == normalized);
      if (!hasChildren) {
        return const [];
      }
    }

    final names = <String>{};
    for (final file in _files.keys) {
      if (p.dirname(file) == normalized) {
        names.add(p.basename(file));
      }
    }
    for (final dir in _directories) {
      if (p.dirname(dir) == normalized) {
        names.add(p.basename(dir));
      }
    }
    final sorted = names.toList()..sort();
    return sorted;
  }

  @override
  String join(String part1, [String? part2, String? part3, String? part4]) {
    return _normalize(p.join(part1, part2, part3, part4));
  }
}
