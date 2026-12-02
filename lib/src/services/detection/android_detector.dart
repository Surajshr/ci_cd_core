import '../../core/filesystem/app_file_system.dart';
import '../../models/project_info.dart';

/// Detects Android app configuration under `android/`.
class AndroidDetector {
  const AndroidDetector(this._fs);

  final AppFileSystem _fs;

  static final RegExp _applicationIdPattern = RegExp(
    r'''applicationId\s*(?:=|:)?\s*["']([^"']+)["']''',
  );
  static final RegExp _namespacePattern = RegExp(
    r'''namespace\s*(?:=|:)?\s*["']([^"']+)["']''',
  );
  static final RegExp _productFlavorsBlock = RegExp(
    r'productFlavors\s*\{',
    multiLine: true,
  );
  static final RegExp _flavorNamePattern = RegExp(
    r'''^\s*([A-Za-z_][\w]*)\s*\{''',
    multiLine: true,
  );
  static final RegExp _signingConfigsPattern = RegExp(
    r'signingConfigs\s*\{',
  );

  AndroidProjectInfo detect(String projectRoot) {
    final androidDir = _fs.join(projectRoot, 'android');
    if (!_fs.isDirectory(androidDir)) {
      return AndroidProjectInfo.absent;
    }

    final groovyPath = _fs.join(androidDir, 'app', 'build.gradle');
    final ktsPath = _fs.join(androidDir, 'app', 'build.gradle.kts');

    final String? gradlePath;
    final bool usesKotlinDsl;
    if (_fs.isFile(ktsPath)) {
      gradlePath = ktsPath;
      usesKotlinDsl = true;
    } else if (_fs.isFile(groovyPath)) {
      gradlePath = groovyPath;
      usesKotlinDsl = false;
    } else {
      return const AndroidProjectInfo(
        detected: true,
        usesKotlinDsl: false,
      );
    }

    final contents = _fs.readAsString(gradlePath) ?? '';
    final applicationId = _firstMatch(contents, _applicationIdPattern);
    final namespace = _firstMatch(contents, _namespacePattern);
    final flavors = _parseFlavors(contents);
    final hasSigningConfig = _signingConfigsPattern.hasMatch(contents);

    return AndroidProjectInfo(
      detected: true,
      applicationId: applicationId,
      namespace: namespace,
      flavors: flavors,
      hasSigningConfig: hasSigningConfig,
      usesKotlinDsl: usesKotlinDsl,
      gradlePath: gradlePath,
    );
  }

  String? _firstMatch(String source, RegExp pattern) {
    final match = pattern.firstMatch(source);
    return match?.group(1);
  }

  List<String> _parseFlavors(String source) {
    final blockStart = _productFlavorsBlock.firstMatch(source);
    if (blockStart == null) {
      return const [];
    }

    final body = _extractBalancedBlock(source, blockStart.end - 1);
    if (body == null) {
      return const [];
    }

    final names = <String>[];
    for (final match in _flavorNamePattern.allMatches(body)) {
      final name = match.group(1);
      if (name != null && name != 'create') {
        names.add(name);
      }
    }
    return names;
  }

  /// Extracts the body inside `{...}` starting at [openBraceIndex].
  String? _extractBalancedBlock(String source, int openBraceIndex) {
    if (openBraceIndex < 0 || openBraceIndex >= source.length) {
      return null;
    }
    if (source[openBraceIndex] != '{') {
      return null;
    }

    var depth = 0;
    for (var i = openBraceIndex; i < source.length; i++) {
      final char = source[i];
      if (char == '{') {
        depth++;
      } else if (char == '}') {
        depth--;
        if (depth == 0) {
          return source.substring(openBraceIndex + 1, i);
        }
      }
    }
    return null;
  }
}
