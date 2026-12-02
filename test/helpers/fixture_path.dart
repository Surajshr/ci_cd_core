import 'dart:io';

import 'package:path/path.dart' as p;

/// Resolves a path under `test/fixtures`.
String fixturePath(String relative) {
  final candidates = [
    p.join('test', 'fixtures', relative),
    p.join(Directory.current.path, 'test', 'fixtures', relative),
  ];
  for (final candidate in candidates) {
    if (Directory(candidate).existsSync() || File(candidate).existsSync()) {
      return p.normalize(candidate);
    }
  }
  return p.normalize(p.join('test', 'fixtures', relative));
}
